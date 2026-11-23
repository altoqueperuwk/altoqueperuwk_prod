// Vista aislada para QA: sin servicios, autenticación, RPC ni acciones de pago.
import { useState } from "react";
import { createRoot } from "react-dom/client";
import { Button } from "../../src/components/base/buttons/button";
import type { ColumnDef } from "../../src/components/shared/data-table";
import { liquidationColumns, liquidationRows } from "../../src/features/compensaciones/liquidaciones/liquidacion-columns";
import type { Liquidacion } from "../../src/features/compensaciones/liquidaciones/liquidaciones.types";
import { reporteColumns } from "../../src/features/compensaciones/reportes/reporte-columns";
import "../../src/styles/globals.css";

const fixtures: Liquidacion[] = ["CALCULADA", "PAGO_PARCIAL", "PAGADA", "ANULADA"].map((estado, i) => ({
    id: i + 1,
    idPeriodo: 1,
    idColaborador: i + 1,
    periodoNombre: "Septiembre de 2026",
    colaboradorNombre: i === 0 ? "[FICTICIO] Colaborador con nombre extenso para comprobar el ancho de la tabla" : `[FICTICIO] Colaborador ${i + 1}`,
    colaboradorDocumento: `9998000${i + 1}`,
    numeroCalculo: 1,
    estado,
    totalSueldo: 1000,
    totalBonos: 50,
    totalComisiones: 20,
    totalDescuentos: 10,
    totalPagar: 1060,
    totalPagado: i === 2 ? 1060 : i === 1 ? 300 : 0,
    observacion: null,
    fechaCalculo: "2026-09-30",
    detalles: [],
}));
const reportData = fixtures.map((item) => ({
    id: item.id,
    colaborador_nombre: item.colaboradorNombre,
    colaborador_documento: item.colaboradorDocumento,
    sucursal_nombre: "Sede ficticia",
    total_pagar: item.totalPagar,
    total_pagado: item.totalPagado,
    total_pendiente: Math.max(0, item.totalPagar - item.totalPagado),
}));
const reportColumns = reporteColumns([
    { key: "colaborador_nombre", label: "Colaborador" },
    { key: "colaborador_documento", label: "Documento" },
    { key: "sucursal_nombre", label: "Sede" },
    { key: "total_pagar", label: "Total a pagar", kind: "money" },
    { key: "total_pagado", label: "Pagado", kind: "money" },
    { key: "total_pendiente", label: "Saldo pendiente", kind: "money" },
]);
function PreviewTable({ title, columns, rows }: { title: string; columns: ColumnDef[]; rows: Record<string, unknown>[] }) {
    return (
        <section className="overflow-hidden rounded-xl border border-secondary bg-primary shadow-xs">
            <h2 className="border-b border-secondary p-4 text-lg font-semibold text-primary">{title}</h2>
            <div role="region" aria-label={`Tabla de ${title}: scroll horizontal`} tabIndex={0} className="overflow-x-auto">
                <table className="w-full text-left text-sm">
                    <thead className="bg-secondary">
                        <tr>
                            {columns.map((c) => (
                                <th key={c.key} className="px-4 py-3 text-xs font-medium whitespace-nowrap text-tertiary">
                                    {c.header}
                                </th>
                            ))}
                        </tr>
                    </thead>
                    <tbody className="divide-y divide-secondary">
                        {rows.map((row) => (
                            <tr key={Number(row.id)}>
                                {columns.map((c) => (
                                    <td key={c.key} className="px-4 py-3 text-secondary">
                                        {c.render ? c.render(row[c.key], row) : String(row[c.key] ?? "—")}
                                    </td>
                                ))}
                            </tr>
                        ))}
                    </tbody>
                </table>
            </div>
            <p className="border-t border-secondary p-3 text-center text-sm text-tertiary">Página 1 de 1 · Datos ficticios</p>
        </section>
    );
}
function Preview() {
    const [dark, setDark] = useState(false);
    return (
        <div className={dark ? "dark-mode" : ""}>
            <main className="min-h-screen space-y-6 bg-secondary p-4 sm:p-6">
                <div className="flex flex-wrap items-center justify-between gap-3">
                    <div>
                        <h1 className="text-display-xs font-semibold text-primary">Compensaciones · Prueba visual</h1>
                        <p className="mt-2 text-sm text-warning-primary">Solo datos ficticios. No consulta ni modifica la base de datos.</p>
                    </div>
                    <Button color="secondary" onClick={() => setDark(!dark)}>
                        {dark ? "Modo claro" : "Modo oscuro"}
                    </Button>
                </div>
                <PreviewTable title="Sueldos" columns={liquidationColumns} rows={liquidationRows(fixtures)} />
                <PreviewTable title="Detalle del mes · Cierres" columns={liquidationColumns} rows={liquidationRows(fixtures)} />
                <PreviewTable title="Reporte financiero" columns={reportColumns} rows={reportData} />
            </main>
        </div>
    );
}
createRoot(document.getElementById("root")!).render(<Preview />);
