import { useEffect, useRef, useState } from "react";
import { AlertMessage } from "@/components/shared/alert-center";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { liquidationColumns, liquidationRows } from "../liquidaciones/liquidacion-columns";
import { liquidacionesService } from "../liquidaciones/liquidaciones.service";
import type { Liquidacion } from "../liquidaciones/liquidaciones.types";

/** Consulta paginada de liquidaciones vigentes; no reemplaza los snapshots del historial. */
export const CierreMesDetalle = ({ periodId, refreshKey }: { periodId: number; refreshKey: number }) => {
    const [items, setItems] = useState<Liquidacion[]>([]);
    const [page, setPage] = useState(1),
        [pageSize, setPageSize] = useState(20),
        [totalPages, setTotalPages] = useState(1);
    const [loading, setLoading] = useState(false),
        [error, setError] = useState("");
    const currentPeriod = useRef(periodId);
    useEffect(() => {
        if (currentPeriod.current !== periodId) {
            currentPeriod.current = periodId;
            setPage(1);
        }
    }, [periodId]);
    useEffect(() => {
        let active = true;
        setItems([]);
        setError("");
        setTotalPages(1);
        if (!periodId) {
            setLoading(false);
            return;
        }
        setLoading(true);
        void liquidacionesService
            .getList({ periodId, search: "", status: "", page, pageSize })
            .then((result) => {
                if (!active) return;
                setItems(result.items);
                setTotalPages(Math.max(1, result.totalPages));
            })
            .catch((reason: unknown) => {
                if (active) setError(reason instanceof Error ? reason.message : "No fue posible consultar el detalle o no tienes acceso a liquidaciones.");
            })
            .finally(() => {
                if (active) setLoading(false);
            });
        return () => {
            active = false;
        };
    }, [periodId, page, pageSize, refreshKey]);
    return (
        <section className="overflow-hidden rounded-2xl border border-secondary bg-secondary [&_td]:text-xs">
            <div className="border-b border-secondary p-4">
                <h2 className="text-xs font-medium text-tertiary">Detalle del Mes</h2>
                <p className="mt-1 text-sm text-tertiary">Sueldos actuales. Consulta los meses cerrados en el historial.</p>
            </div>
            {error ? (
                <AlertMessage tone="error">{error}</AlertMessage>
            ) : (
                <DataTable
                    density="compact"
                    columns={liquidationColumns}
                    data={liquidationRows(items)}
                    isLoading={loading}
                    page={page}
                    totalPages={totalPages}
                    pageSize={pageSize}
                    onPageChange={setPage}
                    onPageSizeChange={(size) => {
                        setPageSize(size);
                        setPage(1);
                    }}
                    emptyMessage={periodId ? "No hay liquidaciones para este mes" : "Selecciona un mes para consultar el detalle"}
                />
            )}
        </section>
    );
};
