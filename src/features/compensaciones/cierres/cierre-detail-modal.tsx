import { useEffect, useRef, useState } from "react";
import { AlertCircle, CheckCircle, RefreshCw01 } from "@untitledui/icons";
import { AnimatePresence, motion } from "motion/react";
import { Button } from "@/components/base/buttons/button";
import { TextArea } from "@/components/base/textarea/textarea";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionDialogFooter } from "../shared/compensacion-dialog-chrome";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { cierresService } from "./cierres.service";
import type { CierreIntegridad, CierreMensual } from "./cierres.types";

interface Props {
    item: CierreMensual | null;
    canReopen: boolean;
    onClose: () => void;
    onChanged: () => void;
}
const money = new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" });

export const CierreDetailModal = (props: Props) => <CierreDetailContent key={props.item?.id ?? "closed"} {...props} />;

const CierreDetailContent = ({ item, canReopen, onClose, onChanged }: Props) => {
    const lock = useRef(false);
    const mounted = useRef(false);
    const [integrityError, setIntegrityError] = useState("");
    const [retry, setRetry] = useState(0);
    useEffect(() => {
        mounted.current = true;
        return () => {
            mounted.current = false;
        };
    }, []);
    const notify = useAlert();
    const [integrity, setIntegrity] = useState<CierreIntegridad | null>(null);
    const [reason, setReason] = useState("");
    const [isLoading, setIsLoading] = useState(false);
    const [isSaving, setIsSaving] = useState(false);
    useEffect(() => {
        if (!item) return;
        let active = true;
        setIntegrity(null);
        setIntegrityError("");
        setIsLoading(true);
        cierresService
            .validateIntegrity(item.id)
            .then((result) => {
                if (active) setIntegrity(result);
            })
            .catch((error) => {
                if (active) setIntegrityError(error instanceof Error ? error.message : "No fue posible validar la integridad");
            })
            .finally(() => {
                if (active) setIsLoading(false);
            });
        return () => {
            active = false;
        };
    }, [notify, item?.id, retry]);
    const reopen = async () => {
        if (lock.current || !canReopen) return;
        if (!item || reason.trim().length < 10) return notify("validation", "El motivo de reapertura debe tener al menos 10 caracteres.");
        lock.current = true;
        setIsSaving(true);
        try {
            await cierresService.reopen(item.idPeriodo, reason);
            if (!mounted.current) return;
            notify("success", "Período reabierto; el snapshot permanece auditable.");
            onChanged();
        } catch (error) {
            if (!mounted.current) return;
            notify("error", error instanceof Error ? error.message : "No fue posible reabrir el período");
        } finally {
            lock.current = false;
            if (mounted.current) setIsSaving(false);
        }
    };
    return (
        <AnimatePresence>
            {item && (
                <CompensacionSurface title="Detalle de cierre" onClose={onClose} busy={isSaving}>
                    <motion.div
                        initial={{ opacity: 0, scale: 0.97, y: 10 }}
                        animate={{ opacity: 1, scale: 1, y: 0 }}
                        exit={{ opacity: 0, scale: 0.97, y: 10 }}
                        transition={{ duration: 0.18 }}
                        className="relative z-10 flex max-h-[94vh] w-full max-w-5xl flex-col overflow-hidden rounded-xl bg-primary shadow-xl"
                    >
                        <CompensacionDialogHeader title={<>Cierre de {item.periodoNombre}</>} onClose={onClose} busy={isSaving}>
                            <div>
                                <div className="flex items-center gap-2">
                                    <CompensacionEstado dominio="cierre" valor={item.estado} />
                                </div>
                                <div className="mt-1 text-xs text-tertiary">
                                    <CompensacionFechaCell value={item.fechaCierre} />
                                </div>
                            </div>
                        </CompensacionDialogHeader>
                        <div className="flex-1 space-y-5 overflow-y-auto p-6">
                            {integrityError && (
                                <div className="space-y-2">
                                    <AlertMessage tone="error">{integrityError}</AlertMessage>
                                    <Button
                                        size="sm"
                                        color="primary"
                                        iconLeading={RefreshCw01}
                                        isDisabled={isSaving}
                                        onClick={() => setRetry((value) => value + 1)}
                                    >
                                        Reintentar Verificación
                                    </Button>
                                </div>
                            )}
                            <div
                                className={`flex items-center gap-3 rounded-lg border p-4 ${integrity?.integro ? "border-success bg-success-secondary" : integrity ? "border-error bg-error-secondary" : "border-secondary bg-secondary"}`}
                            >
                                {integrity?.integro ? (
                                    <CheckCircle className="size-5 text-success-primary" />
                                ) : (
                                    <AlertCircle className="size-5 text-warning-primary" />
                                )}
                                <div>
                                    <p className="text-sm font-semibold text-primary">
                                        {isLoading
                                            ? "Verificando cierre..."
                                            : integrityError
                                              ? "Verificación no disponible"
                                              : integrity?.integro
                                                ? "Cierre verificado"
                                                : "El cierre requiere revisión"}
                                    </p>
                                    <p className="mt-0.5 text-xs text-tertiary">
                                        {integrity
                                            ? `${integrity.lineasInvalidas} línea(s) inválida(s) · índice ${integrity.indiceLineasIntegro ? "íntegro" : "inconsistente"}`
                                            : integrityError
                                              ? "Actualiza la verificación para consultar la integridad."
                                              : "Comprobando cabecera y liquidaciones congeladas"}
                                    </p>
                                </div>
                            </div>
                            <div className="grid gap-3 sm:grid-cols-4">
                                {[
                                    { label: "Colaboradores", value: String(item.totalColaboradores) },
                                    { label: "Total a pagar", value: money.format(item.totalPagar) },
                                    { label: "Pagado", value: money.format(item.totalPagado) },
                                    { label: "Pendiente", value: money.format(item.totalPendiente) },
                                ].map((metric) => (
                                    <div key={metric.label} className="rounded-lg border border-secondary bg-secondary p-3">
                                        <p className="text-xs text-tertiary">{metric.label}</p>
                                        <p className="mt-1 text-sm font-semibold text-primary">{metric.value}</p>
                                    </div>
                                ))}
                            </div>
                            <section>
                                <h3 className="text-sm font-semibold text-primary">Información de auditoría</h3>
                                <p className="mt-2 text-xs text-tertiary">Cierre n.º {item.numeroVersion}</p>
                                <p className="mt-2 rounded-lg border border-secondary bg-secondary p-3 font-mono text-xs break-all text-tertiary">
                                    {item.hashIntegridad}
                                </p>
                            </section>
                            <div>
                                <h3 className="text-sm font-semibold text-primary">Sueldos del cierre ({item.liquidaciones.length})</h3>
                                <div className="mt-2 overflow-x-auto rounded-lg border border-secondary">
                                    <table className="w-full text-left text-sm">
                                        <thead className="sticky top-0 z-10 border-b border-secondary bg-secondary">
                                            <tr>
                                                <th className="px-3 py-2 text-xs font-medium text-tertiary">Colaborador</th>
                                                <th className="px-3 py-2 text-right text-xs font-medium text-tertiary">Saldo pendiente</th>
                                                <th className="px-3 py-2 text-right text-xs font-medium text-tertiary">Total a pagar</th>
                                                <th className="px-3 py-2 text-right text-xs font-medium text-tertiary">Pagado</th>
                                            </tr>
                                        </thead>
                                        <tbody className="divide-y divide-secondary">
                                            {item.liquidaciones.map((line) => (
                                                <tr key={line.id}>
                                                    <td className="max-w-64 px-3 py-2 font-medium break-words text-primary">{line.colaboradorNombre}</td>
                                                    <td className="px-3 py-2 text-right whitespace-nowrap text-warning-primary tabular-nums">
                                                        {money.format(Math.max(0, line.totalPagar - line.totalPagado))}
                                                    </td>
                                                    <td className="px-3 py-2 text-right text-secondary tabular-nums">{money.format(line.totalPagar)}</td>
                                                    <td className="px-3 py-2 text-right text-secondary tabular-nums">{money.format(line.totalPagado)}</td>
                                                </tr>
                                            ))}
                                        </tbody>
                                    </table>
                                </div>
                            </div>
                            {item.motivoReapertura && (
                                <div className="rounded-lg border border-secondary p-4">
                                    <p className="text-xs font-medium text-tertiary">Motivo de reapertura</p>
                                    <p className="mt-1 text-sm text-primary">{item.motivoReapertura}</p>
                                </div>
                            )}
                            {canReopen && (
                                <div className="border-t border-secondary pt-5">
                                    <TextArea
                                        label="Motivo de reapertura"
                                        size="sm"
                                        rows={3}
                                        isRequired
                                        value={reason}
                                        onChange={setReason}
                                        isDisabled={isSaving}
                                        hint="Mínimo 10 caracteres. La versión actual quedará revertida, pero no se eliminará."
                                    />
                                </div>
                            )}
                        </div>
                        <CompensacionDialogFooter>
                            {canReopen && (
                                <Button
                                    size="sm"
                                    color="secondary-destructive"
                                    iconLeading={RefreshCw01}
                                    isLoading={isSaving}
                                    isDisabled={isSaving}
                                    onClick={() => void reopen()}
                                >
                                    Reabrir período
                                </Button>
                            )}
                        </CompensacionDialogFooter>
                    </motion.div>
                </CompensacionSurface>
            )}
        </AnimatePresence>
    );
};
