import { useEffect, useRef, useState } from "react";
import { Save01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { Checkbox } from "@/components/base/checkbox/checkbox";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionDatePicker } from "../shared/compensacion-date-picker";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { type CalidadDiaria, seguimientoJefaturaService } from "../shared/seguimiento-jefatura.service";
import { fechaLima } from "./tarjeta-tercero-form";

const columns: ColumnDef[] = [
    { key: "nombre", header: "Colaborador" },
    { key: "sede", header: "Sede" },
    { key: "mensajes", header: "Mensajes", render: (value, row) => `${value} / ${row.meta_mensajes ?? "Sin cuota"}` },
    { key: "respuestas", header: "Respuestas", render: (value, row) => `${value} / ${row.meta_respuestas ?? "Sin cuota"}` },
    {
        key: "calidad_conforme",
        header: "Calidad",
        render: (value) => <CompensacionEstado dominio="elegibilidad" valor={value == null ? "PENDIENTE" : value ? "ELEGIBLE" : "NO_ELEGIBLE"} />,
    },
    {
        key: "cumple",
        header: "Resultado Diario",
        render: (value, row) => (
            <CompensacionEstado
                dominio="elegibilidad"
                valor={!row.id || value == null ? "PENDIENTE" : value ? "ELEGIBLE" : "NO_ELEGIBLE"}
                detalle={!row.id ? "Sin control" : value == null ? "Cuota por definir" : undefined}
            />
        ),
    },
    { key: "notas", header: "Notas" },
];
export const CalidadDiariaPanel = () => {
    const notify = useAlert();
    const [date, setDate] = useState(fechaLima),
        [person, setPerson] = useState("");
    const [messages, setMessages] = useState(""),
        [responses, setResponses] = useState(""),
        [quality, setQuality] = useState(false),
        [notes, setNotes] = useState("");
    const [data, setData] = useState<CalidadDiaria | null>(null),
        [error, setError] = useState(""),
        [loading, setLoading] = useState(true),
        [saving, setSaving] = useState(false),
        [refresh, setRefresh] = useState(0);
    const [page, setPage] = useState(1),
        [size, setSize] = useState(20);
    const lock = useRef(false);
    useEffect(() => {
        let active = true;
        setData(null);
        setLoading(true);
        setError("");
        setPerson("");
        setPage(1);
        seguimientoJefaturaService
            .calidad(date)
            .then((value) => {
                if (active) setData(value);
            })
            .catch((cause) => {
                if (active) setError(cause instanceof Error ? cause.message : "No se pudo consultar el control diario");
            })
            .finally(() => {
                if (active) setLoading(false);
            });
        return () => {
            active = false;
        };
    }, [date, refresh]);
    useEffect(() => {
        const row = data?.items.find((item) => item.id_colaborador === Number(person));
        setMessages(row ? String(row.mensajes) : "");
        setResponses(row ? String(row.respuestas) : "");
        setQuality(row?.calidad_conforme ?? false);
        setNotes(row?.notas ?? "");
    }, [data, person]);
    const save = async () => {
        if (lock.current || !data || loading || !person) return;
        lock.current = true;
        setSaving(true);
        try {
            await seguimientoJefaturaService.saveCalidad({
                colaborador: Number(person),
                fecha: date,
                mensajes: Number(messages),
                respuestas: Number(responses),
                calidad: quality,
                notas: notes,
                version: data.items.find((item) => item.id_colaborador === Number(person))?.version ?? 0,
            });
            notify("success", "Control diario guardado.");
            setRefresh((value) => value + 1);
        } catch (cause) {
            notify("error", cause instanceof Error ? cause.message : "No se pudo guardar el control");
        } finally {
            lock.current = false;
            setSaving(false);
        }
    };
    const validCount = (value: string) => /^\d+$/.test(value) && Number(value) <= 100000;
    const rows = (data?.miembros ?? []).map((member) => ({
        ...member,
        id: undefined,
        id_colaborador: member.id,
        mensajes: "—",
        respuestas: "—",
        notas: "—",
        ...data?.items.find((item) => item.id_colaborador === member.id),
    }));
    return (
        <CompensacionPanel title="Calidad y Cuota Diaria">
            <div className="space-y-3">
                <div className="flex flex-wrap items-end gap-3">
                    <div className="min-w-56 flex-1">
                        <Select
                            label="Colaborador"
                            size="sm"
                            placeholder="Seleccionar colaborador"
                            isDisabled={loading || saving}
                            selectedKey={person || null}
                            onSelectionChange={(key) => setPerson(String(key ?? ""))}
                            items={(data?.miembros ?? []).map((item) => ({ id: String(item.id), label: item.nombre }))}
                        >
                            {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                        </Select>
                    </div>
                    <div className="w-28">
                        <Input label="Mensajes" size="sm" inputMode="numeric" value={messages} onChange={setMessages} isDisabled={saving} />
                    </div>
                    <div className="w-28">
                        <Input label="Respuestas" size="sm" inputMode="numeric" value={responses} onChange={setResponses} isDisabled={saving} />
                    </div>
                    <div className="flex h-9 items-center">
                        <Checkbox label="Calidad conforme" isSelected={quality} onChange={setQuality} isDisabled={saving} />
                    </div>
                    <div className="min-w-52 flex-1">
                        <Input label="Sustento" size="sm" value={notes} onChange={setNotes} placeholder="Origen y revisión del conteo" isDisabled={saving} />
                    </div>
                    <CompensacionDatePicker label="Fecha" value={date} onChange={setDate} isDisabled={saving} className="w-44 shrink-0" />
                    <div className="flex gap-2">
                        <Button
                            size="sm"
                            color="primary"
                            iconLeading={Save01}
                            isDisabled={saving || loading || !person || !validCount(messages) || !validCount(responses) || notes.trim().length < 5}
                            onClick={() => void save()}
                        >
                            Guardar
                        </Button>
                        <Button
                            size="sm"
                            color="secondary"
                            iconLeading={XClose}
                            isDisabled={saving}
                            onClick={() => {
                                setPerson("");
                                setMessages("");
                                setResponses("");
                                setNotes("");
                                setQuality(false);
                            }}
                        >
                            Cancelar
                        </Button>
                    </div>
                </div>
                <p className="text-xs text-tertiary">
                    Captura manual auditada. Sin registro significa pendiente. La cuota diaria por sede la define Administración en Configuración; sin cuota se
                    muestra por definir y el margen no se aplica. Este control es informativo: no aprueba ni anula el bono de Meta de Sede, que depende de la
                    meta en monto y de los chats que apruebe Administración.
                </p>
                {error && <AlertMessage tone="error">{error}</AlertMessage>}
                <DataTable
                    density="compact"
                    wrapText
                    columns={columns}
                    data={rows.slice((page - 1) * size, page * size)}
                    isLoading={loading}
                    page={page}
                    pageSize={size}
                    totalPages={Math.max(1, Math.ceil(rows.length / size))}
                    onPageChange={setPage}
                    onPageSizeChange={(value) => {
                        setSize(value);
                        setPage(1);
                    }}
                    emptyMessage={error ? "Consulta no disponible" : "Sin equipo vigente para esta fecha"}
                />
            </div>
        </CompensacionPanel>
    );
};
