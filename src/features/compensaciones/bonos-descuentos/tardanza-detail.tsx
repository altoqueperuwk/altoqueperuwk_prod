import { useState } from "react";
import { RefreshCw01 } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { AlertMessage } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { compensationMoney } from "@/features/compensaciones/shared/compensacion-cells";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { bonosDescuentosService } from "./bonos-descuentos.service";
import type { BonoDescuentoConcepto, BonosDescuentosFiltros } from "./bonos-descuentos.types";
import { useDashboardConsulta } from "./use-dashboard-consulta";

const currency = (value: unknown) => (value == null ? "—" : compensationMoney.format(Number(value)));
const time = (value: unknown) => {
    if (typeof value !== "string" || !value) return "—";
    const date = new Date(value);
    return Number.isNaN(date.getTime())
        ? "—"
        : new Intl.DateTimeFormat("es-PE", {
              timeZone: "America/Lima",
              hour: "2-digit",
              minute: "2-digit",
              hourCycle: "h23",
          }).format(date);
};
const columns: ColumnDef[] = [
    { key: "fecha", header: "Fecha", render: (value) => <CompensacionFechaCell value={value} /> },
    { key: "entrada_programada", header: "Entrada programada", render: (value) => <span className="whitespace-nowrap tabular-nums">{time(value)}</span> },
    { key: "entrada_real", header: "Entrada", render: (value) => <span className="whitespace-nowrap tabular-nums">{time(value)}</span> },
    {
        key: "minutos_tardanza",
        header: "Min. tarde",
        align: "right",
        render: (value) => <span className="whitespace-nowrap tabular-nums">{value == null ? "—" : `${Number(value)} min`}</span>,
    },
    {
        key: "tarifa",
        header: "Penalidad por minuto",
        align: "right",
        render: (value) => <span className="whitespace-nowrap tabular-nums">{currency(value)}</span>,
    },
    {
        key: "importe",
        header: "Monto",
        align: "right",
        render: (value) => <span className="whitespace-nowrap text-secondary tabular-nums">{currency(value)}</span>,
    },
];

/** Desglose del mismo motor/snapshot y filtros del resumen; no consulta personas por ID. */
export const TardanzaDetail = ({ concept, filters, onClose }: { concept: BonoDescuentoConcepto; filters: BonosDescuentosFiltros; onClose: () => void }) => {
    const [page, setPage] = useState(1),
        [size, setSize] = useState(20),
        [refresh, setRefresh] = useState(0);
    const { data, busy, error } = useDashboardConsulta(
        () => bonosDescuentosService.detail({ ...filters, concepto: concept.codigo, pagina: page, tamano: size }),
        [concept.codigo, filters.mes, filters.vista, filters.estado, filters.desde, filters.hasta, filters.criterio, page, size],
        refresh,
    );
    return (
        <CompensacionSurface title="Detalle: Tardanza" onClose={onClose} maxWidth="4xl">
            <div className="mx-auto flex w-full max-w-4xl flex-col overflow-hidden! rounded-xl border border-secondary bg-primary shadow-xl">
                <CompensacionDialogHeader title="Detalle de Tardanzas" onClose={onClose} />
                <div className="min-h-0 flex-1 shrink! space-y-3 overflow-y-auto p-4">
                    <div className="flex flex-wrap items-center justify-between gap-3">
                        <p className="text-sm text-secondary">
                            {filters.mes} · {filters.vista === "LIQUIDADO" ? "Liquidado" : "Seguimiento"} · {concept.cantidad} min · {currency(concept.importe)}
                        </p>
                        <Button size="sm" color="primary" iconLeading={RefreshCw01} isDisabled={busy} onClick={() => setRefresh((value) => value + 1)}>
                            Actualizar Detalle
                        </Button>
                    </div>
                    {error && <AlertMessage tone="error">{error}</AlertMessage>}
                    {busy && data && (
                        <p role="status" className="text-xs text-tertiary">
                            Actualizando asistencia…
                        </p>
                    )}
                    <div className="min-w-0 [&_table]:min-w-[640px] [&_td]:text-xs">
                        <DataTable
                            density="compact"
                            columns={columns}
                            data={data?.items ?? []}
                            isLoading={busy && !data}
                            page={page}
                            pageSize={size}
                            totalPages={Math.max(1, Math.ceil((data?.total ?? 0) / size))}
                            onPageChange={setPage}
                            onPageSizeChange={(value) => {
                                setSize(value);
                                setPage(1);
                            }}
                            emptyMessage={error ? "Asistencia no disponible" : "Sin tardanzas en este rango"}
                        />
                    </div>
                </div>
            </div>
        </CompensacionSurface>
    );
};
