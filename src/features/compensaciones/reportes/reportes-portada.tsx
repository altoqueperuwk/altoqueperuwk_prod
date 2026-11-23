import { useEffect, useState } from "react";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { NotasCell, PersonaCell } from "../shared/compensacion-cells";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { reportesService } from "./reportes.service";
import type { ReportePayload } from "./reportes.types";

const numeric = (data: ReportePayload | null, key: string) => {
    const value = data?.resumen[key];
    return value == null || !Number.isFinite(Number(value)) ? null : Number(value);
};
const display = (value: number | null) => (value === null ? "—" : new Intl.NumberFormat("es-PE", { maximumFractionDigits: 2 }).format(value));
const columns: ColumnDef[] = [
    {
        key: "colaborador_nombre",
        header: "Colaborador",
        render: (value, row) => (
            <PersonaCell name={String(value ?? "—")} detail={typeof row.colaborador_documento === "string" ? row.colaborador_documento : undefined} />
        ),
    },
    { key: "sucursal_nombre", header: "Sede", render: (value) => <NotasCell value={value} /> },
    { key: "clientes_registrados", header: "Registrados", align: "right" },
    { key: "clientes_convertidos_7_dias", header: "Efectivizados", align: "right" },
    {
        key: "porcentaje_conversion_7_dias",
        header: "Efectivización",
        align: "right",
        render: (value) => (value == null ? "—" : `${display(Number(value))}%`),
    },
    { key: "operaciones_pagadas_atribuidas", header: "Operaciones pagadas", align: "right" },
    { key: "calificaciones_aprobadas", header: "Calificaciones", align: "right" },
];
const money = new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" });
const branchColumns: ColumnDef[] = [
    { key: "sucursal_nombre", header: "Sede", render: (value) => <NotasCell value={value} /> },
    { key: "total_colaboradores", header: "Colaboradores", align: "right" },
    ...[
        { key: "total_sueldo", label: "Sueldo bruto" },
        { key: "total_bonos", label: "Bonos" },
        { key: "total_comisiones", label: "Bonos por Comisión" },
        { key: "total_descuentos", label: "Penalidades" },
        { key: "total_pagar", label: "Total a pagar" },
    ].map((item) => ({
        key: item.key,
        header: item.label,
        align: "right" as const,
        render: (value: unknown) => (
            <span
                className={`whitespace-nowrap tabular-nums ${item.key === "total_descuentos" ? "text-error-primary" : item.key === "total_sueldo" ? "text-secondary" : "text-success-primary"}`}
            >
                {value == null ? "—" : money.format(Number(value))}
            </span>
        ),
    })),
];

export const ReportesPortada = ({ periodId, branchId, refreshKey }: { periodId: number; branchId: number; refreshKey: number }) => {
    const notify = useAlert();

    const [productivity, setProductivity] = useState<ReportePayload | null>(null);
    const [attendance, setAttendance] = useState<ReportePayload | null>(null);
    const [financialBranches, setFinancialBranches] = useState<ReportePayload | null>(null);
    const [branchPage, setBranchPage] = useState(1),
        [branchPageSize, setBranchPageSize] = useState(20);

    const [loading, setLoading] = useState(false);
    const [page, setPage] = useState(1),
        [pageSize, setPageSize] = useState(20);
    useEffect(() => {
        let active = true;
        setProductivity(null);
        setAttendance(null);
        setFinancialBranches(null);
        setBranchPage(1);

        setPage(1);
        if (!periodId) {
            setLoading(false);
            return;
        }
        setLoading(true);
        void Promise.allSettled([
            reportesService.getReport("PRODUCTIVIDAD", periodId, branchId),
            reportesService.getReport("ASISTENCIA", periodId, branchId),
            reportesService.getReport("SEDES", periodId, branchId),
        ]).then(([prod, assist, financial]) => {
            if (!active) return;
            setLoading(false);
            if (prod.status === "fulfilled") setProductivity(prod.value);
            if (assist.status === "fulfilled") setAttendance(assist.value);
            if (financial.status === "fulfilled") setFinancialBranches(financial.value);
            if (prod.status === "rejected" || assist.status === "rejected" || financial.status === "rejected")
                notify("notice", "Faltan indicadores; consulta el reporte específico para revisar el acceso o el error.");
        });
        return () => {
            active = false;
        };
    }, [periodId, branchId, refreshKey]);
    const conversion = numeric(productivity, "porcentaje_conversion_7_dias");
    const metrics = [
        { label: "Clientes nuevos", value: display(numeric(productivity, "clientes_registrados")), hint: "Registrados durante el mes" },
        { label: "Efectivización", value: conversion === null ? "—" : `${display(conversion)}%`, hint: "Conversión dentro de 7 días" },
        {
            label: "Productividad",
            value: display(numeric(productivity, "operaciones_pagadas_atribuidas")),
            hint: `${display(numeric(productivity, "calificaciones_aprobadas"))} calificaciones aprobadas`,
        },
        { label: "Tardanzas", value: display(numeric(attendance, "dias_con_tardanza")), hint: "Días con ingreso tardío" },
        { label: "Asistencia", value: display(numeric(attendance, "dias_pagables")), hint: "Días pagables acumulados" },
    ];
    const branches = productivity?.resumenSedes ?? [];
    const maximum = Math.max(1, ...branches.map((item) => Number(item.operaciones_pagadas_atribuidas) || 0));
    const totalPages = Math.max(1, Math.ceil((productivity?.items.length ?? 0) / pageSize));
    return (
        <>
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
                {metrics.map((metric) => (
                    <CompensacionPanel key={metric.label} title={metric.label}>
                        <p className="text-display-xs font-semibold text-primary tabular-nums">{metric.value}</p>
                        <p className="mt-1 text-xs text-tertiary">{metric.hint}</p>
                    </CompensacionPanel>
                ))}
            </div>
            <div className="grid gap-4 lg:grid-cols-2">
                <CompensacionPanel title="Registro y Efectivización">
                    <p className="text-sm text-tertiary">Clientes efectivizados dentro de 7 días.</p>
                    <dl className="mt-4 space-y-3">
                        {[
                            ["Solo registro", "clientes_solo_registro"],
                            ["Efectivizados", "clientes_convertidos_7_dias"],
                        ].map(([label, key]) => (
                            <div key={key} className="flex justify-between text-sm">
                                <dt className="text-secondary">{label}</dt>
                                <dd className="font-semibold text-primary">{display(numeric(productivity, key))}</dd>
                            </div>
                        ))}
                    </dl>
                    <div
                        role="progressbar"
                        aria-label="Porcentaje de efectivización"
                        aria-valuemin={0}
                        aria-valuemax={100}
                        aria-valuenow={conversion ?? undefined}
                        className="mt-4 h-3 overflow-hidden rounded-full bg-secondary"
                    >
                        <div className="h-full bg-brand-solid" style={{ width: `${Math.max(0, Math.min(100, conversion ?? 0))}%` }} />
                    </div>
                </CompensacionPanel>
                <CompensacionPanel title="Productividad por Sede">
                    <p className="text-sm text-tertiary">Operaciones pagadas atribuidas al gestor.</p>
                    {branches.length ? (
                        branches.map((item, index) => (
                            <div key={String(item.id_sucursal ?? index)} className="mt-4">
                                <div className="flex justify-between text-sm text-secondary">
                                    <span>{String(item.sucursal_nombre ?? "Sin sede")}</span>
                                    <span>{display(item.operaciones_pagadas_atribuidas == null ? null : Number(item.operaciones_pagadas_atribuidas))}</span>
                                </div>
                                <div className="mt-2 h-2 rounded-full bg-secondary">
                                    <div
                                        className="h-full rounded-full bg-brand-solid"
                                        style={{
                                            width: `${Math.max(0, Math.min(100, ((Number(item.operaciones_pagadas_atribuidas) || 0) / maximum) * 100))}%`,
                                        }}
                                    />
                                </div>
                            </div>
                        ))
                    ) : (
                        <p className="mt-4 text-sm text-tertiary">Sin datos por sede disponibles.</p>
                    )}
                </CompensacionPanel>
            </div>
            <CompensacionPanel title="Resumen Financiero por Sede">
                <DataTable
                    density="compact"
                    columns={branchColumns}
                    isLoading={loading}
                    data={(financialBranches?.items ?? [])
                        .slice((branchPage - 1) * branchPageSize, branchPage * branchPageSize)
                        .map((item, index) => ({ ...item, id: Number(item.id_sucursal ?? index + (branchPage - 1) * branchPageSize) }))}
                    page={branchPage}
                    totalPages={Math.max(1, Math.ceil((financialBranches?.items.length ?? 0) / branchPageSize))}
                    pageSize={branchPageSize}
                    onPageChange={setBranchPage}
                    onPageSizeChange={(size) => {
                        setBranchPageSize(size);
                        setBranchPage(1);
                    }}
                    emptyMessage="Sin resumen financiero por sede disponible"
                />
            </CompensacionPanel>
            <CompensacionPanel title="Productividad por Colaborador">
                <p className="mb-3 text-sm text-tertiary">Actividad del mes. Estos indicadores no son el importe del bono.</p>
                <DataTable
                    density="compact"
                    isLoading={loading}
                    columns={columns}
                    data={(productivity?.items ?? [])
                        .slice((page - 1) * pageSize, page * pageSize)
                        .map((item, index) => ({ ...item, id: Number(item.id_colaborador ?? index + (page - 1) * pageSize) }))}
                    page={page}
                    totalPages={totalPages}
                    pageSize={pageSize}
                    onPageChange={setPage}
                    onPageSizeChange={(size) => {
                        setPageSize(size);
                        setPage(1);
                    }}
                    emptyMessage="Sin productividad disponible para el mes y sede"
                />
            </CompensacionPanel>
        </>
    );
};
