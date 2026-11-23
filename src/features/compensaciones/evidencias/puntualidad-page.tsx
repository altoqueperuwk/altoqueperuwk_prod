import { useEffect, useRef, useState } from "react";
import { InfoCircle, RefreshCw01, XClose } from "@untitledui/icons";
import { Link } from "react-router";
import { AppLayout } from "@/components/application/app-layout";
import { MonthPicker } from "@/components/application/date-picker/month-picker";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Select } from "@/components/base/select/select";
import { AlertMessage, withAlertProvider } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { estadoVisual, opcionesEstado, textosEstado } from "@/features/compensaciones/shared/compensacion-estados";
import { DescuentoPersonalTable } from "../liquidaciones/descuento-personal-table";
import { NombreCell } from "../shared/compensacion-cells";
import { CompensacionFiltros } from "../shared/compensacion-filtros";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { type PuntualidadItem, puntualidadService } from "./puntualidad.service";

const money = new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" });
const time = new Intl.DateTimeFormat("es-PE", { hour: "2-digit", minute: "2-digit", hour12: false, timeZone: "America/Lima" });
const labels = textosEstado("elegibilidad", ["CONSERVA", "PERDIDO", "SIN_DATOS", "REVISAR", "SIN_TARIFA", "NO_APLICA"]);
/** Marketing no tiene descuento por minuto de Tardanza: muestra los minutos solo como dato informativo. */
const puntualidadColumnas = (sinDescuentoTardanza: boolean): ColumnDef[] => [
    {
        key: "nombre",
        header: "Colaborador",
        width: "22%",
        render: (v, row) => (
            <div>
                <NombreCell value={v} />
                <p className="mt-1 text-xs whitespace-nowrap text-tertiary tabular-nums">{String(row.documento ?? "—")}</p>
            </div>
        ),
    },
    { key: "sede", header: "Sede", width: "10%" },
    {
        key: "horarios",
        header: "Horario",
        render: (v) => {
            const schedules = v as PuntualidadItem["horarios"];
            return schedules?.length ? schedules.map((s) => `${s.entrada}–${s.salida}`).join(" / ") : "Sin horario";
        },
    },
    {
        key: "tardanzas",
        header: "Tardanzas",
        align: "right",
        render: (v, row) => (
            <div>
                <p>
                    {String(v)} {Number(v) === 1 ? "tardanza" : "tardanzas"}
                </p>
                {!sinDescuentoTardanza && (
                    <p className="whitespace-nowrap text-secondary tabular-nums">−{money.format(Number(row.descuento_tardanzas ?? 0))}</p>
                )}
            </div>
        ),
    },
    { key: "minutos_tarde", header: "Min. tarde", align: "right", render: (v) => `${Number(v ?? 0)} min` },
    {
        key: "minutos_salida_anticipada",
        header: "Salida anticipada",
        align: "right",
        render: (v, row) => (
            <div>
                <p>
                    {Number(v ?? 0)} min · {Number(row.salidas_anticipadas ?? 0)} {Number(row.salidas_anticipadas) === 1 ? "salida" : "salidas"}
                </p>
                <p className="whitespace-nowrap text-secondary tabular-nums">−{money.format(Number(row.descuento_salidas_anticipadas ?? 0))}</p>
            </div>
        ),
    },
    {
        key: "importe",
        header: "Monto",
        align: "right",
        render: (v, row) => (
            <span className="text-secondary tabular-nums">
                {["SIN_DATOS", "REVISAR", "SIN_TARIFA"].includes(String(row.estado)) ? "Por evaluar" : money.format(Number(v))}
            </span>
        ),
    },
    {
        key: "estado",
        header: "Estado",
        render: (v, row) => {
            const first = (row.detalle_tardanzas as PuntualidadItem["detalle_tardanzas"])?.[0];
            const detail = [
                String(row.motivo ?? ""),
                first
                    ? `${first.fecha.split("-").reverse().join("/")} · Entrada ${time.format(new Date(first.entrada_real))}, horario ${time.format(new Date(first.entrada_programada))} · ${first.minutos} min`
                    : "",
            ]
                .filter(Boolean)
                .join(". ");
            return (
                <div className="max-w-sm">
                    <div className="flex flex-wrap items-center gap-1">
                        <CompensacionEstado dominio="elegibilidad" valor={v} />
                        {detail && (
                            <ButtonUtility
                                size="xs"
                                color="tertiary"
                                icon={InfoCircle}
                                tooltip={detail}
                                aria-label={`Ver detalle de puntualidad de ${String(row.nombre)}`}
                                className={compensationTableActionClass}
                            />
                        )}
                    </div>
                    {Number(row.descuentos_sin_tarifa) > 0 && (
                        <p className="mt-1 text-xs text-error-primary">Descuento pendiente: falta configurar la tarifa por minuto.</p>
                    )}
                </div>
            );
        },
    },
];
const currentMonth = () => {
    const parts = new Intl.DateTimeFormat("en-CA", { year: "numeric", month: "2-digit", timeZone: "America/Lima" }).formatToParts(new Date());
    return `${parts.find((p) => p.type === "year")?.value}-${parts.find((p) => p.type === "month")?.value}`;
};

export const PuntualidadPage = withAlertProvider(() => {
    const { isAdvisor: isAtc, isFacturacion, isPagos, isMarketing } = useCompensacionPerfil();
    const isAdvisor = isAtc || isFacturacion || isPagos || isMarketing;
    const prefijo = isFacturacion ? "FAC" : isPagos ? "PAG" : isMarketing ? "MKT" : "ATC";
    const perfilDescuento = isFacturacion ? "FACTURACION" : isPagos ? "PAGOS" : isMarketing ? "MARKETING" : undefined;
    const [month, setMonth] = useState(currentMonth);
    const [branch, setBranch] = useState("");
    const [collaborator, setCollaborator] = useState(0);
    const [status, setStatus] = useState("");
    const [items, setItems] = useState<PuntualidadItem[]>([]);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState("");
    const [refresh, setRefresh] = useState(0);
    const [page, setPage] = useState(1);
    const [pageSize, setPageSize] = useState(20);
    const request = useRef(0);
    useEffect(() => {
        const version = ++request.current;
        setItems([]);
        setError("");
        if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) {
            setError("Selecciona un mes válido");
            setLoading(false);
            return;
        }
        setLoading(true);
        puntualidadService
            .getMonth(month)
            .then((rows) => {
                if (version === request.current) setItems(rows);
            })
            .catch((cause) => {
                if (version === request.current) setError(cause instanceof Error ? cause.message : "No fue posible consultar la puntualidad");
            })
            .finally(() => {
                if (version === request.current) setLoading(false);
            });
        return () => {
            ++request.current;
        };
    }, [month, refresh]);
    const branches = [...new Set(items.map((row) => row.sede))].sort((a, b) => a.localeCompare(b, "es-PE"));
    const collaborators = items.filter((row) => !branch || row.sede === branch).sort((a, b) => a.nombre.localeCompare(b.nombre, "es-PE"));
    const filtered = items.filter(
        (row) =>
            (isAdvisor || !branch || row.sede === branch) &&
            (isAdvisor || !collaborator || row.id_colaborador === collaborator) &&
            (!status || estadoVisual("elegibilidad", row.estado).label === estadoVisual("elegibilidad", status).label),
    );
    const totalPages = Math.max(1, Math.ceil(filtered.length / pageSize));
    const visiblePage = Math.min(page, totalPages);
    const metrics = [
        ["Conservan el Bono", items.filter((row) => row.estado === "CONSERVA").length, "text-success-primary"],
        ["Pierden el Bono", items.filter((row) => row.estado === "PERDIDO").length, "text-error-primary"],
        ["Por Evaluar", items.filter((row) => !["CONSERVA", "PERDIDO", "NO_APLICA"].includes(row.estado)).length, "text-warning-primary"],
    ] as const;
    return (
        <AppLayout>
            <div className="flex min-w-0 flex-col gap-4 [&_td]:text-xs">
                <CompensacionHeading section="asistencia" title={isAdvisor ? "Bono Puntualidad y Disciplina" : "Puntualidad"} />
                {!isAdvisor && (
                    <div className="grid gap-4 sm:grid-cols-3">
                        {metrics.map(([label, value, tone]) => (
                            <CompensacionPanel key={label} title={label}>
                                <p className={`text-display-xs font-semibold tabular-nums ${tone}`}>{loading || error ? "—" : value}</p>
                            </CompensacionPanel>
                        ))}
                    </div>
                )}
                <section aria-label="Seguimiento de puntualidad" className="min-w-0">
                    {isAdvisor && <h2 className="mb-3 text-sm font-semibold text-primary">Puntualidad</h2>}
                    {error && <AlertMessage tone="error">{error}</AlertMessage>}
                    <DataTable
                        density="compact"
                        toolbar={
                            <CompensacionFiltros toolbar>
                                <div className="flex flex-wrap items-end gap-2">
                                    <MonthPicker
                                        hideLabel
                                        label="Periodo"
                                        value={month}
                                        allowAllMonths={false}
                                        onChange={(value) => {
                                            setMonth(value);
                                            setBranch("");
                                            setCollaborator(0);
                                            setPage(1);
                                        }}
                                    />
                                    {!isAdvisor && (
                                        <>
                                            <div className="w-44">
                                                <Select
                                                    label="Sede"
                                                    size="sm"
                                                    selectedKey={branch}
                                                    isDisabled={loading}
                                                    items={[{ id: "", label: "Todas las sedes" }, ...branches.map((value) => ({ id: value, label: value }))]}
                                                    onSelectionChange={(key) => {
                                                        setBranch(String(key ?? ""));
                                                        setCollaborator(0);
                                                        setPage(1);
                                                    }}
                                                >
                                                    {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                                </Select>
                                            </div>
                                            <div className="w-64">
                                                <Select
                                                    label="Colaborador"
                                                    size="sm"
                                                    selectedKey={collaborator}
                                                    isDisabled={loading}
                                                    items={[
                                                        { id: 0, label: "Todos los colaboradores" },
                                                        ...collaborators.map((row) => ({ id: row.id_colaborador, label: `${row.nombre} · ${row.documento}` })),
                                                    ]}
                                                    onSelectionChange={(key) => {
                                                        setCollaborator(Number(key) || 0);
                                                        setPage(1);
                                                    }}
                                                >
                                                    {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                                </Select>
                                            </div>
                                        </>
                                    )}
                                    <div className="w-48">
                                        <Select
                                            label="Estado"
                                            size="sm"
                                            selectedKey={status}
                                            items={[{ id: "", label: "Todos los estados" }, ...opcionesEstado("elegibilidad", Object.keys(labels))]}
                                            onSelectionChange={(key) => {
                                                setStatus(String(key ?? ""));
                                                setPage(1);
                                            }}
                                        >
                                            {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                        </Select>
                                    </div>
                                    <Button
                                        size="sm"
                                        color="primary"
                                        iconLeading={XClose}
                                        isDisabled={loading}
                                        onClick={() => {
                                            setMonth(currentMonth());
                                            setBranch("");
                                            setCollaborator(0);
                                            setStatus("");
                                            setPage(1);
                                        }}
                                    >
                                        Limpiar
                                    </Button>
                                    <Button size="sm" color="primary" iconLeading={RefreshCw01} isDisabled={loading} onClick={() => setRefresh((v) => v + 1)}>
                                        Actualizar
                                    </Button>
                                    <Link className="ml-auto pb-2 text-sm font-semibold text-brand-secondary hover:underline" to="/compensaciones/asistencia">
                                        {isAdvisor ? "Ver mi asistencia" : "Ver o importar asistencia"}
                                    </Link>
                                </div>
                            </CompensacionFiltros>
                        }
                        columns={puntualidadColumnas(isMarketing)}
                        data={filtered.slice((visiblePage - 1) * pageSize, visiblePage * pageSize).map((row) => ({
                            ...row,
                            id: row.id_colaborador,
                            motivo: isAdvisor && row.estado === "SIN_DATOS" ? "Pendiente de que administración confirme la asistencia del mes." : row.motivo,
                        }))}
                        isLoading={loading}
                        page={visiblePage}
                        totalPages={totalPages}
                        pageSize={pageSize}
                        onPageChange={setPage}
                        onPageSizeChange={(size) => {
                            setPageSize(size);
                            setPage(1);
                        }}
                        wrapText
                        emptyMessage={error ? "No fue posible cargar los resultados" : "No hay colaboradores para este mes"}
                        emptyDescription={
                            isAdvisor
                                ? "La administración debe confirmar tu asistencia para obtener el cálculo automático."
                                : "Confirma la asistencia del mes para obtener el cálculo automático."
                        }
                    />
                </section>
                {isAdvisor && (
                    <div className="grid min-w-0 items-start gap-4 lg:grid-cols-2">
                        <section aria-labelledby="atc-indisciplina-title" className="min-w-0 space-y-3">
                            <h2 id="atc-indisciplina-title" className="text-sm font-semibold text-primary">
                                Indisciplina Recurrente Activa
                            </h2>
                            <DescuentoPersonalTable
                                key={`indisciplina-${month}`}
                                codigo={`${prefijo}_INDISCIPLINA`}
                                perfil={perfilDescuento}
                                month={month}
                                refresh={refresh}
                            />
                        </section>
                        <section aria-labelledby="atc-uniforme-title" className="min-w-0 space-y-3">
                            <h2 id="atc-uniforme-title" className="text-sm font-semibold text-primary">
                                Falta de Uniforme Completo
                            </h2>
                            <DescuentoPersonalTable
                                key={`uniforme-${month}`}
                                codigo={`${prefijo}_UNIFORME`}
                                perfil={perfilDescuento}
                                month={month}
                                refresh={refresh}
                            />
                        </section>
                    </div>
                )}
            </div>
        </AppLayout>
    );
});
