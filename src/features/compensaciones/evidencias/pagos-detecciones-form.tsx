import { useEffect, useRef, useState } from "react";
import { Save01, SearchLg } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { AlertMessage } from "@/components/shared/alert-center";
import { CompensacionNoteField } from "../shared/compensacion-note-field";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { type PagosDeteccionTipo, type PagosOperacion, pagosDeteccionesService } from "./pagos-detecciones.service";

export const pagosDeteccionesError = (cause: unknown) =>
    cause && typeof cause === "object" && "message" in cause ? String(cause.message) : "No se pudo completar la solicitud";

interface Props {
    tipo: PagosDeteccionTipo;
    title: string;
    onSaved: () => void;
}
export const PagosDeteccionesForm = ({ tipo, title, onSaved }: Props) => {
    const abandono = tipo === "REPORTE_ABANDONO";
    const [dni, setDni] = useState(""),
        [operaciones, setOperaciones] = useState<PagosOperacion[]>([]),
        [operacion, setOperacion] = useState<number | null>(null);
    const [datos, setDatos] = useState<Record<string, string>>({}),
        [evidencia, setEvidencia] = useState("");
    const [searching, setSearching] = useState(false),
        [saving, setSaving] = useState(false),
        [error, setError] = useState("");
    const key = useRef(crypto.randomUUID()),
        payload = useRef(""),
        lock = useRef(false),
        lookup = useRef(0);
    useEffect(
        () => () => {
            lookup.current++;
        },
        [],
    );
    const field = (name: string, value: string) => setDatos((current) => ({ ...current, [name]: value }));
    const search = async () => {
        const request = ++lookup.current;
        setSearching(true);
        setError("");
        setOperaciones([]);
        setOperacion(null);
        try {
            const rows = await pagosDeteccionesService.operaciones(dni, tipo);
            if (request === lookup.current) {
                setOperaciones(rows);
                if (!rows.length) setError("No hay operaciones elegibles en tu cartera para este DNI.");
            }
        } catch (cause) {
            if (request === lookup.current) setError(pagosDeteccionesError(cause));
        } finally {
            if (request === lookup.current) setSearching(false);
        }
    };
    const save = async () => {
        if (lock.current || !operacion) return;
        lock.current = true;
        setSaving(true);
        setError("");
        try {
            const capture = { ...datos };
            if (abandono) for (const name of ["sin_respuesta_desde", "atencion_asumida"]) capture[name] = `${capture[name]}:00-05:00`;
            const nextPayload = JSON.stringify([tipo, operacion, capture, evidencia.trim()]);
            if (payload.current && payload.current !== nextPayload) key.current = crypto.randomUUID();
            payload.current = nextPayload;
            await pagosDeteccionesService.guardar(tipo, operacion, capture, evidencia.trim(), key.current);
            setDatos({});
            setEvidencia("");
            setDni("");
            setOperaciones([]);
            setOperacion(null);
            key.current = crypto.randomUUID();
            payload.current = "";
            onSaved();
        } catch (cause) {
            setError(pagosDeteccionesError(cause));
        } finally {
            lock.current = false;
            setSaving(false);
        }
    };
    return (
        <CompensacionPanel title={`Registrar ${title}`}>
            <div className="flex flex-wrap items-end gap-3">
                <div className="w-36">
                    <Input
                        size="sm"
                        label="DNI"
                        value={dni}
                        maxLength={8}
                        inputMode="numeric"
                        isDisabled={saving}
                        onChange={(value) => {
                            ++lookup.current;
                            setSearching(false);
                            setDni(value.replace(/\D/g, ""));
                            setOperaciones([]);
                            setOperacion(null);
                        }}
                    />
                </div>
                <Button color="primary" size="sm" iconLeading={SearchLg} isDisabled={dni.length !== 8 || saving || searching} onClick={search}>
                    Buscar
                </Button>
                <div className="min-w-60 flex-1">
                    <Select
                        size="sm"
                        label="Operación"
                        placeholder="Seleccionar"
                        items={operaciones.map((op) => ({ id: op.id, label: `${op.codigo} · ${op.cliente} · ${op.estado}` }))}
                        selectedKey={operacion}
                        onSelectionChange={(id) => setOperacion(id == null ? null : Number(id))}
                        isDisabled={saving}
                    >
                        {(item) => <Select.Item {...item} />}
                    </Select>
                </div>
                {abandono ? (
                    <>
                        <div className="w-56">
                            <Input
                                size="sm"
                                label="Conversación"
                                value={datos.chat ?? ""}
                                maxLength={250}
                                isDisabled={saving}
                                onChange={(value) => field("chat", value)}
                            />
                        </div>
                        <div className="w-56">
                            <Input
                                size="sm"
                                label="Sin Respuesta Desde"
                                type="datetime-local"
                                value={datos.sin_respuesta_desde ?? ""}
                                isDisabled={saving}
                                onChange={(value) => field("sin_respuesta_desde", value)}
                            />
                        </div>
                        <div className="w-56">
                            <Input
                                size="sm"
                                label="Atención Asumida"
                                type="datetime-local"
                                value={datos.atencion_asumida ?? ""}
                                isDisabled={saving}
                                onChange={(value) => field("atencion_asumida", value)}
                            />
                        </div>
                    </>
                ) : (
                    <>
                        <div className="min-w-48 flex-1">
                            <Input
                                size="sm"
                                label="Dato Original"
                                maxLength={250}
                                value={datos.original ?? ""}
                                isDisabled={saving}
                                onChange={(value) => field("original", value)}
                            />
                        </div>
                        <div className="min-w-48 flex-1">
                            <Input
                                size="sm"
                                label="Dato Corregido"
                                maxLength={250}
                                value={datos.corregido ?? ""}
                                isDisabled={saving}
                                onChange={(value) => field("corregido", value)}
                            />
                        </div>
                    </>
                )}
                <div className="min-w-56 flex-1">
                    <CompensacionNoteField
                        label="Detalle"
                        value={datos.motivo ?? ""}
                        onChange={(value) => field("motivo", value)}
                        isDisabled={saving}
                        isRequired
                    />
                </div>
                <div className="w-64 max-w-full">
                    <Input size="sm" label="Evidencia" placeholder="https://…" value={evidencia} maxLength={2000} onChange={setEvidencia} isDisabled={saving} />
                </div>
                <Button
                    size="sm"
                    color="primary"
                    iconLeading={Save01}
                    isDisabled={saving || !operacion || !evidencia || (datos.motivo ?? "").trim().length < 10}
                    onClick={save}
                >
                    Guardar
                </Button>
            </div>
            {error && (
                <div className="mt-3">
                    <AlertMessage tone="validation">{error}</AlertMessage>
                </div>
            )}
        </CompensacionPanel>
    );
};
