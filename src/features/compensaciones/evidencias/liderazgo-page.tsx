import { useEffect, useRef, useState } from "react";
import { AlertCircle, CheckCircle, Coins01, RefreshCw01, Save01, Users01, XClose } from "@untitledui/icons";
import { AppLayout } from "@/components/application/app-layout";
import { MonthPicker } from "@/components/application/date-picker/month-picker";
import { Button } from "@/components/base/buttons/button";
import { Checkbox } from "@/components/base/checkbox/checkbox";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { textosEstado } from "@/features/compensaciones/shared/compensacion-estados";
import { CompensacionFiltros } from "@/features/compensaciones/shared/compensacion-filtros";
import { isAdministrator, useOptionalAuth } from "@/providers/auth-provider";
import { NombreCell } from "../shared/compensacion-cells";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { type LiderazgoResult, liderazgoService } from "./liderazgo.service";
import { fechaLima } from "./tarjeta-tercero-form";

const money = (value: number | null | undefined) =>
    value == null ? "Por confirmar" : new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" }).format(value);
const monthLabel = (value: string) =>
    value ? new Intl.DateTimeFormat("es-PE", { month: "long", year: "numeric", timeZone: "UTC" }).format(new Date(`${value.slice(0, 7)}-01T12:00:00Z`)) : "—";
const statusLabels = textosEstado("elegibilidad", ["ELEGIBLE", "NO_ELEGIBLE", "PENDIENTE"]);
const causeMessage = (cause: unknown) => (cause && typeof cause === "object" && "message" in cause ? String(cause.message) : "No se pudo consultar liderazgo");

export const LiderazgoPage = withAlertProvider(() => {
    const auth = useOptionalAuth();
    const notify = useAlert();
    const [month, setMonth] = useState(() => fechaLima().slice(0, 7));
    const [leader, setLeader] = useState(0);
    const [view, setView] = useState<"seguimiento" | "confirmado">("seguimiento");
    const [data, setData] = useState<LiderazgoResult | null>(null);
    const [busy, setBusy] = useState(true);
    const [error, setError] = useState("");
    const [refresh, setRefresh] = useState(0);
    const [status, setStatus] = useState("");
    const [page, setPage] = useState(1);
    const [pageSize, setPageSize] = useState(20);
    const [config, setConfig] = useState(false);
    const [subordinate, setSubordinate] = useState(0);
    const [from, setFrom] = useState("");
    const [to, setTo] = useState("");
    const [hasEnd, setHasEnd] = useState(false);
    const [saving, setSaving] = useState(false);
    const [saveError, setSaveError] = useState("");
    const saveLock = useRef(false);
    const requestBusy = useRef(false);
    const loadedScope = useRef("");
    const lastAutomaticRefresh = useRef(0);
    const isAdmin = isAdministrator(auth?.businessUser);
    const canConfigure = isAdmin && data?.puede_configurar === true && !data?.equipo_automatico;
    useEffect(() => {
        const update = () => {
            if (document.visibilityState !== "visible" || saving || requestBusy.current || Date.now() - lastAutomaticRefresh.current < 1000) return;
            lastAutomaticRefresh.current = Date.now();
            setRefresh((value) => value + 1);
        };
        const timer = window.setInterval(update, 60_000);
        window.addEventListener("focus", update);
        document.addEventListener("visibilitychange", update);
        return () => {
            window.clearInterval(timer);
            window.removeEventListener("focus", update);
            document.removeEventListener("visibilitychange", update);
        };
    }, [saving]);
    useEffect(() => {
        let active = true;
        const scope = `${month}/${leader}`;
        requestBusy.current = true;
        setBusy(true);
        setError("");
        if (loadedScope.current !== scope) setData(null);
        liderazgoService
            .getMonth(month, leader)
            .then((result) => {
                if (active) {
                    loadedScope.current = scope;
                    setData(result);
                }
            })
            .catch((cause) => {
                if (active) setError(causeMessage(cause));
            })
            .finally(() => {
                if (active) {
                    requestBusy.current = false;
                    setBusy(false);
                }
            });
        return () => {
            active = false;
        };
    }, [month, leader, refresh]);
    const selectedLeader = leader || data?.id_jefe || 0;
    const following = view === "seguimiento" && Boolean(data?.seguimiento);
    const calculation = following ? data?.seguimiento : data;
    const evaluationMonth = calculation?.mes_fuente ?? "";
    const filtered = (calculation?.miembros ?? []).filter((item) => !status || item.estado === status);
    const pages = Math.max(1, Math.ceil(filtered.length / pageSize));
    const visiblePage = Math.min(page, pages);
    const changeScope = () => {
        setConfig(false);
        setSubordinate(0);
        setSaveError("");
        setPage(1);
    };
    const clearFilters = () => {
        if (saving) return;
        setMonth(fechaLima().slice(0, 7));
        setLeader(0);
        setStatus("");
        changeScope();
    };
    const save = async () => {
        if (saveLock.current || !canConfigure || !subordinate || !selectedLeader || !from) return;
        if (hasEnd && (!to || to < from)) {
            setSaveError("El último mes no puede ser anterior al inicio");
            return;
        }
        saveLock.current = true;
        setSaving(true);
        setSaveError("");
        try {
            await liderazgoService.saveTeam(selectedLeader, subordinate, from, hasEnd ? to : "");
            notify("success", "Asignación del equipo guardada.");
            setConfig(false);
            setRefresh((value) => value + 1);
        } catch (cause) {
            setSaveError(causeMessage(cause));
        } finally {
            saveLock.current = false;
            setSaving(false);
        }
    };
    const columns: ColumnDef[] = [
        {
            key: "nombre",
            header: "Colaborador",
            width: "32%",
            render: (value, row) => (
                <div>
                    <NombreCell value={value} />
                    <p className="mt-1 text-xs whitespace-nowrap text-tertiary tabular-nums">{String(row.documento)}</p>
                </div>
            ),
        },
        {
            key: "bono_puntualidad",
            header: "Puntualidad y Disciplina",
            align: "right",
            render: (value, row) => (
                <span className="whitespace-nowrap tabular-nums">{row.estado === "PENDIENTE" ? "Por confirmar" : money(Number(value))}</span>
            ),
        },
        {
            key: "estado",
            header: "Estado",
            render: (value) => <CompensacionEstado dominio="elegibilidad" valor={value} />,
        },
        {
            key: "aporte",
            header: "Monto",
            align: "right",
            render: (_value, row) => (
                <span className="whitespace-nowrap tabular-nums">
                    {row.estado === "ELEGIBLE" ? money(calculation?.tarifa) : row.estado === "PENDIENTE" ? "Por confirmar" : money(0)}
                </span>
            ),
        },
        {
            key: "motivo",
            header: "Motivo",
            render: (value, row) => (
                <div className="space-y-1">
                    <p className="text-xs text-tertiary">{String(value || "—")}</p>
                    {Array.isArray(row.causas) &&
                        row.causas.map((cause: { tipo: string; fecha: string; detalle: string; minutos?: number }, index: number) => (
                            <p key={index} className="text-xs text-error-primary">
                                {cause.fecha.split("-").reverse().join("/")} · {cause.detalle}
                                {cause.minutos ? ` · ${cause.minutos} min` : ""}
                            </p>
                        ))}
                </div>
            ),
        },
    ];
    return (
        <AppLayout>
            <div className="flex min-w-0 flex-col gap-4 [&_td]:text-xs">
                <CompensacionHeading section="evidencias" title="Liderazgo" />
                {error && <AlertMessage tone="error">{error}</AlertMessage>}
                <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4 [&>section]:flex [&>section]:flex-col [&>section>div:last-child]:flex-1">
                    {[
                        { label: "Integrantes", value: calculation?.total_equipo ?? "—", icon: Users01, tone: "text-brand-secondary" },
                        {
                            label: following ? "Conservan al Día" : "Generan Bono",
                            value: calculation?.elegibles ?? "—",
                            icon: CheckCircle,
                            tone: "text-success-primary",
                        },
                        {
                            label: "Pierden su Aporte",
                            value: calculation?.perdidos ?? calculation?.miembros.filter((item) => item.estado === "NO_ELEGIBLE").length ?? "—",
                            icon: AlertCircle,
                            tone: "text-error-primary",
                        },
                        {
                            label: following ? "Bono Provisional" : "Bono Liderazgo",
                            value: money(calculation?.importe),
                            icon: Coins01,
                            tone: "text-success-primary",
                        },
                    ].map(({ label, value, icon: Icon, tone }) => (
                        <CompensacionPanel key={label} title={label} trailing={<Icon aria-hidden="true" className={`size-5 shrink-0 ${tone}`} />}>
                            <p className={`text-display-xs font-semibold tabular-nums ${tone}`}>{busy || error ? "—" : value}</p>
                        </CompensacionPanel>
                    ))}
                </div>
                {evaluationMonth && (
                    <p className="text-sm text-secondary">
                        Mes evaluado del equipo: <span className="font-semibold">{monthLabel(evaluationMonth)}</span> · Tarifa por subordinado:{" "}
                        {money(calculation?.tarifa)}
                    </p>
                )}
                {data?.estado === "SIN_JEFE" && <AlertMessage tone="notice">{"No hay una asignación de jefe para este mes."}</AlertMessage>}
                {following && (
                    <p className="text-xs text-tertiary">
                        Avance provisional con asistencia confirmada e incidencias resueltas hasta la fecha. Se actualiza cada minuto y al volver a la página.
                        El importe definitivo se confirma en el cierre mensual.
                    </p>
                )}
                {!following && (
                    <p className="text-xs text-tertiary">
                        Esta vista aplica al mes evaluado la misma regla que se incorpora a la liquidación: quien pierde su bono de puntualidad y disciplina
                        sale del cálculo y los demás siguen sumando. Con el mes abierto el importe es provisional; el definitivo se confirma en el cierre
                        mensual. Este cálculo no acredita un pago.
                    </p>
                )}
                {calculation?.bloqueos.map((item) => (
                    <AlertMessage key={item.codigo} tone="notice">
                        {item.mensaje}
                    </AlertMessage>
                ))}
                <DataTable
                    density="compact"
                    wrapText
                    columns={columns}
                    data={busy || error ? [] : filtered.slice((visiblePage - 1) * pageSize, visiblePage * pageSize).map((item) => ({ ...item }))}
                    isLoading={busy && !data}
                    page={visiblePage}
                    totalPages={pages}
                    pageSize={pageSize}
                    onPageChange={setPage}
                    onPageSizeChange={(size) => {
                        setPageSize(size);
                        setPage(1);
                    }}
                    emptyMessage={error ? "Consulta no disponible" : "Sin integrantes para este mes"}
                    emptyDescription="Revisa el período y el estado seleccionado."
                    toolbar={
                        <CompensacionFiltros toolbar>
                            <div className="flex flex-wrap items-end gap-2 [&_label]:whitespace-nowrap">
                                <div className="w-56">
                                    <Select
                                        label="Vista"
                                        size="sm"
                                        selectedKey={view}
                                        items={[
                                            { id: "seguimiento", label: "Seguimiento del Mes" },
                                            { id: "confirmado", label: "Cálculo de Liquidación" },
                                        ]}
                                        onSelectionChange={(key) => {
                                            setView(key === "confirmado" ? "confirmado" : "seguimiento");
                                            setPage(1);
                                            setStatus("");
                                        }}
                                    >
                                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                    </Select>
                                </div>
                                <fieldset disabled={saving} className="contents">
                                    <MonthPicker
                                        hideLabel
                                        label="Periodo"
                                        value={month}
                                        allowAllMonths={false}
                                        onChange={(value) => {
                                            setMonth(value);
                                            setLeader(0);
                                            changeScope();
                                        }}
                                    />
                                </fieldset>
                                {isAdmin && data && (
                                    <div className="w-64">
                                        <Select
                                            label="Jefe de Sede"
                                            size="sm"
                                            selectedKey={selectedLeader || null}
                                            isDisabled={saving}
                                            placeholder="Selecciona un jefe"
                                            items={data.jefes.map((item) => ({ id: item.id, label: item.nombre }))}
                                            onSelectionChange={(key) => {
                                                setLeader(Number(key) || 0);
                                                changeScope();
                                            }}
                                        >
                                            {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                        </Select>
                                    </div>
                                )}
                                <div className="w-44">
                                    <Select
                                        label="Estado"
                                        size="sm"
                                        selectedKey={status}
                                        items={[{ id: "", label: "Todos los estados" }, ...Object.entries(statusLabels).map(([id, label]) => ({ id, label }))]}
                                        onSelectionChange={(key) => {
                                            setStatus(String(key ?? ""));
                                            setPage(1);
                                        }}
                                    >
                                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                    </Select>
                                </div>
                                <Button size="sm" color="primary" iconLeading={XClose} isDisabled={saving} onClick={clearFilters}>
                                    Limpiar
                                </Button>
                                <Button
                                    size="sm"
                                    color="primary"
                                    iconLeading={RefreshCw01}
                                    isDisabled={busy || saving}
                                    onClick={() => setRefresh((value) => value + 1)}
                                >
                                    Actualizar
                                </Button>
                                {canConfigure && (
                                    <Button
                                        size="sm"
                                        color="secondary"
                                        iconLeading={Users01}
                                        isDisabled={busy || saving || !selectedLeader}
                                        onClick={() => {
                                            setConfig(!config);
                                            setFrom(evaluationMonth.slice(0, 7));
                                            setSubordinate(0);
                                            setHasEnd(false);
                                            setSaveError("");
                                        }}
                                    >
                                        Configurar equipo
                                    </Button>
                                )}
                            </div>
                        </CompensacionFiltros>
                    }
                />
                {config && canConfigure && (
                    <CompensacionPanel title="Asignación de Equipo">
                        <p className="text-xs text-tertiary">Define quién depende del jefe y desde qué mes. No registra un bono manual.</p>
                        <div className="mt-4 flex flex-wrap items-end gap-3">
                            <div className="w-72">
                                <Select
                                    label="Colaborador del equipo"
                                    size="sm"
                                    selectedKey={subordinate || null}
                                    placeholder="Selecciona un colaborador"
                                    isDisabled={saving}
                                    items={data.personas.map((item) => ({ id: item.id, label: `${item.nombre} · ${item.documento}` }))}
                                    onSelectionChange={(key) => {
                                        const id = Number(key) || 0;
                                        setSubordinate(id);
                                        const existing = calculation?.miembros.find((item) => item.id === id);
                                        setFrom(existing?.fecha_desde?.slice(0, 7) || evaluationMonth.slice(0, 7));
                                        setTo(existing?.fecha_hasta?.slice(0, 7) || evaluationMonth.slice(0, 7));
                                        setHasEnd(Boolean(existing?.fecha_hasta));
                                    }}
                                >
                                    {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                </Select>
                            </div>
                            <fieldset disabled={saving} className="contents">
                                <MonthPicker label="Vigente desde" value={from} allowAllMonths={false} onChange={setFrom} />
                            </fieldset>
                            <Checkbox label="Definir último mes" isSelected={hasEnd} isDisabled={saving} onChange={setHasEnd} />
                            {hasEnd && (
                                <fieldset disabled={saving} className="contents">
                                    <MonthPicker label="Último mes" value={to || from} allowAllMonths={false} onChange={setTo} />
                                </fieldset>
                            )}
                            <Button
                                size="sm"
                                color="primary"
                                iconLeading={Save01}
                                isDisabled={!subordinate || !from}
                                isLoading={saving}
                                onClick={() => void save()}
                            >
                                Guardar equipo
                            </Button>
                            <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={saving} onClick={() => setConfig(false)}>
                                Cancelar
                            </Button>
                        </div>
                        {saveError && (
                            <div className="mt-3">
                                <AlertMessage tone="error">{saveError}</AlertMessage>
                            </div>
                        )}
                    </CompensacionPanel>
                )}
            </div>
        </AppLayout>
    );
});
