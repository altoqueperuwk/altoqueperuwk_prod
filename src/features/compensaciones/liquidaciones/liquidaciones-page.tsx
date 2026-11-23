import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { AlertCircle, CheckCircle, Coins01, Eye, RefreshCw01, XClose } from "@untitledui/icons";
import { AppLayout } from "@/components/application/app-layout";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionFiltros } from "@/features/compensaciones/shared/compensacion-filtros";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { useCompensacionRequestScope } from "../shared/use-compensacion-request-scope";
import { liquidationColumns, liquidationRows, liquidationStatus } from "./liquidacion-columns";
import { LiquidacionDetailModal } from "./liquidacion-detail-modal";
import { liquidacionesService } from "./liquidaciones.service";
import type { Liquidacion, PeriodoCompensacion } from "./liquidaciones.types";

const money = new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" });
const message = (cause: unknown) =>
    cause && typeof cause === "object" && "message" in cause ? String(cause.message) : "No fue posible completar la solicitud";
const currentMonth = () => {
    const parts = new Intl.DateTimeFormat("en-CA", { month: "2-digit", timeZone: "America/Lima", year: "numeric" }).formatToParts(new Date());
    return `${parts.find((part) => part.type === "year")?.value}-${parts.find((part) => part.type === "month")?.value}`;
};
export const LiquidacionesPage = withAlertProvider(() => {
    const { isAdministrator, isResolving, userId } = useCompensacionPerfil();
    if (isResolving) return <p role="status">Verificando acceso…</p>;
    return <LiquidacionesMainPage key={`${userId}:${isAdministrator}`} />;
});
const LiquidacionesMainPage = () => {
    const { isAdministrator } = useCompensacionPerfil();
    const notify = useAlert();
    const beginRequest = useCompensacionRequestScope();
    const [periods, setPeriods] = useState<PeriodoCompensacion[]>([]);
    const [periodId, setPeriodId] = useState(0);
    const [items, setItems] = useState<Liquidacion[]>([]);
    const [search, setSearch] = useState("");
    const [status, setStatus] = useState("");
    const [filters, setFilters] = useState({ search: "", status: "" });
    const [page, setPage] = useState(1);
    const [pageSize, setPageSize] = useState(20);
    const [totalPages, setTotalPages] = useState(1);
    const [isLoading, setIsLoading] = useState(true);
    const [isLoadingPeriods, setIsLoadingPeriods] = useState(true);
    const [periodsError, setPeriodsError] = useState("");
    const [listError, setListError] = useState("");

    const [isCalculating, setIsCalculating] = useState(false);
    const [selected, setSelected] = useState<Liquidacion | null>(null);
    const [refreshKey, setRefreshKey] = useState(0);
    const [listKey, setListKey] = useState(0);
    const selectedPeriod = periods.find((period) => period.id === periodId) ?? null;
    const listRequest = useRef(0),
        periodRequest = useRef(0),
        viewVersion = useRef(0),
        mutationLock = useRef(false);
    const changeView = (update: () => void) => {
        ++viewVersion.current;
        ++listRequest.current;
        setItems([]);
        setSelected(null);
        setIsLoading(true);
        setListError("");

        update();
        setListKey((value) => value + 1);
    };
    useEffect(() => {
        if (search === filters.search && status === filters.status) return;
        const timer = setTimeout(() => {
            changeView(() => {
                setPage(1);
                setFilters({ search, status });
            });
        }, 350);
        return () => clearTimeout(timer);
    }, [search, status, filters]);

    const loadPeriods = useCallback(async () => {
        const request = ++periodRequest.current;
        setIsLoadingPeriods(true);
        setPeriodsError("");
        try {
            const rows = await liquidacionesService.getPeriods();
            if (request !== periodRequest.current) return;
            if (!Array.isArray(rows)) throw new Error("No se pudo confirmar la consulta de meses");
            setPeriods(rows);
            setPeriodId((current) =>
                rows.some((row) => row.id === current) ? current : rows.find((row) => row.periodo.slice(0, 7) === currentMonth())?.id || rows[0]?.id || 0,
            );
        } catch (cause) {
            if (request !== periodRequest.current) return;
            setPeriodsError(message(cause));
            setPeriods([]);
            setPeriodId(0);
        } finally {
            if (request === periodRequest.current) setIsLoadingPeriods(false);
        }
    }, []);
    useEffect(() => {
        void loadPeriods();
        return () => {
            ++periodRequest.current;
        };
    }, [loadPeriods, refreshKey]);
    useEffect(() => {
        const request = ++listRequest.current;
        setSelected(null);
        setItems([]);
        setTotalPages(1);
        setListError("");
        if (!periodId) {
            setIsLoading(false);
            return;
        }
        setIsLoading(true);
        void liquidacionesService
            .getList({ periodId, ...filters, page, pageSize })
            .then((result) => {
                if (request !== listRequest.current) return;
                if (!result || !Array.isArray(result.items)) throw new Error("No se pudo confirmar la consulta de sueldos");
                setItems(result.items);
                setTotalPages(Math.max(1, result.totalPages));
            })
            .catch((cause) => {
                if (request === listRequest.current) setListError(message(cause));
            })
            .finally(() => {
                if (request === listRequest.current) setIsLoading(false);
            });
        return () => {
            ++listRequest.current;
        };
    }, [periodId, filters, page, pageSize, refreshKey, listKey]);
    const calculate = async () => {
        if (!isAdministrator || mutationLock.current || isLoadingPeriods || periodsError) return;
        if (!periodId || selectedPeriod?.estado === "CERRADO" || isLoading || Boolean(listError)) return;
        const mounted = beginRequest(),
            version = viewVersion.current;
        const current = () => mounted() && version === viewVersion.current;
        mutationLock.current = true;

        setIsCalculating(true);
        try {
            const result = await liquidacionesService.calculateBatch(periodId);
            if (!current()) return;
            notify("success", "Cálculo del período completado.");
            changeView(() => setRefreshKey((value) => value + 1));
            if (Number(result.errores) > 0) notify("error", `${result.errores} liquidación(es) requieren revisar sus bloqueos.`);
        } catch (cause) {
            if (current()) notify("error", message(cause));
        } finally {
            mutationLock.current = false;
            if (mounted()) {
                setIsCalculating(false);
            }
        }
    };
    const rows = useMemo(() => liquidationRows(items), [items]);
    const unavailable = isLoading || isLoadingPeriods || Boolean(periodsError || listError);
    const metrics = [
        { label: "Sueldos Calculados", value: selectedPeriod?.totalLiquidaciones ?? "—", helper: "Cálculos guardados del mes", Icon: CheckCircle },
        {
            label: "Total a Pagar Guardado",
            value: selectedPeriod?.totalPagar == null ? "—" : money.format(selectedPeriod.totalPagar),
            helper: "Sueldo, bonos y comisiones menos descuentos",
            Icon: Coins01,
        },
        {
            label: "Total Pagado",
            value: selectedPeriod?.totalPagado == null ? "—" : money.format(selectedPeriod.totalPagado),
            helper: "Pagos registrados en el mes",
            Icon: CheckCircle,
        },
        {
            label: "Solicitudes Pendientes",
            value:
                selectedPeriod?.solicitudesAsistenciaPendientes == null || selectedPeriod.eventosPendientes == null
                    ? "—"
                    : selectedPeriod.solicitudesAsistenciaPendientes + selectedPeriod.eventosPendientes,
            helper: "Asistencia y eventos por revisar",
            Icon: AlertCircle,
        },
    ];
    const filterPanel = (
        <CompensacionFiltros toolbar>
            <div className="flex flex-wrap items-end gap-3">
                <div className="w-60">
                    <Input label="Buscar" size="sm" placeholder="Nombre o DNI" value={search} onChange={setSearch} />
                </div>
                <div className="w-48">
                    <Select
                        label="Estado"
                        size="sm"
                        items={[
                            { id: "", label: "Todos los estados" },
                            ...["CALCULADA", "OBSERVADA", "APROBADA", "PAGO_PARCIAL", "PAGADA", "ANULADA", "REEMPLAZADA"].map((value) => ({
                                id: value,
                                label: liquidationStatus(value),
                            })),
                        ]}
                        selectedKey={status}
                        onSelectionChange={(key) => setStatus(String(key ?? ""))}
                    >
                        {(option) => <Select.Item id={option.id}>{option.label}</Select.Item>}
                    </Select>
                </div>
                <div className="w-60">
                    <Select
                        label="Periodo"
                        size="sm"
                        isDisabled={isLoadingPeriods || Boolean(periodsError)}
                        placeholder="Seleccionar mes"
                        items={periods.map((period) => ({ id: period.id, label: period.nombre }))}
                        selectedKey={periodId || null}
                        onSelectionChange={(key) =>
                            changeView(() => {
                                setPeriodId(key ? Number(key) : 0);
                                setPage(1);
                                setRefreshKey((value) => value + 1);
                            })
                        }
                    >
                        {(option) => <Select.Item id={option.id}>{option.label}</Select.Item>}
                    </Select>
                </div>
                <Button
                    size="sm"
                    color="primary"
                    iconLeading={XClose}
                    onClick={() =>
                        changeView(() => {
                            setStatus("");
                            setSearch("");
                            setPage(1);
                            setFilters({ search: "", status: "" });
                        })
                    }
                >
                    Limpiar
                </Button>
                <Button size="sm" color="primary" iconLeading={RefreshCw01} onClick={() => changeView(() => setRefreshKey((value) => value + 1))}>
                    Actualizar
                </Button>
            </div>
        </CompensacionFiltros>
    );
    return (
        <AppLayout>
            <div className="min-w-0 space-y-4 [&_td]:text-xs">
                <CompensacionHeading section="liquidaciones" title="Sueldos" />
                {!isAdministrator && <p className="text-xs text-tertiary">Consulta de solo lectura.</p>}
                {isLoadingPeriods && <p role="status">Cargando meses…</p>}
                {periodsError && <AlertMessage tone="error">{periodsError}</AlertMessage>}
                {listError && <AlertMessage tone="error">{listError}</AlertMessage>}

                {periodsError && (
                    <Button size="sm" color="primary" iconLeading={RefreshCw01} onClick={() => void loadPeriods()}>
                        Reintentar
                    </Button>
                )}
                <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
                    {metrics.map((metric) => (
                        <CompensacionPanel
                            key={metric.label}
                            title={metric.label}
                            trailing={<metric.Icon aria-hidden="true" className="size-5 text-brand-secondary" />}
                        >
                            <p className="text-display-xs font-semibold text-primary tabular-nums">{unavailable ? "—" : metric.value}</p>
                            <p className="mt-1 text-xs text-tertiary">{metric.helper}</p>
                        </CompensacionPanel>
                    ))}
                </div>
                {selectedPeriod && <CompensacionEstado dominio="periodo" valor={selectedPeriod.estado} prefijo={`${selectedPeriod.nombre} · `} />}
                {isAdministrator && (
                    <div className="flex flex-wrap gap-2">
                        <Button
                            size="sm"
                            color="primary"
                            iconLeading={RefreshCw01}
                            isDisabled={unavailable || !periodId || selectedPeriod?.estado === "CERRADO" || isCalculating}
                            isLoading={isCalculating}
                            onClick={() => void calculate()}
                        >
                            Calcular sueldos
                        </Button>
                        <Button size="sm" color="secondary" iconLeading={Eye} href="/compensaciones/reportes">
                            Reportes y descarga
                        </Button>
                    </div>
                )}
                {periodsError || listError ? (
                    <div className="rounded-xl border border-secondary bg-primary px-3 py-2.5">{filterPanel}</div>
                ) : (
                    <DataTable
                        density="compact"
                        toolbar={filterPanel}
                        columns={liquidationColumns}
                        data={rows}
                        isLoading={isLoading || isLoadingPeriods}
                        page={page}
                        totalPages={totalPages}
                        pageSize={pageSize}
                        onPageChange={(value) => changeView(() => setPage(value))}
                        onPageSizeChange={(value) =>
                            changeView(() => {
                                setPageSize(value);
                                setPage(1);
                            })
                        }
                        emptyMessage="No hay liquidaciones calculadas"
                        emptyDescription={
                            isAdministrator ? "Aún no hay cálculos guardados que coincidan con los filtros." : "No hay cálculos disponibles para esta consulta."
                        }
                        renderActions={(row) => {
                            const entry = items.find((item) => item.id === Number(row.id));
                            return entry ? (
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={Eye}
                                    tooltip="Ver detalle"
                                    className={compensationTableActionClass}
                                    onClick={() => setSelected(entry)}
                                />
                            ) : null;
                        }}
                    />
                )}
                {!periodId && !isLoadingPeriods && !periodsError && (
                    <p className="text-xs text-tertiary">
                        No existe un período de compensaciones disponible. Actualiza para volver a consultar el mes vigente.
                    </p>
                )}
                <LiquidacionDetailModal
                    readOnly={!isAdministrator}
                    item={selected}
                    onClose={() => setSelected(null)}
                    onChanged={() => changeView(() => setRefreshKey((value) => value + 1))}
                />
            </div>
        </AppLayout>
    );
};
