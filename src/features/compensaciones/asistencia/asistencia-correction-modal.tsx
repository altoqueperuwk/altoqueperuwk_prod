import { useEffect, useState } from "react";
import { Save01, Send01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { useAlert } from "@/components/shared/alert-center";
import { CompensacionDialogFooter, CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionNoteField } from "../shared/compensacion-note-field";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { correctionValues, limaTime } from "./asistencia-correction-values";
import { asistenciaService } from "./asistencia.service";
import type { AsistenciaJornada } from "./asistencia.types";

interface AsistenciaCorrectionModalProps {
    personal?: boolean;
    isOpen: boolean;
    onClose: () => void;
    onSave: () => void;
    jornada: AsistenciaJornada | null;
}
const choices = [
    { id: "no", label: "No" },
    { id: "si", label: "Sí" },
];
export const AsistenciaCorrectionModal = ({ isOpen, onClose, onSave, jornada, personal = false }: AsistenciaCorrectionModalProps) => {
    const [motivo, setMotivo] = useState("");
    const notify = useAlert();
    const [entry, setEntry] = useState("");
    const [exit, setExit] = useState("");
    const [flags, setFlags] = useState({ ingreso_justificado: false, salida_justificada: false, dia_justificado: false });
    const [isSaving, setIsSaving] = useState(false);
    useEffect(() => {
        if (!isOpen || !jornada) return;
        setMotivo("");
        setEntry(limaTime(jornada.entradaReal));
        setExit(limaTime(jornada.salidaReal));
        setFlags({
            ingreso_justificado: jornada.ingresoJustificado === true,
            salida_justificada: jornada.salidaJustificada === true,
            dia_justificado: jornada.diaJustificado === true,
        });
    }, [isOpen, jornada]);
    const save = async () => {
        if (!jornada || isSaving) return;
        if (personal && !motivo.trim()) return notify("validation", "Indica el motivo de la corrección.");
        setIsSaving(true);
        try {
            await asistenciaService.createSolicitud(
                jornada.id,
                correctionValues(jornada, entry, exit, flags),
                personal ? motivo.trim() : "Edición de horas y justificaciones solicitada desde Asistencia.",
            );
            notify("success", "Solicitud enviada a revisión.");
            onSave();
        } catch (error) {
            notify("error", error instanceof Error ? error.message : "No fue posible registrar la corrección");
        } finally {
            setIsSaving(false);
        }
    };
    if (!isOpen || !jornada) return null;
    const justification = (key: keyof typeof flags, label: string) => (
        <Select
            label={label}
            size="sm"
            items={choices}
            selectedKey={flags[key] ? "si" : "no"}
            onSelectionChange={(value) => setFlags((current) => ({ ...current, [key]: value === "si" }))}
        >
            {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
        </Select>
    );
    return (
        <CompensacionSurface title={personal ? "Solicitar Corrección" : "Editar Asistencia"} onClose={onClose} busy={isSaving}>
            <div className="mx-auto flex w-full max-w-[480px] flex-col overflow-hidden! rounded-xl border border-secondary bg-primary shadow-xl">
                <CompensacionDialogHeader title={personal ? "Solicitar Corrección" : "Editar Asistencia"} onClose={onClose} busy={isSaving} />
                <div className="min-h-0 flex-1 shrink! space-y-3 overflow-y-auto p-4">
                    <Input label={jornada.cargoNombre || "Colaborador"} size="sm" value={jornada.colaboradorNombre} isReadOnly />
                    <div className="grid grid-cols-2 gap-3">
                        <Input label="Fecha" size="sm" value={jornada.fecha.slice(0, 10).split("-").reverse().join("/")} isReadOnly />
                        <Input label="DNI" size="sm" value={jornada.colaboradorDocumento} isReadOnly />
                        <Input label="Entrada" type="time" size="sm" value={entry} onChange={setEntry} />
                        <Input label="Salida" type="time" size="sm" value={exit} onChange={setExit} />
                        {justification("ingreso_justificado", "Ingreso justificado")}
                        {justification("salida_justificada", "Salida justificada")}
                    </div>
                    {justification("dia_justificado", "Día justificado")}
                    {personal && <CompensacionNoteField label="Motivo de la corrección" isRequired value={motivo} onChange={setMotivo} />}
                </div>
                <CompensacionDialogFooter>
                    <Button size="sm" color="secondary" iconLeading={XClose} onClick={onClose} isDisabled={isSaving}>
                        Cancelar
                    </Button>
                    <Button size="sm" color="primary" iconLeading={personal ? Send01 : Save01} isLoading={isSaving} onClick={() => void save()}>
                        {personal ? "Enviar solicitud" : "Guardar"}
                    </Button>
                </CompensacionDialogFooter>
            </div>
        </CompensacionSurface>
    );
};
