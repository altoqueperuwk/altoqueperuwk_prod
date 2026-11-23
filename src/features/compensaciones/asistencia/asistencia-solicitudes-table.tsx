import { useEffect, useState } from "react";
import { Check, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Checkbox } from "@/components/base/checkbox/checkbox";
import { TextArea } from "@/components/base/textarea/textarea";
import { Tooltip } from "@/components/base/tooltip/tooltip";
import { AlertMessage } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { NombreCell } from "../shared/compensacion-cells";
import { CompensacionDialogFooter } from "../shared/compensacion-dialog-chrome";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { approveAsistenciaBatch } from "./asistencia-bulk-review";
import { limaTime } from "./asistencia-correction-values";
import { asistenciaService } from "./asistencia.service";
import type { AsistenciaSolicitud } from "./asistencia.types";

export const describeAsistenciaChange = (request: AsistenciaSolicitud) => {
    const values = request.valoresSolicitados;
    const value = (key: string, fallback: string | null) => (Object.hasOwn(values, key) ? (values[key] as string | null) : fallback);
    const justifications = [
        values.ingreso_justificado === true && "Ingreso justificado",
        values.salida_justificada === true && "Salida justificada",
        values.dia_justificado === true && "Día justificado",
    ].filter(Boolean);
    return [
        `Entrada ${limaTime(value("entrada_real", request.entradaReal)) || "—"} · Salida ${limaTime(value("salida_real", request.salidaReal)) || "—"}`,
        ...justifications,
    ].join(" · ");
};

export const AsistenciaSolicitudesTable = ({
    requests,
    page,
    totalPages,
    total,
    onPageChange,
    onResolve,
    onReviewed,
    pageSize = 20,
    onPageSizeChange,
    readOnly = false,
    isLoading = false,
    loadError,
}: {
    isLoading?: boolean;
    loadError?: string | null;
    readOnly?: boolean;
    requests: AsistenciaSolicitud[];
    page: number;
    totalPages: number;
    total: number;
    onPageChange: (page: number) => void;
    onResolve: (request: AsistenciaSolicitud, decision: "APROBADA" | "RECHAZADA") => void;
    onReviewed?: () => void;
    pageSize?: number;
    onPageSizeChange?: (size: number) => void;
}) => {
    const [selected, setSelected] = useState<number[]>([]);
    const [confirmOpen, setConfirmOpen] = useState(false);
    const [reason, setReason] = useState("");
    const [busy, setBusy] = useState(false);
    const [feedback, setFeedback] = useState("");
    const [errors, setErrors] = useState<string[]>([]);
    const [showPending, setShowPending] = useState(true);
    const eligible =
        readOnly || isLoading ? [] : requests.filter((item) => item.puedeResolver && !item.esSolicitudPropia && item.estadoSolicitud === "PENDIENTE");
    const chosen = eligible.filter((item) => selected.includes(item.id));
    useEffect(() => {
        setSelected((current) => current.filter((id) => requests.some((item) => item.id === id && item.puedeResolver && item.estadoSolicitud === "PENDIENTE")));
    }, [requests, page]);
    const approveSelected = async () => {
        if (busy || readOnly || isLoading) return;
        setBusy(true);
        setErrors([]);
        try {
            const result = await approveAsistenciaBatch(chosen, reason, (id, decision, message) => asistenciaService.resolveSolicitud(id, decision, message));
            setSelected(result.failed.map((item) => item.id));
            setFeedback(`${result.approved.length} aprobada(s), ${result.failed.length} sin aprobar.`);
            setErrors(result.failed.map((item) => `${item.persona}: ${item.message}`));
            setConfirmOpen(false);
            onReviewed?.();
        } catch (error) {
            setErrors([error instanceof Error ? error.message : "No fue posible aprobar las seleccionadas"]);
        } finally {
            setBusy(false);
        }
    };
    const columns: ColumnDef[] = [
        {
            key: "seleccion",
            width: "5%",
            header: (
                <Checkbox
                    aria-label="Seleccionar todas las solicitudes aprobables de esta página"
                    isDisabled={busy || !eligible.length}
                    isSelected={eligible.length > 0 && chosen.length === eligible.length}
                    isIndeterminate={chosen.length > 0 && chosen.length < eligible.length}
                    onChange={(checked) => setSelected(checked ? eligible.map((item) => item.id) : [])}
                />
            ),
            render: (_value, row) => (
                <Checkbox
                    aria-label={`Seleccionar solicitud de ${String(row.persona)} del ${String(row.fecha)}`}
                    isDisabled={busy || !eligible.some((item) => item.id === row.id)}
                    isSelected={selected.includes(Number(row.id))}
                    onChange={(checked) =>
                        setSelected((current) => (checked ? [...new Set([...current, Number(row.id)])] : current.filter((id) => id !== row.id)))
                    }
                />
            ),
        },
        { key: "fecha", width: "11%", header: "Fecha", render: (value) => String(value).split("-").reverse().join("/") },
        {
            key: "persona",
            width: "17%",
            header: "Colaborador",
            render: (value, row) => (
                <div>
                    <p className="font-medium text-primary">{String(value)}</p>
                    <p className="text-xs text-tertiary">{String(row.documento)}</p>
                </div>
            ),
        },
        { key: "solicitante", width: "12%", header: "Registrado por" },
        { key: "actual", width: "14%", header: "Actual" },
        { key: "cambio", width: "14%", header: "Cambio pedido" },
        { key: "motivo", width: "20%", header: "Motivo" },
    ];
    const formatValues = (entry: string | null, exit: string | null) => (
        <div className="flex flex-col gap-1 text-xs">
            <span>
                <span className="font-medium text-secondary">Entrada:</span> {limaTime(entry) || "—"}
            </span>
            <span>
                <span className="font-medium text-secondary">Salida:</span> {limaTime(exit) || "—"}
            </span>
        </div>
    );
    return (
        <section className="min-w-0 rounded-2xl border border-secondary bg-secondary [&_td]:text-xs">
            <h2 className="px-4 pt-3 pb-5 text-xs font-medium text-tertiary">{readOnly ? "Mis Solicitudes" : "Solicitudes de Asistencia"}</h2>
            <div className="relative -mx-px -mt-2 -mb-px overflow-hidden rounded-xl border border-secondary bg-primary shadow-xs">
                {(!readOnly || feedback || (!confirmOpen && errors.length > 0)) && (
                    <div className="flex flex-wrap items-center justify-between gap-3 px-4 py-3">
                        {!readOnly && (
                            <div className="flex flex-wrap items-center gap-2">
                                <Button
                                    size="sm"
                                    color={showPending ? "primary" : "secondary"}
                                    aria-expanded={showPending}
                                    onClick={() => setShowPending((value) => !value)}
                                >
                                    Pendientes{" "}
                                    <span className="min-w-5 rounded-md bg-primary px-1.5 py-0.5 text-center text-xs leading-4 font-medium text-secondary tabular-nums ring-1 ring-primary ring-inset">
                                        {total}
                                    </span>
                                </Button>
                                <Button
                                    size="sm"
                                    color="primary"
                                    iconLeading={Check}
                                    isDisabled={busy || !chosen.length}
                                    onClick={() => {
                                        setReason("");
                                        setErrors([]);
                                        setConfirmOpen(true);
                                    }}
                                >
                                    Aprobar seleccionadas{" "}
                                    <span className="min-w-5 rounded-md bg-primary px-1.5 py-0.5 text-center text-xs leading-4 font-medium text-secondary tabular-nums ring-1 ring-primary ring-inset">
                                        {chosen.length}
                                    </span>
                                </Button>
                                <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={busy || !chosen.length} onClick={() => setSelected([])}>
                                    Deseleccionar{" "}
                                    <span className="min-w-5 rounded-md bg-primary px-1.5 py-0.5 text-center text-xs leading-4 font-medium text-secondary tabular-nums ring-1 ring-primary ring-inset">
                                        {chosen.length}
                                    </span>
                                </Button>
                            </div>
                        )}
                        {feedback && (
                            <p role="status" className="mt-2 text-sm text-secondary">
                                {feedback}
                            </p>
                        )}
                        {!confirmOpen && errors.length > 0 && (
                            <AlertMessage tone="error">
                                {errors.map((message) => (
                                    <p key={message}>{message}</p>
                                ))}
                            </AlertMessage>
                        )}
                    </div>
                )}
                {showPending && (
                    <div className="[&>div]:rounded-none [&>div]:border-0">
                        <DataTable
                            density="compact"
                            columns={
                                readOnly
                                    ? [
                                          ...columns.filter((column) => column.key !== "seleccion"),
                                          {
                                              key: "estado",
                                              header: "Estado",
                                              render: (value) => <CompensacionEstado dominio="aprobacion" valor={value} />,
                                          },
                                          { key: "resolucion", header: "Respuesta" },
                                      ]
                                    : columns
                            }
                            data={requests.map((request) => ({
                                id: request.id,
                                fecha: request.fecha,
                                persona: request.colaboradorNombre,
                                documento: request.colaboradorDocumento,
                                solicitante: <NombreCell value={request.usuarioSolicitaNombre} />,
                                actual: formatValues(request.entradaReal, request.salidaReal),
                                cambio: (
                                    <div className="flex flex-col gap-1.5">
                                        {formatValues(
                                            Object.hasOwn(request.valoresSolicitados, "entrada_real")
                                                ? String(request.valoresSolicitados.entrada_real ?? "") || null
                                                : request.entradaReal,
                                            Object.hasOwn(request.valoresSolicitados, "salida_real")
                                                ? String(request.valoresSolicitados.salida_real ?? "") || null
                                                : request.salidaReal,
                                        )}
                                        {describeAsistenciaChange(request)
                                            .split(" · ")
                                            .slice(2)
                                            .map((item) => (
                                                <span key={item} className="text-xs text-tertiary">
                                                    {item}
                                                </span>
                                            ))}
                                    </div>
                                ),
                                motivo: request.motivo,
                                estado: request.estadoSolicitud,
                                resolucion:
                                    request.motivoResolucion ||
                                    (request.estadoSolicitud === "PENDIENTE" ? "Pendiente de revisión" : "Sin observación de resolución"),
                            }))}
                            wrapText
                            emptyMessage={
                                loadError ? "Consulta no disponible" : readOnly ? "No tienes solicitudes en este período" : "No hay solicitudes pendientes"
                            }
                            emptyDescription={
                                loadError ??
                                (readOnly
                                    ? "Consulta tus solicitudes y el resultado de su revisión en el período seleccionado."
                                    : "No hay solicitudes de asistencia por revisar.")
                            }
                            isLoading={busy || isLoading}
                            page={page}
                            totalPages={Math.max(1, totalPages)}
                            pageSize={pageSize}
                            onPageChange={(next) => {
                                if (!busy) {
                                    setSelected([]);
                                    onPageChange(next);
                                }
                            }}
                            onPageSizeChange={(size) => {
                                if (!busy) {
                                    setSelected([]);
                                    onPageSizeChange?.(size);
                                }
                            }}
                            renderActions={
                                readOnly
                                    ? undefined
                                    : (row) => {
                                          const request = requests.find((item) => item.id === row.id);
                                          return request ? (
                                              <div className="flex min-w-0 flex-col gap-1">
                                                  <div className="flex flex-wrap items-center gap-1">
                                                      {(["APROBADA", "RECHAZADA"] as const).map((decision) => {
                                                          const disabled =
                                                              busy ||
                                                              isLoading ||
                                                              !request.puedeResolver ||
                                                              request.esSolicitudPropia ||
                                                              request.estadoSolicitud !== "PENDIENTE";
                                                          const label = decision === "APROBADA" ? "Aprobar" : "Rechazar";
                                                          const reason = `${label} solicitud. ${request.esSolicitudPropia ? "Debe revisarla otro administrador." : "Requiere un administrador."}`;
                                                          const button = (
                                                              <ButtonUtility
                                                                  size="xs"
                                                                  color="tertiary"
                                                                  icon={decision === "APROBADA" ? Check : XClose}
                                                                  tooltip={disabled ? undefined : label}
                                                                  className={compensationTableActionClass}
                                                                  aria-label={label}
                                                                  isDisabled={disabled}
                                                                  onClick={() => onResolve(request, decision)}
                                                              />
                                                          );
                                                          return disabled && !request.puedeResolver ? (
                                                              <Tooltip key={decision} title={reason} placement="top">
                                                                  <span className="inline-flex" tabIndex={0}>
                                                                      {button}
                                                                  </span>
                                                              </Tooltip>
                                                          ) : (
                                                              <span key={decision} className="inline-flex">
                                                                  {button}
                                                              </span>
                                                          );
                                                      })}
                                                  </div>
                                              </div>
                                          ) : null;
                                      }
                            }
                        />
                    </div>
                )}
                {confirmOpen && (
                    <CompensacionSurface
                        title="Aprobar solicitudes seleccionadas"
                        busy={busy}
                        onClose={() => {
                            if (!busy) setConfirmOpen(false);
                        }}
                    >
                        <div className="mx-auto flex w-full max-w-md flex-col overflow-hidden rounded-xl border border-secondary bg-primary shadow-xl">
                            <CompensacionDialogHeader
                                title={<>Aprobar seleccionadas ({chosen.length})</>}
                                onClose={() => {
                                    if (!busy) setConfirmOpen(false);
                                }}
                                busy={busy}
                            />
                            <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4">
                                <p className="mt-2 text-sm text-tertiary">
                                    Se aplicarán las correcciones seleccionadas. Cada solicitud se valida por separado; si alguna falla, se informará sin
                                    ocultar las aprobadas.
                                </p>
                                <div className="mt-4">
                                    <TextArea label="Motivo de resolución" isRequired rows={2} value={reason} onChange={setReason} />
                                </div>
                                {errors.length > 0 && (
                                    <AlertMessage tone="error">
                                        {errors.map((message) => (
                                            <p key={message}>{message}</p>
                                        ))}
                                    </AlertMessage>
                                )}
                            </div>
                            <CompensacionDialogFooter>
                                <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={busy} onClick={() => setConfirmOpen(false)}>
                                    Cancelar
                                </Button>
                                <Button
                                    size="sm"
                                    color="primary"
                                    iconLeading={Check}
                                    isDisabled={!chosen.length || !reason.trim()}
                                    isLoading={busy}
                                    onClick={() => void approveSelected()}
                                >
                                    Confirmar aprobación
                                </Button>
                            </CompensacionDialogFooter>
                        </div>
                    </CompensacionSurface>
                )}
            </div>
        </section>
    );
};
