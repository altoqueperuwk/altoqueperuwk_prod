import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { AlertCircle, Clock, Edit03, UserCheck01, Users03, XClose } from "@untitledui/icons";
import { motion } from "motion/react";
import { AppLayout } from "@/components/application/app-layout";
import { MonthPicker } from "@/components/application/date-picker/month-picker";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionFiltros } from "@/features/compensaciones/shared/compensacion-filtros";
import { sucursalService } from "@/services/sucursal.service";
import { CompensacionDatePicker } from "../shared/compensacion-date-picker";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { AsistenciaCorrectionModal } from "./asistencia-correction-modal";
import { AsistenciaHeader } from "./asistencia-header";
import { AsistenciaSolicitudesTable } from "./asistencia-solicitudes-table";
import { AsistenciaArchivoPanel, AsistenciaStatusBadge } from "./asistencia-status-badge";
import { AsistenciaUploadModal } from "./asistencia-upload-modal";
import { asistenciaService } from "./asistencia.service";
import type { AsistenciaCabecera, AsistenciaJornada, AsistenciaResumen, AsistenciaSolicitud } from "./asistencia.types";
import { SolicitudResolverModal } from "./solicitud-resolver-modal";

const emptySummary: AsistenciaResumen = {
    integrantes: 0,
    jornadas: 0,
    tardanzas: 0,
    faltasEntrada: 0,
    faltasSalida: 0,
    ausencias: 0,
    diasCompletos: 0,
    pendientes: 0,
};
const dateFormatter = new Intl.DateTimeFormat("es-PE", { day: "2-digit", month: "short", year: "numeric", timeZone: "UTC" });
const tableDateFormatter = new Intl.DateTimeFormat("es-PE", { day: "2-digit", month: "2-digit", year: "numeric", timeZone: "UTC" });
const timeFormatter = new Intl.DateTimeFormat("es-PE", { hour: "2-digit", hour12: false, minute: "2-digit", timeZone: "America/Lima" });
const formatDate = (value: string | null) => (value ? dateFormatter.format(new Date(`${value.slice(0, 10)}T12:00:00Z`)) : "—");
const formatTime = (value: string | null) => (value ? timeFormatter.format(new Date(value)) : "—");
const humanize = (value: string) =>
    value
        .toLocaleLowerCase("es-PE")
        .replaceAll("_", " ")
        .replace(/^./, (letter) => letter.toLocaleUpperCase("es-PE"));

const limaDateParts = () => {
    const parts = new Intl.DateTimeFormat("en-CA", { day: "2-digit", month: "2-digit", timeZone: "America/Lima", year: "numeric" }).formatToParts(new Date());
    const part = (type: Intl.DateTimeFormatPartTypes) => parts.find((item) => item.type === type)?.value ?? "";
    return { year: Number(part("year")), month: Number(part("month")), day: Number(part("day")) };
};
const initialRange = () => {
    const current = limaDateParts();
    const last = new Date(Date.UTC(current.year, current.month, 0)).getUTCDate();
    return {
        from: `${current.year}-${String(current.month).padStart(2, "0")}-01`,
        to: `${current.year}-${String(current.month).padStart(2, "0")}-${String(last).padStart(2, "0")}`,
    };
};

export const AsistenciaPage = withAlertProvider(() => {
    const profile = useCompensacionPerfil();
    if (profile.isResolving)
        return (
            <AppLayout>
                <p role="status">Verificando acceso a Asistencia…</p>
            </AppLayout>
        );
    return (
        <AsistenciaContent
            key={`${profile.userId}:${profile.isAdvisor}:${profile.isFacturacion}:${profile.isStoreManager}:${profile.isPagos}:${profile.isMarketing}`}
        />
    );
});

const AsistenciaContent = () => {
    const { isAdvisor: isAtc, isFacturacion, isStoreManager, isPagos, isMarketing } = useCompensacionPerfil();
    const isAdvisor = isAtc || isFacturacion || isPagos || isMarketing;
    const notify = useAlert();
    const [range, setRange] = useState(initialRange);
    const [draftFrom, setDraftFrom] = useState(range.from);
    const [draftTo, setDraftTo] = useState(range.to);
    const [search, setSearch] = useState("");
    const [appliedSearch, setAppliedSearch] = useState("");
    const [idSucursal, setIdSucursal] = useState(0);
    const [appliedSucursal, setAppliedSucursal] = useState(0);
    const [status, setStatus] = useState("");
    const [appliedStatus, setAppliedStatus] = useState("");
    const [branches, setBranches] = useState<Array<{ id: number; label: string }>>([]);
    const [jornadas, setJornadas] = useState<AsistenciaJornada[]>([]);
    const [summary, setSummary] = useState<AsistenciaResumen>(emptySummary);
    const [requests, setRequests] = useState<AsistenciaSolicitud[]>([]);
    const [requestPage, setRequestPage] = useState(1);
    const [requestPageSize, setRequestPageSize] = useState(20);
    const [requestTotal, setRequestTotal] = useState(0);
    const [requestPages, setRequestPages] = useState(1);
    const [cabecera, setCabecera] = useState<AsistenciaCabecera | null>(null);
    const [isLoading, setIsLoading] = useState(true);
    const [loadError, setLoadError] = useState<string | null>(null);
    const [requestsError, setRequestsError] = useState<string | null>(null);
    const [page, setPage] = useState(1);
    const [pageSize, setPageSize] = useState(20);
    const [totalPages, setTotalPages] = useState(1);
    const [uploadRevision, setUploadRevision] = useState(0);
    const [correctionItem, setCorrectionItem] = useState<AsistenciaJornada | null>(null);
    const [resolution, setResolution] = useState<{ solicitud: AsistenciaSolicitud; decision: "APROBADA" | "RECHAZADA" } | null>(null);
    const [refreshKey, setRefreshKey] = useState(0);
    const requestVersion = useRef(0);

    useEffect(() => {
        if (isAdvisor || isStoreManager) return;
        let active = true;
        sucursalService
            .getList()
            .then((items) => {
                if (active) setBranches(items.map((item) => ({ id: Number(item.id), label: String(item.nombre ?? "") })));
            })
            .catch(() => {
                if (active) notify("error", "No se pudieron cargar las sedes.");
            });
        return () => {
            active = false;
        };
    }, [notify, isAdvisor, isStoreManager]);

    const loadData = useCallback(async () => {
        const version = ++requestVersion.current;
        setIsLoading(true);
        setLoadError(null);
        setRequestsError(null);
        setCorrectionItem(null);
        setResolution(null);
        setCabecera(null);
        const [journeysResult, requestsResult] = await Promise.allSettled([
            asistenciaService.getJornadas({
                from: range.from,
                to: range.to,
                search: appliedSearch,
                idSucursal: appliedSucursal,
                estado: appliedStatus,
                page,
                pageSize,
            }),
            asistenciaService.getSolicitudes({
                from: range.from,
                to: range.to,
                estado: isAdvisor ? "" : "PENDIENTE",
                page: requestPage,
                pageSize: requestPageSize,
            }),
        ]);
        if (version !== requestVersion.current) return;
        if (journeysResult.status === "fulfilled") {
            setJornadas(journeysResult.value.items);
            setSummary(journeysResult.value.summary);
            setTotalPages(Math.max(1, journeysResult.value.totalPages));
            setCabecera(journeysResult.value.cabecera);
        } else {
            setJornadas([]);
            setSummary(emptySummary);
            setTotalPages(1);
            setLoadError(journeysResult.reason instanceof Error ? journeysResult.reason.message : "No fue posible cargar la asistencia");
            notify("error", journeysResult.reason instanceof Error ? journeysResult.reason.message : "No fue posible cargar la asistencia");
        }
        if (requestsResult.status === "fulfilled") {
            setRequests(requestsResult.value.items);
            setRequestTotal(requestsResult.value.total);
            setRequestPages(requestsResult.value.totalPages);
            if (requestPage > Math.max(1, requestsResult.value.totalPages)) setRequestPage(Math.max(1, requestsResult.value.totalPages));
        } else {
            setRequests([]);
            setRequestTotal(0);
            setRequestPages(1);
            setRequestsError(requestsResult.reason instanceof Error ? requestsResult.reason.message : "No fue posible cargar las solicitudes");
            notify("error", requestsResult.reason instanceof Error ? requestsResult.reason.message : "No fue posible cargar las solicitudes");
        }
        setIsLoading(false);
    }, [notify, appliedSearch, appliedStatus, appliedSucursal, isAdvisor, page, pageSize, range.from, range.to, refreshKey, requestPage, requestPageSize]);

    useEffect(() => {
        void loadData();
        return () => {
            requestVersion.current += 1;
        };
    }, [loadData]);

    useEffect(() => {
        if (!draftFrom || !draftTo || draftTo < draftFrom) return;
        if (search === appliedSearch && idSucursal === appliedSucursal && status === appliedStatus && draftFrom === range.from && draftTo === range.to) return;
        const timer = setTimeout(() => {
            setPage(1);
            setRequestPage(1);
            setRange({ from: draftFrom, to: draftTo });
            setAppliedSearch(search);
            setAppliedSucursal(idSucursal);
            setAppliedStatus(status);
        }, 350);
        return () => clearTimeout(timer);
    }, [search, idSucursal, status, draftFrom, draftTo, appliedSearch, appliedSucursal, appliedStatus, range.from, range.to]);

    const clearFilters = () => {
        const current = initialRange();
        setDraftFrom(current.from);
        setDraftTo(current.to);
        setRange(current);
        setSearch("");
        setAppliedSearch("");
        setIdSucursal(0);
        setAppliedSucursal(0);
        setStatus("");
        setAppliedStatus("");
        setPage(1);
        setRequestPage(1);
        setRefreshKey((value) => value + 1);
    };

    const rows = useMemo<Record<string, unknown>[]>(
        () =>
            jornadas.map((item) => ({
                id: item.id,
                fecha: item.fecha,
                persona: item.colaboradorNombre,
                documento: item.colaboradorDocumento,
                entrada: item.entradaReal,
                salida: item.salidaReal,
                estado_entrada: item.ingresoJustificado ? "JUSTIFICADO" : item.estadoEntrada,
                estado_salida: item.salidaJustificada ? "JUSTIFICADO" : item.estadoSalida,
                tardanza: item.minutosTardanza,
                extras: item.minutosExtra,
                estado: item.estadoDia,
                dia_justificado: item.diaJustificado,
                sede: item.sucursalNombre,
                cargo: item.cargoNombre,
            })),
        [jornadas],
    );
    const columns: ColumnDef[] = [
        {
            key: "fecha",
            header: "Fecha",
            width: "10%",
            render: (value) => (
                <span className="whitespace-nowrap tabular-nums">{tableDateFormatter.format(new Date(`${String(value).slice(0, 10)}T12:00:00Z`))}</span>
            ),
        },
        {
            key: "persona",
            header: "Colaborador",
            width: "20%",
            render: (value, row) => (
                <div className="flex min-w-0 flex-col items-start gap-1.5">
                    <span className="font-medium break-words text-primary">{String(value || "—")}</span>
                    <span className="text-xs whitespace-nowrap text-tertiary tabular-nums">{String(row.documento || "—")}</span>
                </div>
            ),
        },
        { key: "sede", header: "Sede", width: "10%" },
        { key: "entrada", header: "Entrada", render: (value) => <span className="font-medium tabular-nums">{formatTime(value ? String(value) : null)}</span> },
        {
            key: "estado_entrada",
            header: "Estado entrada",
            render: (value) => <AsistenciaStatusBadge code={value ? String(value) : undefined} side="entrada" />,
        },
        { key: "salida", header: "Salida", render: (value) => <span className="font-medium tabular-nums">{formatTime(value ? String(value) : null)}</span> },
        { key: "estado_salida", header: "Estado salida", render: (value) => <AsistenciaStatusBadge code={value ? String(value) : undefined} side="salida" /> },
        {
            key: "tardanza",
            header: "Min. tarde",
            render: (value) => <span className={Number(value) > 0 ? "font-medium text-warning-primary" : "text-tertiary"}>{Number(value)} min</span>,
        },
        { key: "extras", header: "Min. extra", render: (value) => `${Number(value)} min` },
        {
            key: "estado",
            header: "Estado del día",
            render: (value, row) => (
                <div className="flex flex-col gap-1">
                    <AsistenciaStatusBadge code={value ? String(value) : undefined} />
                    {row.dia_justificado === true && <span className="text-xs text-brand-secondary">Día justificado</span>}
                </div>
            ),
        },
    ];

    const metrics = [
        { label: "Integrantes Detectados", value: summary.integrantes, helper: `${summary.jornadas} jornadas`, icon: Users03, tone: "text-brand-secondary" },
        { label: "Tardanzas", value: summary.tardanzas, helper: "Luego de la tolerancia", icon: Clock, tone: "text-warning-primary" },
        { label: "Faltas de Salida", value: summary.faltasSalida, helper: "Solo entrada detectada", icon: AlertCircle, tone: "text-error-primary" },
        { label: "Faltas de Entrada", value: summary.faltasEntrada, helper: "Solo salida detectada", icon: AlertCircle, tone: "text-error-primary" },
        { label: "Días Completos", value: summary.diasCompletos, helper: "Entrada y salida detectadas", icon: UserCheck01, tone: "text-success-primary" },
    ];

    return (
        <AppLayout>
            <div className="flex min-w-0 flex-col gap-4 [&_td]:text-xs">
                <AsistenciaHeader personal={isAdvisor} />
                {loadError && <AlertMessage tone="error">{loadError}</AlertMessage>}

                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-5">
                    {metrics.map((metric, index) => {
                        const Icon = metric.icon;
                        return (
                            <motion.div
                                key={metric.label}
                                initial={{ opacity: 0, y: 8 }}
                                animate={{ opacity: 1, y: 0 }}
                                transition={{ duration: 0.2, delay: index * 0.035 }}
                                className="min-w-0"
                            >
                                <CompensacionPanel title={metric.label} trailing={<Icon aria-hidden="true" className={`size-5 shrink-0 ${metric.tone}`} />}>
                                    <p className={`text-display-xs font-semibold tabular-nums ${metric.tone}`}>{isLoading || loadError ? "—" : metric.value}</p>
                                    <p className="mt-1 text-xs text-tertiary">{metric.helper}</p>
                                </CompensacionPanel>
                            </motion.div>
                        );
                    })}
                </div>

                {requestsError && <AlertMessage tone="error">No se pudieron consultar las solicitudes: {requestsError}</AlertMessage>}
                {
                    <AsistenciaSolicitudesTable
                        isLoading={isLoading}
                        loadError={requestsError}
                        readOnly={isAdvisor}
                        requests={requests}
                        page={requestPage}
                        pageSize={requestPageSize}
                        totalPages={requestPages}
                        total={requestTotal}
                        onPageChange={setRequestPage}
                        onPageSizeChange={(size) => {
                            setRequestPageSize(size);
                            setRequestPage(1);
                        }}
                        onReviewed={() => setRefreshKey((value) => value + 1)}
                        onResolve={(solicitud, decision) => setResolution({ solicitud, decision })}
                    />
                }

                {!isAdvisor && !isStoreManager && (
                    <div className="grid items-stretch gap-4 xl:grid-cols-2">
                        <AsistenciaUploadModal
                            key={uploadRevision}
                            inline
                            isOpen
                            onClose={() => setUploadRevision((value) => value + 1)}
                            onConfirmed={() => {
                                setUploadRevision((value) => value + 1);
                                setRefreshKey((value) => value + 1);
                            }}
                        />
                        <AsistenciaArchivoPanel cabecera={cabecera} isLoading={isLoading} />
                    </div>
                )}

                <DataTable
                    wrapText
                    density="compact"
                    toolbar={
                        <CompensacionFiltros toolbar>
                            <div className="flex flex-wrap items-end gap-2.5">
                                {!isAdvisor && (
                                    <div className="w-56">
                                        <Input aria-label="Persona" size="sm" placeholder="Nombre o DNI" value={search} onChange={setSearch} />
                                    </div>
                                )}
                                {!isAdvisor && !isStoreManager && (
                                    <div className="w-48">
                                        <Select
                                            label="Sede"
                                            className="[&>label]:sr-only"
                                            size="sm"
                                            items={[{ id: 0, label: "Todas" }, ...branches]}
                                            selectedKey={idSucursal}
                                            onSelectionChange={(key) => setIdSucursal(key !== null ? Number(key) : 0)}
                                        >
                                            {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                        </Select>
                                    </div>
                                )}
                                <div className="w-48">
                                    <Select
                                        label="Estado"
                                        className="[&>label]:sr-only"
                                        size="sm"
                                        items={[
                                            { id: "", label: "Todos los estados" },
                                            ...[
                                                "COMPLETO",
                                                "FALTA_ENTRADA",
                                                "FALTA_SALIDA",
                                                "AUSENTE",
                                                "PENDIENTE",
                                                "JUSTIFICADO",
                                                "VACACIONES",
                                                "LICENCIA",
                                                "DESCANSO",
                                            ].map((value) => ({ id: value, label: humanize(value) })),
                                        ]}
                                        selectedKey={status}
                                        onSelectionChange={(key) => setStatus(key !== null ? String(key) : "")}
                                    >
                                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                    </Select>
                                </div>
                                <div className="w-44">
                                    <CompensacionDatePicker hideLabel label="Desde" value={draftFrom} onChange={setDraftFrom} />
                                </div>
                                <div className="w-44">
                                    <CompensacionDatePicker hideLabel label="Hasta" value={draftTo} onChange={setDraftTo} />
                                </div>
                                <MonthPicker
                                    hideLabel
                                    label="Periodo"
                                    value={draftFrom.slice(0, 7)}
                                    allowAllMonths={false}
                                    onChange={(month) => {
                                        const [year, m] = month.split("-").map(Number);
                                        setDraftFrom(`${month}-01`);
                                        setDraftTo(`${month}-${new Date(Date.UTC(year, m, 0)).getUTCDate()}`);
                                    }}
                                />
                                <Button size="sm" color="secondary" iconLeading={XClose} onClick={clearFilters}>
                                    Limpiar
                                </Button>
                            </div>
                        </CompensacionFiltros>
                    }
                    columns={columns}
                    data={rows}
                    isLoading={isLoading}
                    page={page}
                    totalPages={totalPages}
                    pageSize={pageSize}
                    onPageChange={setPage}
                    onPageSizeChange={(size) => {
                        setPageSize(size);
                        setPage(1);
                    }}
                    emptyMessage="No hay jornadas en el período"
                    emptyDescription={isAdvisor ? "No tienes marcaciones en el período seleccionado." : "Confirma una carga del huellero o cambia los filtros."}
                    renderActions={(row) => {
                        const item = jornadas.find((journey) => journey.id === Number(row.id));
                        return item ? (
                            <ButtonUtility
                                size="xs"
                                color="tertiary"
                                icon={Edit03}
                                tooltip={isAdvisor ? "Solicitud de corrección" : "Editar asistencia"}
                                className={compensationTableActionClass}
                                onClick={() => setCorrectionItem(item)}
                            />
                        ) : null;
                    }}
                />

                <AsistenciaCorrectionModal
                    personal={isAdvisor}
                    isOpen={correctionItem !== null}
                    onClose={() => setCorrectionItem(null)}
                    onSave={() => {
                        setCorrectionItem(null);
                        setRefreshKey((value) => value + 1);
                    }}
                    jornada={correctionItem}
                />
                {!isAdvisor && (
                    <SolicitudResolverModal
                        solicitud={resolution?.solicitud ?? null}
                        decision={resolution?.decision ?? null}
                        onClose={() => setResolution(null)}
                        onSave={() => {
                            setResolution(null);
                            setRefreshKey((value) => value + 1);
                        }}
                    />
                )}
            </div>
        </AppLayout>
    );
};
