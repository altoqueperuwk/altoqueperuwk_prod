import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { BarChartSquare02, Download01, File05, RefreshCw01 } from "@untitledui/icons";
import { AppLayout } from "@/components/application/app-layout";
import { Button } from "@/components/base/buttons/button";
import { Select } from "@/components/base/select/select";
import { useAlert, withAlertProvider } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { StatusBadge } from "@/components/shared/status-badge";
import { liquidacionesService } from "@/features/compensaciones/liquidaciones/liquidaciones.service";
import type { PeriodoCompensacion } from "@/features/compensaciones/liquidaciones/liquidaciones.types";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionFiltros } from "@/features/compensaciones/shared/compensacion-filtros";
import { sucursalService } from "@/services/sucursal.service";
import { NotasCell, compensationDate } from "../shared/compensacion-cells";
import { CompensacionHeading } from "../shared/compensacion-heading";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { reporteColumns } from "./reporte-columns";
import { buildReporteFile, downloadBlob } from "./reportes-export";
import { ReportesPortada } from "./reportes-portada";
import { reportesService } from "./reportes.service";
import type { ExportacionHistorial, ReporteColumna, ReporteFormato, ReportePayload, ReporteTipo } from "./reportes.types";

interface ReportConfig {
    label: string;
    description: string;
    exportType: string;
    columns: ReporteColumna[];
}
const configs: Record<ReporteTipo, ReportConfig> = {
    FINANCIERO: {
        label: "General financiero",
        description: "Sueldos, variables, descuentos y saldos por colaborador.",
        exportType: "GENERAL_FINANCIERO",
        columns: [
            { key: "colaborador_nombre", label: "Colaborador" },
            { key: "colaborador_documento", label: "DNI" },
            { key: "sucursal_nombre", label: "Sede" },
            { key: "total_sueldo", label: "Sueldo", kind: "money" },
            { key: "total_bonos", label: "Bonos", kind: "money" },
            { key: "total_comisiones", label: "Bonos por Comisión", kind: "money" },
            { key: "total_descuentos", label: "Penalidades", kind: "money" },
            { key: "total_pagar", label: "Total a pagar", kind: "money" },
            { key: "total_pagado", label: "Pagado", kind: "money" },
            { key: "total_pendiente", label: "Saldo pendiente", kind: "money" },
        ],
    },
    SEDES: {
        label: "Resumen por sede",
        description: "Distribución financiera consolidada por sede.",
        exportType: "RESUMEN_SEDE",
        columns: [
            { key: "sucursal_nombre", label: "Sede" },
            { key: "total_colaboradores", label: "Colaboradores", kind: "number" },
            { key: "total_sueldo", label: "Sueldo", kind: "money" },
            { key: "total_bonos", label: "Bonos", kind: "money" },
            { key: "total_comisiones", label: "Bonos por Comisión", kind: "money" },
            { key: "total_descuentos", label: "Penalidades", kind: "money" },
            { key: "total_pagar", label: "Total a pagar", kind: "money" },
            { key: "total_pendiente", label: "Saldo pendiente", kind: "money" },
        ],
    },
    CONCEPTOS: {
        label: "Conceptos",
        description: "Desglose de importes por concepto y naturaleza.",
        exportType: "OTRO",
        columns: [
            { key: "concepto_codigo", label: "Código" },
            { key: "concepto_nombre", label: "Concepto" },
            { key: "categoria", label: "Categoría" },
            { key: "naturaleza", label: "Tipo" },
            { key: "total_colaboradores", label: "Colaboradores", kind: "number" },
            { key: "total_lineas", label: "Líneas", kind: "number" },
            { key: "importe_total", label: "Monto", kind: "money" },
        ],
    },
    ASISTENCIA: {
        label: "Asistencia",
        description: "Jornadas pagables, tardanzas, extras e incompletas.",
        exportType: "ASISTENCIA",
        columns: [
            { key: "colaborador_nombre", label: "Colaborador" },
            { key: "sucursal_nombre", label: "Sede" },
            { key: "dias_pagables", label: "Días pagables", kind: "number" },
            { key: "dias_completos", label: "Completos", kind: "number" },
            { key: "dias_con_tardanza", label: "Con tardanza", kind: "number" },
            { key: "minutos_tardanza", label: "Min. tarde", kind: "number" },
            { key: "minutos_extra", label: "Min. extra", kind: "number" },
            { key: "dias_incompletos", label: "Incompletos", kind: "number" },
        ],
    },
    PRODUCTIVIDAD: {
        label: "Productividad",
        description: "Registro, conversión, operaciones y calificaciones.",
        exportType: "PRODUCTIVIDAD",
        columns: [
            { key: "colaborador_nombre", label: "Colaborador" },
            { key: "sucursal_nombre", label: "Sede" },
            { key: "clientes_registrados", label: "Registrados", kind: "number" },
            { key: "clientes_convertidos_7_dias", label: "Convertidos", kind: "number" },
            { key: "porcentaje_conversion_7_dias", label: "Conversión", kind: "percent" },
            { key: "operaciones_pagadas_atribuidas", label: "Operaciones", kind: "number" },
            { key: "calificaciones_aprobadas", label: "Calificaciones", kind: "number" },
        ],
    },
    PAGOS: {
        label: "Pagos",
        description: "Movimientos, reversas y referencias de pago.",
        exportType: "PAGOS",
        columns: [
            { key: "colaborador_nombre", label: "Colaborador" },
            { key: "sucursal_nombre", label: "Sede" },
            { key: "tipo_movimiento", label: "Movimiento" },
            { key: "componente", label: "Componente" },
            { key: "monto_neto", label: "Monto neto", kind: "money" },
            { key: "fecha_pago", label: "Fecha", kind: "date" },
            { key: "medio_pago", label: "Medio" },
            { key: "referencia", label: "Referencia" },
        ],
    },
};
const money = new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" });
const number = new Intl.NumberFormat("es-PE", { maximumFractionDigits: 2 });
const humanize = (value: string) =>
    value
        .toLocaleLowerCase("es-PE")
        .replaceAll("_", " ")
        .replace(/^./, (letter) => letter.toLocaleUpperCase("es-PE"));
const isMoneyKey = (key: string) =>
    ["sueldo", "bono", "comision", "descuento", "pagar", "pagado", "pendiente", "neto", "importe", "monto", "ingresos", "reversas"].some((part) =>
        key.includes(part),
    );
const summaryValue = (key: string, value: unknown) =>
    value == null
        ? "—"
        : key.includes("porcentaje")
          ? `${number.format(Number(value ?? 0))}%`
          : isMoneyKey(key)
            ? money.format(Number(value ?? 0))
            : number.format(Number(value ?? 0));

export const ReportesPage = withAlertProvider(() => {
    const notify = useAlert();
    const [periods, setPeriods] = useState<PeriodoCompensacion[]>([]);
    const [periodId, setPeriodId] = useState(0);
    const [branches, setBranches] = useState<{ id: number; nombre: string }[]>([]);
    const [branchId, setBranchId] = useState(0);
    const [type, setType] = useState<ReporteTipo>("FINANCIERO");
    const [format, setFormat] = useState<ReporteFormato>("PDF");
    const [report, setReport] = useState<ReportePayload | null>(null);
    const [history, setHistory] = useState<ExportacionHistorial[]>([]);
    const [isLoading, setIsLoading] = useState(true);
    const [isExporting, setIsExporting] = useState(false);
    const [refreshKey, setRefreshKey] = useState(0);
    const requestId = useRef(0);

    const [page, setPage] = useState(1),
        [pageSize, setPageSize] = useState(20);
    const [historyPage, setHistoryPage] = useState(1),
        [historyPageSize, setHistoryPageSize] = useState(20);
    const invalidate = () => {
        ++requestId.current;
        setReport(null);
        setHistory([]);
        setPage(1);
        setHistoryPage(1);
    };
    const config = configs[type];
    const selectedPeriod = periods.find((item) => item.id === periodId);
    useEffect(() => {
        Promise.all([liquidacionesService.getPeriods(), sucursalService.getList()])
            .then(([periodRows, branchRows]) => {
                setPeriods(periodRows);
                setPeriodId((current) => current || periodRows[0]?.id || 0);
                setBranches(branchRows.map((item) => ({ id: Number(item.id), nombre: String(item.nombre ?? "") })));
            })
            .catch((error) => notify("error", error instanceof Error ? error.message : "No fue posible cargar los filtros"));
    }, [notify]);
    const load = useCallback(async () => {
        const request = ++requestId.current;
        setReport(null);
        setHistory([]);

        setPage(1);
        setHistoryPage(1);
        if (!periodId) {
            setIsLoading(false);
            return;
        }
        setIsLoading(true);
        const [reportResult, historyResult] = await Promise.allSettled([
            reportesService.getReport(type, periodId, branchId),
            reportesService.getExports(periodId),
        ]);
        if (request !== requestId.current) return;
        if (reportResult.status === "fulfilled") setReport(reportResult.value);
        else {
            setReport(null);
            notify("error", reportResult.reason instanceof Error ? reportResult.reason.message : "No fue posible generar el reporte");
        }
        if (historyResult.status === "fulfilled") setHistory(historyResult.value);
        else setHistory([]);
        setIsLoading(false);
    }, [notify, branchId, periodId, refreshKey, type]);
    useEffect(() => {
        void load();
    }, [load]);
    const tableColumns = useMemo(() => reporteColumns(config.columns), [config.columns]);
    const rows = useMemo(
        () =>
            (report?.items ?? []).map((item, index) => ({
                id: Number(item.id_pago ?? item.id_liquidacion ?? item.id_colaborador ?? item.id_concepto ?? item.id_sucursal ?? index + 1),
                ...item,
            })),
        [report?.items],
    );
    const summaryEntries = Object.entries(report?.resumen ?? {});
    const financialTotals = [
        { key: "total_sueldo_bruto", label: "Sueldo bruto" },
        { key: "total_bonos", label: "Bonos" },
        { key: "total_comisiones", label: "Bonos por Comisión" },
        { key: "total_descuentos", label: "Penalidades" },
        { key: "total_pagar", label: "Total a pagar" },
        { key: "total_pagado", label: "Total pagado" },
        { key: "total_pendiente", label: "Saldo pendiente" },
    ];
    const exportReport = async () => {
        if (!report || !selectedPeriod || isLoading || isExporting || !report.items.length) return;
        setIsExporting(true);
        try {
            const built = await buildReporteFile(
                format,
                `Compensaciones - ${config.label}`,
                report.periodo || selectedPeriod.periodo,
                config.columns,
                report.items,
                report.resumen,
            );
            await reportesService.registerExport({
                periodId,
                type: config.exportType,
                format,
                fileName: built.fileName,
                hash: built.hash,
                totalRows: report.items.length,
                totalReported: Math.max(0, Number(report.resumen.total_pagar ?? report.resumen.total_neto ?? 0)),
                branchId,
            });
            downloadBlob(built.blob, built.fileName);
            notify("success", "Reporte generado y registrado.");
            setRefreshKey((value) => value + 1);
        } catch (error) {
            notify("error", error instanceof Error ? error.message : "No fue posible exportar el reporte");
        } finally {
            setIsExporting(false);
        }
    };
    const historyColumns: ColumnDef[] = [
        { key: "type", header: "Reporte", render: (value) => humanize(String(value)) },
        { key: "format", header: "Formato" },
        { key: "file", header: "Archivo", render: (value) => <NotasCell value={value} /> },
        { key: "rows", header: "Registros", align: "right" },
        {
            key: "status",
            header: "Estado",
            render: (value) => <CompensacionEstado dominio="exportacion" valor={value} />,
        },
        { key: "date", header: "Fecha de generación", render: compensationDate },
    ];

    return (
        <AppLayout>
            <div className="flex min-w-0 flex-col gap-4 [&_td]:text-xs">
                <CompensacionHeading section="reportes" title="Reportes" />
                <CompensacionFiltros>
                    <div className="flex flex-wrap items-end gap-3">
                        <div className="w-56">
                            <Select
                                label="Tipo de reporte"
                                size="sm"
                                isDisabled={isExporting}
                                items={(Object.keys(configs) as ReporteTipo[]).map((key) => ({ id: key, label: configs[key].label }))}
                                selectedKey={type}
                                onSelectionChange={(key) => {
                                    if (key !== null && String(key) !== type) {
                                        invalidate();
                                        setType(String(key) as ReporteTipo);
                                    }
                                }}
                            >
                                {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                            </Select>
                        </div>
                        <div className="w-64">
                            <Select
                                label="Periodo"
                                placeholder="Seleccionar periodo"
                                isDisabled={isExporting}
                                size="sm"
                                items={periods.map((item) => ({ id: item.id, label: `${item.nombre} · ${humanize(item.estado)}` }))}
                                selectedKey={periodId || null}
                                onSelectionChange={(key) => {
                                    if (key !== null && Number(key) !== periodId) {
                                        invalidate();
                                        setPeriodId(Number(key));
                                    }
                                }}
                            >
                                {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                            </Select>
                        </div>
                        <div className="w-56">
                            <Select
                                label="Sede del reporte"
                                isDisabled={isExporting}
                                size="sm"
                                items={[{ id: 0, label: "Todas las sedes" }, ...branches.map((item) => ({ id: item.id, label: item.nombre }))]}
                                selectedKey={branchId}
                                onSelectionChange={(key) => {
                                    if (Number(key ?? 0) === branchId) return;
                                    invalidate();
                                    setBranchId(key ? Number(key) : 0);
                                }}
                            >
                                {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                            </Select>
                        </div>
                        <div className="w-36">
                            <Select
                                label="Formato"
                                size="sm"
                                isDisabled={isExporting}
                                items={["PDF", "XLSX", "CSV"].map((item) => ({ id: item, label: item }))}
                                selectedKey={format}
                                onSelectionChange={(key) => key && setFormat(String(key) as ReporteFormato)}
                            >
                                {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                            </Select>
                        </div>
                        <Button
                            size="sm"
                            color="primary"
                            iconLeading={RefreshCw01}
                            isDisabled={!periodId || isExporting}
                            isLoading={isLoading}
                            onClick={() => {
                                invalidate();
                                setRefreshKey((value) => value + 1);
                            }}
                        >
                            Actualizar
                        </Button>
                        <Button
                            size="sm"
                            color="primary"
                            iconLeading={Download01}
                            isDisabled={isLoading || !report?.items.length}
                            isLoading={isExporting}
                            onClick={() => void exportReport()}
                        >
                            Descargar reporte {format}
                        </Button>
                    </div>
                    <div className="mt-4 flex flex-wrap items-center gap-2 text-xs text-tertiary">
                        <span>Mes del reporte: {selectedPeriod?.nombre ?? "Sin mes disponible"}</span>
                        {selectedPeriod && <CompensacionEstado dominio="periodo" valor={selectedPeriod.estado} />}
                        {report?.fuente && <StatusBadge>{report.fuente === "CIERRE" ? "Mes cerrado" : "Datos actuales"}</StatusBadge>}
                    </div>
                </CompensacionFiltros>
                {type === "FINANCIERO" && (
                    <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
                        {financialTotals.map(({ key, label }) => (
                            <CompensacionPanel key={key} title={label}>
                                <p className="text-display-xs font-semibold text-primary tabular-nums">{summaryValue(key, report?.resumen[key])}</p>
                            </CompensacionPanel>
                        ))}
                    </div>
                )}
                {type === "FINANCIERO" && <ReportesPortada periodId={periodId} branchId={branchId} refreshKey={refreshKey} />}
                <CompensacionPanel title={config.label} trailing={<BarChartSquare02 aria-hidden="true" className="size-5 text-brand-secondary" />}>
                    <p className="text-sm text-tertiary">{config.description}</p>
                    {report?.nota && <div className="mt-3 rounded-lg border border-secondary bg-secondary p-3 text-sm text-tertiary">{report.nota}</div>}
                </CompensacionPanel>
                {type !== "FINANCIERO" && (
                    <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
                        {summaryEntries.map(([key, value]) => (
                            <CompensacionPanel key={key} title={humanize(key)}>
                                <p className="text-display-xs font-semibold text-primary tabular-nums">{summaryValue(key, value)}</p>
                            </CompensacionPanel>
                        ))}
                    </div>
                )}
                <DataTable
                    density="compact"
                    columns={tableColumns}
                    data={rows.slice((page - 1) * pageSize, page * pageSize)}
                    isLoading={isLoading}
                    page={page}
                    totalPages={Math.max(1, Math.ceil(rows.length / pageSize))}
                    pageSize={pageSize}
                    onPageChange={setPage}
                    onPageSizeChange={(size) => {
                        setPageSize(size);
                        setPage(1);
                    }}
                    emptyMessage="No hay datos para este reporte"
                    emptyDescription="Prueba con otro período o sede."
                />
                <CompensacionPanel title="Historial de Exportaciones" trailing={<File05 aria-hidden="true" className="size-5 text-brand-secondary" />}>
                    <p className="mb-3 text-sm text-tertiary">Archivos generados para este mes.</p>
                    <DataTable
                        density="compact"
                        columns={historyColumns}
                        data={history.slice((historyPage - 1) * historyPageSize, historyPage * historyPageSize).map((item) => ({
                            id: item.id,
                            type: item.tipoReporte,
                            format: item.formato,
                            file: item.nombreArchivo,
                            rows: item.totalRegistros,
                            status: item.estado,
                            date: item.fechaRegistro,
                        }))}
                        isLoading={isLoading}
                        page={historyPage}
                        totalPages={Math.max(1, Math.ceil(history.length / historyPageSize))}
                        pageSize={historyPageSize}
                        onPageChange={setHistoryPage}
                        onPageSizeChange={(size) => {
                            setHistoryPageSize(size);
                            setHistoryPage(1);
                        }}
                        emptyMessage="Aún no hay exportaciones registradas"
                    />
                </CompensacionPanel>
            </div>
        </AppLayout>
    );
});
