// Arnés aislado: columnas y acciones reales; tabla simplificada, sin RPC ni escrituras.
import { useState } from "react";
import { createRoot } from "react-dom/client";
import { Button } from "../../src/components/base/buttons/button";
import { ReferidoEfectivizacionActions, referidoHistorialColumns } from "../../src/features/compensaciones/evidencias/referido-historial";
import type { ReferidoEfectivizacion } from "../../src/features/compensaciones/evidencias/referidos.service";
import { ToastProvider, useToast } from "../../src/providers/toast-provider";
import "../../src/styles/globals.css";

const fixtures: ReferidoEfectivizacion[] = Array.from({ length: 23 }, (_, i) => ({
    id: i + 1,
    estado_evento: i === 0 ? "LIQUIDADO" : i === 2 ? "RECHAZADO" : i < 5 ? "APROBADO" : "PENDIENTE",
    id_usuario_registra: 8,
    periodo_imputacion: "2027-02-01",
    fecha_evento: `2027-02-${String(i + 1).padStart(2, "0")}T15:00:00Z`,
    banco: ["BCP", "BBVA", "Interbank", "Banco ficticio con nombre extenso"][i % 4],
    monto: (i + 1) * 1000,
    importe_aprobado: i < 5 && i !== 2 ? (i + 1) * 4 : null,
}));
function Preview() {
    const [rows, setRows] = useState(fixtures);
    const [page, setPage] = useState(1);
    const [dark, setDark] = useState(true);
    const [reviewer, setReviewer] = useState(true);
    const { toasts } = useToast();
    const resolve = async (id: number, decision: "APROBADO" | "RECHAZADO") => {
        setRows((previous) =>
            previous.map((row) =>
                row.id === id
                    ? {
                          ...row,
                          estado_evento: decision,
                          importe_aprobado: decision === "APROBADO" ? Number(row.monto) * 0.004 : null,
                      }
                    : row,
            ),
        );
    };
    return (
        <div className={dark ? "dark-mode" : ""}>
            <main className="min-h-screen min-w-0 space-y-4 bg-primary p-4 text-primary">
                <h1 className="text-xl font-semibold">Referidos · Prueba visual</h1>
                <p className="text-sm text-warning-primary">Datos ficticios. Sin conexión a registros. Tabla simplificada; columnas y acciones reales.</p>
                <div className="flex flex-wrap gap-2">
                    <Button color="secondary" onClick={() => setDark(!dark)}>
                        {dark ? "Modo claro" : "Modo oscuro"}
                    </Button>
                    <Button color="secondary" onClick={() => setReviewer(!reviewer)}>
                        {reviewer ? "Ver como registrador" : "Ver como revisor"}
                    </Button>
                </div>
                {toasts.map((toast) => (
                    <p key={toast.id} role="status" className="text-sm text-success-primary">
                        {toast.message}
                    </p>
                ))}
                <section className="min-w-0 rounded-xl border border-secondary p-4">
                    <h2 className="font-semibold">Efectivizaciones ({rows.length})</h2>
                    <div role="region" aria-label="Historial: scroll horizontal" tabIndex={0} className="mt-3 max-w-full overflow-x-auto">
                        <table className="w-full text-left text-sm">
                            <thead>
                                <tr>
                                    {referidoHistorialColumns.map((column) => (
                                        <th key={column.key} className="border-b border-secondary p-3 whitespace-nowrap">
                                            {column.header}
                                        </th>
                                    ))}
                                    <th className="p-3">Acciones</th>
                                </tr>
                            </thead>
                            <tbody>
                                {rows.slice((page - 1) * 20, page * 20).map((row) => (
                                    <tr key={row.id}>
                                        {referidoHistorialColumns.map((column) => (
                                            <td key={column.key} className="border-b border-secondary p-3 whitespace-nowrap">
                                                {column.render?.((row as unknown as Record<string, unknown>)[column.key], { ...row })}
                                            </td>
                                        ))}
                                        <td className="border-b border-secondary p-3">
                                            <ReferidoEfectivizacionActions
                                                key={`${row.id}-${reviewer}`}
                                                item={row}
                                                context={{
                                                    idUsuario: reviewer ? 7 : 8,
                                                    idColaborador: 12,
                                                    puedeRegistrar: true,
                                                    puedeAprobar: true,
                                                    puedeRevisar: true,
                                                }}
                                                resolveOperation={resolve}
                                                onChanged={() => {}}
                                            />
                                        </td>
                                    </tr>
                                ))}
                            </tbody>
                        </table>
                    </div>
                    <div className="mt-4 flex flex-wrap items-center justify-center gap-3">
                        <Button color="secondary" isDisabled={page === 1} onClick={() => setPage(page - 1)}>
                            Anterior
                        </Button>
                        <span className="text-sm">Página {page} de 2</span>
                        <Button color="secondary" isDisabled={page === 2} onClick={() => setPage(page + 1)}>
                            Siguiente
                        </Button>
                    </div>
                </section>
            </main>
        </div>
    );
}
if (import.meta.env.DEV)
    createRoot(document.getElementById("root")!).render(
        <ToastProvider>
            <Preview />
        </ToastProvider>,
    );
