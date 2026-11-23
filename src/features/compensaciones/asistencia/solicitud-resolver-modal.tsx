import { useEffect, useRef, useState } from "react";
import { Check, XClose } from "@untitledui/icons";
import { AnimatePresence, motion } from "motion/react";
import { Button } from "@/components/base/buttons/button";
import { useAlert } from "@/components/shared/alert-center";
import { CompensacionDialogFooter, CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionNoteField } from "../shared/compensacion-note-field";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { describeAsistenciaChange } from "./asistencia-solicitudes-table";
import { asistenciaService } from "./asistencia.service";
import type { AsistenciaSolicitud } from "./asistencia.types";

interface SolicitudResolverModalProps {
    solicitud: AsistenciaSolicitud | null;
    decision: "APROBADA" | "RECHAZADA" | null;
    onClose: () => void;
    onSave: () => void;
}

export const SolicitudResolverModal = ({ solicitud, decision, onClose, onSave }: SolicitudResolverModalProps) => {
    const notify = useAlert();
    const [reason, setReason] = useState("");
    const [isSaving, setIsSaving] = useState(false);
    const saveLock = useRef(false);
    useEffect(() => {
        if (solicitud && decision) setReason("");
    }, [decision, solicitud]);
    const save = async () => {
        if (!solicitud || !decision || saveLock.current) return;
        if (!solicitud.puedeResolver || solicitud.esSolicitudPropia || solicitud.estadoSolicitud !== "PENDIENTE")
            return notify("error", solicitud.esSolicitudPropia ? "Debe revisarla otro administrador" : "La solicitud no está disponible para revisión");
        if (!reason.trim()) return notify("validation", "El motivo de resolución es obligatorio.");
        saveLock.current = true;
        setIsSaving(true);
        try {
            await asistenciaService.resolveSolicitud(solicitud.id, decision, reason.trim());
            notify("success", decision === "APROBADA" ? "Corrección aprobada y aplicada" : "Corrección rechazada");
            onSave();
        } catch (error) {
            notify("error", error instanceof Error ? error.message : "No fue posible resolver la solicitud");
        } finally {
            saveLock.current = false;
            setIsSaving(false);
        }
    };
    return (
        <AnimatePresence>
            {solicitud && decision && (
                <CompensacionSurface title="Resolver corrección de asistencia" onClose={onClose} busy={isSaving}>
                    <motion.div
                        initial={{ opacity: 0, scale: 0.97 }}
                        animate={{ opacity: 1, scale: 1 }}
                        exit={{ opacity: 0, scale: 0.97 }}
                        className="relative z-10 flex w-full max-w-md flex-col overflow-hidden! rounded-xl border border-secondary bg-primary shadow-xl"
                    >
                        <CompensacionDialogHeader
                            title={decision === "APROBADA" ? "Aprobar Corrección" : "Rechazar Corrección"}
                            onClose={onClose}
                            busy={isSaving}
                        />
                        <p className="mx-4 mt-3 text-sm text-secondary">
                            {solicitud.colaboradorNombre} · {solicitud.fecha}
                        </p>
                        <div className="mx-4 mt-3 rounded-lg bg-secondary p-3 text-sm text-secondary">
                            <p className="font-medium text-primary">Motivo solicitado</p>
                            <p className="mt-1">{solicitud.motivo}</p>
                            <p className="mt-2 font-medium text-primary">Cambio pedido</p>
                            <p className="mt-1">{describeAsistenciaChange(solicitud)}</p>
                        </div>
                        <div className="mx-4 my-4">
                            <CompensacionNoteField label="Motivo de resolución" isRequired value={reason} onChange={setReason} />
                        </div>
                        <CompensacionDialogFooter>
                            <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={isSaving} onClick={onClose}>
                                Cancelar
                            </Button>
                            <Button
                                size="sm"
                                color={decision === "APROBADA" ? "primary" : "primary-destructive"}
                                iconLeading={decision === "APROBADA" ? Check : XClose}
                                isLoading={isSaving}
                                isDisabled={!solicitud.puedeResolver || solicitud.esSolicitudPropia || solicitud.estadoSolicitud !== "PENDIENTE"}
                                onClick={() => void save()}
                            >
                                {decision === "APROBADA" ? "Aprobar" : "Rechazar"}
                            </Button>
                        </CompensacionDialogFooter>
                    </motion.div>
                </CompensacionSurface>
            )}
        </AnimatePresence>
    );
};
