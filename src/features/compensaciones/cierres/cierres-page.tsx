import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { AlertCircle, Check, CheckCircle, Coins01, Eye, Lock01, RefreshCw01, XCircle, XClose } from "@untitledui/icons";
import { AppLayout } from "@/components/application/app-layout";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import type { PeriodoCompensacion } from "@/features/compensaciones/liquidaciones/liquidaciones.types";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionFiltros } from "@/features/compensaciones/shared/compensacion-filtros";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionDialogFooter } from "../shared/compensacion-dialog-chrome";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { AjusteActionModal, AjustePopup } from "./ajuste-popup";
import { CierreDetailModal } from "./cierre-detail-modal";
import { CierreMesDetalle } from "./cierre-mes-detalle";
import { cierresService } from "./cierres.service";
import type { AjusteCompensacion, CierreMensual, CierreValidacion } from "./cierres.types";

const money = new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" });
const humanize = (value: string) =>
    value
        .toLocaleLowerCase("es-PE")
        .replaceAll("_", " ")
        .replace(/^./, (letter) => letter.toLocaleUpperCase("es-PE"));

type CloseConfirmation = { periodId: number; requireFullPayment: boolean; version: string };
const openStates = ["ABIERTO", "EN_CALCULO", "EN_REVISION", "OBSERVADO", "REABIERTO"];

export const CierresPage = withAlertProvider(() => {
    const notify = useAlert();
    const [periods, setPeriods] = useState<PeriodoCompensacion[]>([]);
    const [periodId, setPeriodId] = useState(0);
    const [requireFullPayment, setRequireFullPayment] = useState(true);
    const [validation, setValidation] = useState<CierreValidacion | null>(null);
    const [closures, setClosures] = useState<CierreMensual[]>([]);
    const [adjustments, setAdjustments] = useState<AjusteCompensacion[]>([]);
    const [isLoading, setIsLoading] = useState(true);
    const [isValidating, setIsValidating] = useState(false);
    const [isClosing, setIsClosing] = useState(false);
    const [closeConfirm, setCloseConfirm] = useState<CloseConfirmation | null>(null);
    const validationBinding = useRef<CloseConfirmation | null>(null);
    const closeLock = useRef(false);
    const mounted = useRef(false);
    const periodRequest = useRef(0);
    const [periodsLoading, setPeriodsLoading] = useState(true);
    const [periodsError, setPeriodsError] = useState("");
    const [validationError, setValidationError] = useState("");
    const [closuresError, setClosuresError] = useState("");
    const [adjustmentsError, setAdjustmentsError] = useState("");
    const [adjustmentsAvailable, setAdjustmentsAvailable] = useState(true);
    const [selectedClosure, setSelectedClosure] = useState<CierreMensual | null>(null);
    const [adjustmentRevision, setAdjustmentRevision] = useState(0);
    const [selectedAdjustment, setSelectedAdjustment] = useState<AjusteCompensacion | null>(null);
    const [adjustmentAction, setAdjustmentAction] = useState<"APROBAR" | "RECHAZAR" | "ANULAR" | null>(null);
    const [refreshKey, setRefreshKey] = useState(0);
    const selectedPeriod = periods.find((period) => period.id === periodId) ?? null;
    const validationRequest = useRef(0);
    const listRequest = useRef(0);

    useEffect(() => {
        mounted.current = true;
        return () => {
            mounted.current = false;
            periodRequest.current++;
            listRequest.current++;
            validationRequest.current++;
            validationBinding.current = null;
        };
    }, []);

    const loadPeriods = useCallback(async () => {
        const request = ++periodRequest.current;
        setPeriodsLoading(true);
        setPeriodsError("");
        try {
            const rows = await cierresService.getPeriods();
            if (request !== periodRequest.current || !mounted.current) return;
            setPeriods(rows);
            setPeriodId((current) => (rows.some((row) => row.id === current) ? current : rows[0]?.id || 0));
        } catch (error) {
            if (request !== periodRequest.current || !mounted.current) return;
            setPeriods([]);
            setPeriodId(0);
            setValidation(null);
            validationBinding.current = null;
            setCloseConfirm(null);
            setPeriodsError(error instanceof Error ? error.message : "No fue posible cargar los períodos");
        } finally {
            if (request === periodRequest.current && mounted.current) setPeriodsLoading(false);
        }
    }, [notify]);
    useEffect(() => {
        void loadPeriods();
    }, [loadPeriods, refreshKey]);
    const load = useCallback(async () => {
        const request = ++listRequest.current;
        setClosures([]);
        setAdjustments([]);
        setClosuresError("");
        setAdjustmentsError("");
        if (!periodId) {
            setIsLoading(false);
            return;
        }
        setIsLoading(true);
        const [closureResult, adjustmentResult] = await Promise.allSettled([cierresService.getClosures(periodId), cierresService.getAdjustments(periodId)]);
        if (request !== listRequest.current || !mounted.current) return;
        if (closureResult.status === "fulfilled") setClosures(closureResult.value);
        else {
            setClosures([]);
            setClosuresError(closureResult.reason instanceof Error ? closureResult.reason.message : "No fue posible cargar los cierres");
        }
        if (adjustmentResult.status === "fulfilled") {
            setAdjustments(adjustmentResult.value);
            setAdjustmentsAvailable(true);
        } else {
            setAdjustments([]);
            setAdjustmentsAvailable(false);
            setAdjustmentsError(
                adjustmentResult.reason instanceof Error ? adjustmentResult.reason.message : "No fue posible cargar los ajustes. Reintenta la consulta.",
            );
        }
        setIsLoading(false);
    }, [notify, periodId, refreshKey]);
    useEffect(() => {
        void load();
        return () => {
            listRequest.current++;
        };
    }, [load]);
    const prevalidate = useCallback(async () => {
        const request = ++validationRequest.current;
        validationBinding.current = null;
        setValidationError("");
        setValidation(null);
        setCloseConfirm(null);
        if (!periodId) {
            setIsValidating(false);
            return;
        }
        setIsValidating(true);
        try {
            const result = await cierresService.prevalidate(periodId, requireFullPayment);
            if (request !== validationRequest.current || !mounted.current) return;
            const policy = requireFullPayment ? "EXIGIR_PAGO_TOTAL" : "PERMITIR_CUENTAS_POR_PAGAR";
            if (result.idPeriodo !== periodId || result.politicaPago !== policy)
                throw new Error("La prevalidación no corresponde al período y la política seleccionados. Actualiza la consulta.");
            setValidation(result);
            if (typeof result.version === "string" && result.version.trim())
                validationBinding.current = { periodId, requireFullPayment, version: result.version };
        } catch (error) {
            if (request !== validationRequest.current) return;
            setValidation(null);
            setValidationError(error instanceof Error ? error.message : "No fue posible prevalidar el cierre");
            notify("error", error instanceof Error ? error.message : "No fue posible prevalidar el cierre");
        } finally {
            if (request === validationRequest.current) setIsValidating(false);
        }
    }, [notify, periodId, requireFullPayment]);
    useEffect(() => {
        setValidation(null);
        void prevalidate();
        return () => {
            validationRequest.current++;
            validationBinding.current = null;
        };
    }, [prevalidate, refreshKey]);

    const canClose = Boolean(
        validation?.puedeCerrar &&
        validation.idPeriodo === periodId &&
        validation.politicaPago === (requireFullPayment ? "EXIGIR_PAGO_TOTAL" : "PERMITIR_CUENTAS_POR_PAGAR") &&
        validation.version?.trim() &&
        !isValidating &&
        !isClosing &&
        !periodsLoading &&
        !periodsError &&
        selectedPeriod &&
        selectedPeriod.estado !== "CERRADO",
    );
    const closePeriod = async () => {
        const binding = validationBinding.current;
        if (
            !canClose ||
            closeLock.current ||
            !binding ||
            !closeConfirm ||
            binding.periodId !== closeConfirm.periodId ||
            binding.requireFullPayment !== closeConfirm.requireFullPayment ||
            binding.version !== closeConfirm.version
        )
            return;
        closeLock.current = true;
        setIsClosing(true);
        try {
            const result = await cierresService.close(binding.periodId, binding.requireFullPayment, binding.version);
            if (!mounted.current) return;
            notify("success", String(result.mensaje ?? "Período cerrado correctamente"));
            setCloseConfirm(null);
            setRefreshKey((value) => value + 1);
        } catch (error) {
            if (!mounted.current) return;
            validationBinding.current = null;
            setValidation(null);
            setCloseConfirm(null);
            setValidationError(error instanceof Error ? error.message : "No fue posible cerrar el período. Actualiza antes de reintentar.");
            notify("error", error instanceof Error ? error.message : "No fue posible cerrar el período");
        } finally {
            closeLock.current = false;
            if (mounted.current) setIsClosing(false);
        }
    };
    const changed = () => {
        setAdjustmentRevision((value) => value + 1);
        setSelectedAdjustment(null);
        setAdjustmentAction(null);
        setSelectedClosure(null);
        setRefreshKey((value) => value + 1);
    };

    const closureRows = useMemo<Record<string, unknown>[]>(
        () =>
            closures.map((item) => ({
                id: item.id,
                version: item.numeroVersion,
                status: item.estado,
                collaborators: item.totalColaboradores,
                total: item.totalPagar,
                paid: item.totalPagado,
                pending: item.totalPendiente,
                date: item.fechaCierre,
            })),
        [closures],
    );
    const closureColumns: ColumnDef[] = [
        { key: "version", header: "Versión", render: (value) => <span className="font-medium text-primary">#{String(value)}</span> },
        {
            key: "status",
            header: "Estado",
            render: (value) => <CompensacionEstado dominio="cierre" valor={value} />,
        },
        { key: "collaborators", header: "Colaboradores", align: "right" },
        { key: "total", header: "Total a pagar", align: "right", render: (value) => <span className="font-semibold text-primary">{money.format(Number(value))}</span> },
        { key: "paid", header: "Pagado", align: "right", render: (value) => money.format(Number(value)) },
        {
            key: "pending",
            header: "Saldo pendiente",
            align: "right",
            render: (value) => <span className={Number(value) > 0 ? "text-warning-primary" : "text-success-primary"}>{money.format(Number(value))}</span>,
        },
        { key: "date", header: "Fecha", render: (value) => <CompensacionFechaCell value={value} /> },
    ];
    const adjustmentRows = useMemo<Record<string, unknown>[]>(
        () =>
            adjustments.map((item) => ({
                id: item.id,
                person: item.colaboradorNombre,
                document: item.colaboradorDocumento,
                concept: item.conceptoNombre,
                nature: item.naturaleza,
                amount: item.monto,
                status: item.estado,
                date: item.fechaSolicitud,
            })),
        [adjustments],
    );
    const adjustmentColumns: ColumnDef[] = [
        {
            key: "person",
            header: "Colaborador",
            render: (value, row) => (
                <div>
                    <p className="font-medium text-primary">{String(value)}</p>
                    <p className="text-xs text-tertiary">{String(row.document)}</p>
                </div>
            ),
        },
        { key: "concept", header: "Concepto" },
        {
            key: "nature",
            header: "Tipo",
            render: (value) => <span className={String(value) === "DESCUENTO" ? "text-error-primary" : "text-success-primary"}>{humanize(String(value))}</span>,
        },
        {
            key: "amount",
            header: "Monto",
            align: "right",
            render: (value) => <span className="font-semibold text-primary">{money.format(Number(value))}</span>,
        },
        {
            key: "status",
            header: "Estado",
            render: (value) => <CompensacionEstado dominio="aprobacion" valor={value} />,
        },
        { key: "date", header: "Fecha de registro", render: (value) => <CompensacionFechaCell value={value} /> },
    ];
    const totals =
        !isValidating &&
        !validationError &&
        validation?.idPeriodo === periodId &&
        validation.politicaPago === (requireFullPayment ? "EXIGIR_PAGO_TOTAL" : "PERMITIR_CUENTAS_POR_PAGAR")
            ? validation.totales
            : undefined;
    const metrics = [
        {
            label: "Estado",
            value: periodsLoading || periodsError ? "—" : selectedPeriod ? humanize(selectedPeriod.estado) : "Sin mes",
            helper: selectedPeriod?.nombre ?? "Selecciona un mes",
            icon: Lock01,
            tone: "text-warning-primary",
        },
        {
            label: "Sueldos",
            value: totals ? money.format(totals.totalSueldo) : "—",
            helper: totals ? `${totals.totalColaboradores} colaboradores aprobados` : "Sin resumen validado",
            icon: CheckCircle,
            tone: "text-brand-secondary",
        },
        {
            label: "Bonos",
            value: totals ? money.format(totals.totalBonos) : "—",
            helper: "Bonos aprobados",
            icon: Coins01,
            tone: "text-success-primary",
        },
        {
            label: "Bonos por Comisión",
            value: totals ? money.format(totals.totalComisiones) : "—",
            helper: "Bonos por comisión aprobados",
            icon: CheckCircle,
            tone: "text-success-primary",
        },
        {
            label: "Total Aprobado",
            value: totals ? money.format(totals.totalPagar) : "—",
            helper: "Importe aprobado del período",
            icon: AlertCircle,
            tone: "text-success-primary",
        },
    ];
    const canCreateAdjustment = !periodsError && selectedPeriod && openStates.includes(selectedPeriod.estado);

    return (
        <AppLayout>
            <div className="flex min-w-0 flex-col gap-4 [&_td]:text-xs">
                <div className="flex flex-col justify-between gap-4 xl:flex-row xl:items-end">
                    <CompensacionHeading section="cierres" title="Cierre Mensual" />
                </div>
                <CompensacionFiltros>
                    <div className="flex flex-wrap items-end justify-between gap-3">
                        <p className="text-xs text-tertiary">
                            Mes a cerrar:{" "}
                            {periodsLoading ? "Cargando períodos…" : periodsError ? "Consulta no disponible" : (selectedPeriod?.nombre ?? "Sin mes disponible")}
                        </p>
                        <div className="flex flex-wrap items-end gap-2">
                            <div className="w-full max-w-60 min-w-0">
                                <Select
                                    aria-label="Periodo"
                                    isDisabled={isClosing}
                                    placeholder="Seleccionar periodo"
                                    size="sm"
                                    items={periods.map((period) => ({ id: period.id, label: `${period.nombre} · ${humanize(period.estado)}` }))}
                                    selectedKey={periodId || null}
                                    onSelectionChange={(key) => {
                                        if (closeLock.current) return;
                                        ++validationRequest.current;
                                        validationBinding.current = null;
                                        ++listRequest.current;
                                        setSelectedClosure(null);
                                        setSelectedAdjustment(null);
                                        setAdjustmentAction(null);
                                        setValidation(null);
                                        setCloseConfirm(null);
                                        if (key !== null) setPeriodId(Number(key));
                                    }}
                                >
                                    {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                </Select>
                            </div>
                            <Button
                                size="sm"
                                color="primary"
                                iconLeading={RefreshCw01}
                                isDisabled={periodsLoading || isClosing}
                                isLoading={isValidating}
                                onClick={() => {
                                    if (periodsError || !periodId) void loadPeriods();
                                    else {
                                        void prevalidate();
                                        void load();
                                    }
                                }}
                            >
                                Actualizar
                            </Button>
                            <Button size="sm" color="secondary" href="/compensaciones/reportes">
                                Reportes y descarga
                            </Button>
                        </div>
                    </div>
                </CompensacionFiltros>
                {periodsError && <AlertMessage tone="error">{periodsError}</AlertMessage>}
                {validationError && <AlertMessage tone="error">{validationError}</AlertMessage>}
                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
                    {metrics.map((metric, index) => {
                        const Icon = metric.icon;
                        return (
                            <CompensacionPanel
                                key={metric.label}
                                title={metric.label}
                                trailing={<Icon aria-hidden="true" className={`size-5 ${metric.tone}`} />}
                            >
                                <p className={`text-display-xs font-semibold tabular-nums ${metric.tone}`}>{metric.value}</p>
                                <p className="mt-1 text-xs text-tertiary">{metric.helper}</p>
                            </CompensacionPanel>
                        );
                    })}
                </div>
                <div className="grid gap-4 lg:grid-cols-2">
                    <CompensacionPanel title="Pendientes Antes de Cerrar">
                        <p className="mt-1 text-sm text-tertiary">
                            {isValidating
                                ? "Revisando el mes…"
                                : !periodId
                                  ? "Selecciona un mes disponible para revisar los pendientes."
                                  : !validation
                                    ? "No hay una validación disponible. Actualiza antes de cerrar."
                                    : `${validation.bloqueos.length} bloqueos · ${validation.advertencias.length} advertencias`}
                        </p>
                        <section className="mt-4 rounded-lg border border-secondary p-3">
                            <h3 className="text-xs font-medium text-tertiary">Opciones de Cierre</h3>
                            <div className="flex flex-col justify-between gap-4 lg:flex-row lg:items-center">
                                <div>
                                    <h3 className="text-xs font-medium text-tertiary">Política de Cierre</h3>
                                    <p className="mt-1 text-xs text-tertiary">Define si el cierre admite saldos como cuentas por pagar.</p>
                                </div>
                                <Select
                                    aria-label="Política de pago"
                                    size="sm"
                                    className="w-full max-w-72 min-w-0"
                                    items={[
                                        { id: "TOTAL", label: "Exigir pago total" },
                                        { id: "PENDIENTE", label: "Permitir cuentas por pagar" },
                                    ]}
                                    selectedKey={requireFullPayment ? "TOTAL" : "PENDIENTE"}
                                    isDisabled={isClosing}
                                    onSelectionChange={(key) => {
                                        if (closeLock.current) return;
                                        ++validationRequest.current;
                                        validationBinding.current = null;
                                        setValidation(null);
                                        setCloseConfirm(null);
                                        setRequireFullPayment(key === "TOTAL");
                                    }}
                                >
                                    {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                </Select>
                            </div>
                        </section>
                        {validation && (
                            <div className="mt-4 space-y-3">
                                {validation.bloqueos.map((item, index) => (
                                    <div key={`${item.codigo}-${index}`} className="rounded-lg border border-error bg-error-secondary p-3">
                                        <p className="text-sm font-semibold text-error-primary">{item.mensaje}</p>
                                        {item.cantidad !== null && <p className="mt-1 text-xs text-tertiary">{item.cantidad} registro(s)</p>}
                                    </div>
                                ))}
                                {validation.advertencias.map((item, index) => (
                                    <div key={`${item.codigo}-${index}`} className="border-warning rounded-lg border bg-warning-secondary p-3">
                                        <p className="text-sm font-semibold text-warning-primary">{item.mensaje}</p>
                                        {item.cantidad !== null && <p className="mt-1 text-xs text-tertiary">{item.cantidad} registro(s)</p>}
                                    </div>
                                ))}
                                {canClose && validation.advertencias.length === 0 && (
                                    <div className="border-success rounded-lg border bg-success-secondary p-3">
                                        <p className="text-sm font-semibold text-success-primary">El período está listo para cerrar.</p>
                                    </div>
                                )}
                            </div>
                        )}
                        {validation && !validation.version?.trim() && (
                            <AlertMessage tone="notice">
                                {
                                    "La prevalidación recibida permite consultar el resumen, pero requiere una versión del servidor para cerrar. Actualiza la prevalidación."
                                }
                            </AlertMessage>
                        )}
                        <div className="mt-4 flex justify-end">
                            <Button
                                size="sm"
                                color="primary"
                                iconLeading={Lock01}
                                isDisabled={!canClose}
                                onClick={() => {
                                    if (canClose && validationBinding.current) setCloseConfirm({ ...validationBinding.current });
                                }}
                            >
                                Cerrar mes
                            </Button>
                        </div>
                    </CompensacionPanel>
                    <CompensacionPanel title="Resumen Aprobado">
                        <p className="mt-1 text-sm text-tertiary">No incluye los sueldos por revisar de la tabla.</p>
                        <dl className="mt-4 divide-y divide-secondary">
                            {[
                                { label: "Bonos incluidos", value: totals?.totalBonos, tone: "text-success-primary" },
                                { label: "Bonos por comisión incluidos", value: totals?.totalComisiones, tone: "text-success-primary" },
                                { label: "Penalidades", value: totals?.totalDescuentos, tone: "text-error-primary" },
                                { label: "Total a pagar", value: totals?.totalPagar, tone: "text-success-primary" },
                                { label: "Total pagado", value: totals?.totalPagado, tone: "text-secondary" },
                                { label: "Saldo pendiente", value: totals?.totalPendiente, tone: "text-warning-primary" },
                            ].map((row) => (
                                <div key={row.label} className="flex justify-between gap-3 py-3 text-sm">
                                    <dt className="text-tertiary">{row.label}</dt>
                                    <dd className={`font-semibold ${row.tone}`}>{row.value === undefined ? "—" : money.format(row.value)}</dd>
                                </div>
                            ))}
                        </dl>
                    </CompensacionPanel>
                </div>
                <CierreMesDetalle key={periodId} periodId={periodId} refreshKey={refreshKey} />
                <CompensacionPanel title="Historial de Cierres">
                    <div className="mb-3">
                        <p className="text-sm text-tertiary">Cada reapertura conserva la versión anterior para auditoría.</p>
                    </div>
                    {closuresError && <AlertMessage tone="error">{closuresError}</AlertMessage>}
                    <DataTable
                        density="compact"
                        columns={closureColumns}
                        data={closureRows}
                        isLoading={isLoading}
                        page={1}
                        totalPages={1}
                        pageSize={20}
                        onPageChange={() => undefined}
                        onPageSizeChange={() => undefined}
                        emptyMessage={closuresError ? "Historial no disponible" : "Este período todavía no tiene cierres"}
                        emptyDescription="Ejecuta la prevalidación y resuelve los bloqueos antes de cerrarlo."
                        renderActions={(row) => {
                            const item = closures.find((entry) => entry.id === Number(row.id));
                            return item ? (
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={Eye}
                                    tooltip="Ver Cierre"
                                    className={compensationTableActionClass}
                                    onClick={() => setSelectedClosure(item)}
                                />
                            ) : null;
                        }}
                    />
                </CompensacionPanel>
                <CompensacionPanel title="Ajustes Posteriores">
                    <div className="mb-3 flex flex-col justify-between gap-3 sm:flex-row sm:items-end">
                        <div>
                            <p className="text-sm text-tertiary">Ingresos o descuentos extraordinarios que requieren una decisión independiente.</p>
                        </div>
                    </div>
                    {!adjustmentsAvailable ? (
                        <AlertMessage tone="error">{adjustmentsError || "No fue posible cargar los ajustes. Actualiza para reintentar."}</AlertMessage>
                    ) : (
                        <DataTable
                            density="compact"
                            columns={adjustmentColumns}
                            data={adjustmentRows}
                            isLoading={isLoading}
                            page={1}
                            totalPages={1}
                            pageSize={20}
                            onPageChange={() => undefined}
                            onPageSizeChange={() => undefined}
                            emptyMessage="No hay ajustes en este período"
                            emptyDescription="Los ajustes aprobados se incorporarán en el siguiente recálculo."
                            renderActions={(row) => {
                                const item = adjustments.find((entry) => entry.id === Number(row.id));
                                if (!item || item.estado !== "PENDIENTE") return null;
                                return (
                                    <div className="flex gap-1">
                                        <ButtonUtility
                                            size="xs"
                                            color="tertiary"
                                            icon={CheckCircle}
                                            tooltip="Aprobar"
                                            className={compensationTableActionClass}
                                            onClick={() => {
                                                setSelectedAdjustment(item);
                                                setAdjustmentAction("APROBAR");
                                            }}
                                        />
                                        <ButtonUtility
                                            size="xs"
                                            color="tertiary"
                                            icon={XClose}
                                            tooltip="Rechazar"
                                            className={compensationTableActionClass}
                                            onClick={() => {
                                                setSelectedAdjustment(item);
                                                setAdjustmentAction("RECHAZAR");
                                            }}
                                        />
                                        <ButtonUtility
                                            size="xs"
                                            color="tertiary"
                                            icon={XCircle}
                                            tooltip="Anular"
                                            className={compensationTableActionClass}
                                            onClick={() => {
                                                setSelectedAdjustment(item);
                                                setAdjustmentAction("ANULAR");
                                            }}
                                        />
                                    </div>
                                );
                            }}
                        />
                    )}
                </CompensacionPanel>
                <CierreDetailModal
                    key={selectedClosure?.id ?? "closed"}
                    item={selectedClosure}
                    canReopen={Boolean(selectedClosure?.estado === "VIGENTE" && selectedPeriod?.estado === "CERRADO")}
                    onClose={() => setSelectedClosure(null)}
                    onChanged={changed}
                />
                <AjustePopup
                    key={`${periodId}:${adjustmentRevision}`}
                    inline
                    isOpen={Boolean(adjustmentsAvailable && canCreateAdjustment)}
                    periodId={periodId}
                    onClose={() => {}}
                    onSaved={changed}
                />
                <AjusteActionModal
                    key={`${selectedAdjustment?.id ?? "closed"}:${adjustmentAction}`}
                    item={selectedAdjustment}
                    action={adjustmentAction}
                    onClose={() => {
                        setSelectedAdjustment(null);
                        setAdjustmentAction(null);
                    }}
                    onSaved={changed}
                />
                {closeConfirm &&
                    validation &&
                    (canClose || isClosing) &&
                    closeConfirm.periodId === periodId &&
                    closeConfirm.requireFullPayment === requireFullPayment &&
                    closeConfirm.version === validation.version && (
                        <CompensacionSurface title="Confirmar cierre mensual" busy={isClosing} onClose={() => setCloseConfirm(null)}>
                            <div className="flex w-full max-w-lg flex-col overflow-hidden rounded-xl bg-primary shadow-xl">
                                <CompensacionDialogHeader title="Confirmar cierre mensual" busy={isClosing} onClose={() => setCloseConfirm(null)} />
                                <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4">
                                    <p className="text-sm text-secondary">
                                        Se cerrará {selectedPeriod?.nombre}. Se congelarán {validation.totales.totalColaboradores} liquidaciones por{" "}
                                        {money.format(validation.totales.totalPagar)}.
                                    </p>
                                    <p className="border-warning rounded-lg border bg-warning-secondary p-4 text-sm text-warning-primary">
                                        El mes quedará cerrado y sus importes guardados. Para corregirlo tendrás que reabrir el mes o registrar un ajuste.
                                    </p>
                                </div>
                                <CompensacionDialogFooter>
                                    <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={isClosing} onClick={() => setCloseConfirm(null)}>
                                        Cancelar
                                    </Button>
                                    <Button
                                        size="sm"
                                        color="primary"
                                        iconLeading={Check}
                                        isLoading={isClosing}
                                        isDisabled={isClosing}
                                        onClick={() => void closePeriod()}
                                    >
                                        Confirmar cierre
                                    </Button>
                                </CompensacionDialogFooter>
                            </div>
                        </CompensacionSurface>
                    )}
            </div>
        </AppLayout>
    );
});
