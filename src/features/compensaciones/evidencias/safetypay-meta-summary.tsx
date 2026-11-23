import { AlertCircle, Building07, CheckCircle, Eye, File07, Send01, Target04 } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { ProgressBarBase } from "@/components/base/progress-indicators/progress-indicators";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionPanel } from "../shared/compensacion-panel";
import type { SafetyPayPanel } from "./safetypay-panel.service";
import { SafetyPayPieChart as Distribution } from "./safetypay-pie-chart";

const money = (value: unknown) => (value == null ? "—" : new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" }).format(Number(value)));

export const SafetyPayMetaSummary = ({
    data,
    busy,
    error,
    isStoreManager,
    isAdvisor,
    onRequestReview,
    onResultReview,
}: {
    data: SafetyPayPanel | null;
    busy: boolean;
    error: string;
    isStoreManager: boolean;
    isAdvisor: boolean;
    onRequestReview: () => void;
    onResultReview: () => void;
}) => {
    const progress = data?.meta.porcentaje;
    return (
        <>
            <section aria-label="Meta de mi sede" className="min-w-0">
                <CompensacionPanel
                    title={`Meta ${data?.sede || "de mi Sede"}`}
                    trailing={<Target04 aria-hidden="true" className="size-5 text-brand-secondary" />}
                >
                    <div className="flex flex-wrap items-center justify-between gap-3">
                        <div>
                            <p className="text-display-sm font-semibold text-success-primary tabular-nums">
                                {busy || error ? "—" : money(data?.meta.acumulado)}
                            </p>
                            <p className="mt-1 text-sm text-secondary">Meta mensual: {busy || error ? "—" : money(data?.meta.objetivo)}</p>
                        </div>
                        <span className="text-sm font-medium text-tertiary tabular-nums">
                            {busy || error || progress == null ? "Por evaluar" : `${Number(progress).toFixed(1)}%`}
                        </span>
                    </div>
                    <div className="mt-4">
                        <ProgressBarBase value={Math.max(0, Math.min(100, Number(progress || 0)))} />
                    </div>
                    <p className="mt-2 text-xs text-tertiary">Avance de operaciones pagadas de tu sede. Los códigos pendientes todavía no suman a la meta.</p>
                    {data?.meta.heredada && <p className="mt-1 text-xs text-tertiary">Meta heredada de {data.meta.periodo_origen?.slice(0, 7)}.</p>}
                    {isStoreManager && (
                        <div className="mt-4 flex flex-wrap justify-end gap-2 border-t border-secondary pt-3">
                            <Button
                                size="sm"
                                color="primary"
                                className="h-9"
                                iconLeading={Send01}
                                isDisabled={busy || !!error || data?.estado !== "OK"}
                                onClick={onRequestReview}
                            >
                                Solicitar Revisión
                            </Button>
                            <Button
                                size="sm"
                                color="secondary"
                                className="h-9"
                                iconLeading={Eye}
                                isDisabled={busy || !!error || data?.estado !== "OK"}
                                onClick={onResultReview}
                            >
                                Resultado de Revisión
                            </Button>
                        </div>
                    )}
                </CompensacionPanel>
            </section>
            <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4 [&>section]:flex [&>section]:flex-col [&>section>div:last-child]:flex-1">
                <CompensacionPanel title="Códigos de la Sede" trailing={<File07 aria-hidden="true" className="size-5 text-brand-secondary" />}>
                    <p className="text-display-xs font-semibold text-primary tabular-nums">{busy || error ? "—" : (data?.resumen.codigos ?? "—")}</p>
                    <p className="mt-1 text-xs text-tertiary">{busy || error ? "—" : money(data?.resumen.monto_registrado)} registrados en el mes</p>
                </CompensacionPanel>
                <CompensacionPanel title="Duplicados de Riesgo" trailing={<AlertCircle aria-hidden="true" className="size-5 text-warning-primary" />}>
                    <p className="text-display-xs font-semibold text-warning-primary tabular-nums">{busy || error ? "—" : (data?.resumen.duplicados ?? "—")}</p>
                    <p className="mt-1 text-xs text-tertiary">Mismo banco y código cliente en la sede y mes.</p>
                </CompensacionPanel>
                <CompensacionPanel title="Sede en Detalle" trailing={<Building07 aria-hidden="true" className="size-5 text-brand-secondary" />}>
                    <p className="text-lg font-semibold text-primary">{busy || error ? "—" : data?.sede || "Sin asignación"}</p>
                    <p className="mt-1 text-xs text-tertiary">
                        {isStoreManager ? "Códigos de tu equipo vigente; meta conjunta de la sede" : "Solo tu sede asignada"}
                    </p>
                </CompensacionPanel>
                <CompensacionPanel
                    title={isStoreManager ? "Bono Jefe 100%" : "Bono Sede 80%"}
                    trailing={<CheckCircle aria-hidden="true" className="size-5 text-success-primary" />}
                >
                    <div className="text-lg font-semibold text-primary">
                        {busy || error || progress == null ? (
                            <CompensacionEstado dominio="elegibilidad" valor="POR_EVALUAR" />
                        ) : isStoreManager && data?.bono_jefatura ? (
                            <CompensacionEstado
                                dominio={data.bono_jefatura.estado === "EN_REVISION" ? "registro" : "elegibilidad"}
                                valor={data.bono_jefatura.estado}
                            />
                        ) : progress >= (isStoreManager ? 100 : 80) ? (
                            <span className="text-sm font-medium text-secondary">Umbral alcanzado</span>
                        ) : (
                            <CompensacionEstado dominio="elegibilidad" valor="META_PENDIENTE" />
                        )}
                    </div>
                    <p className="mt-1 text-xs text-tertiary">
                        {isStoreManager
                            ? data?.bono_jefatura?.estado === "NO_APLICA"
                                ? "Descuido de chats confirmado en la sede este mes."
                                : data?.bono_jefatura?.estado === "EN_REVISION"
                                  ? "Hay reportes de chats pendientes de revisión. El bono no está anulado."
                                  : "Meta mensual al 100% y ausencia de descuido de chats confirmada."
                            : "No representa un pago aprobado."}
                    </p>
                </CompensacionPanel>
            </div>
            <div className="grid min-w-0 gap-4 lg:grid-cols-3">
                <Distribution title="Bancos por Monto" rows={data?.bancos ?? []} busy={busy} unavailable={!!error} />
                <Distribution title="Códigos por Monto" rows={data?.codigos ?? []} busy={busy} unavailable={!!error} />
                <Distribution title="Ranking por Cantidad" rows={data?.ranking ?? []} count busy={busy} unavailable={!!error} />
            </div>
        </>
    );
};
