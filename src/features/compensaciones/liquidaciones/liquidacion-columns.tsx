import type { ColumnDef } from "@/components/shared/data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { PersonaCell, compensationMoney } from "../shared/compensacion-cells";
import { estadoVisual } from "../shared/compensacion-estados";
import type { Liquidacion } from "./liquidaciones.types";

export const liquidationStatus = (state: string) => estadoVisual("liquidacion", state).label;

export const LiquidacionEstado = ({ state, paid }: { state: string; paid: number }) => {
    const excluded = ["ANULADA", "REEMPLAZADA"].includes(state);
    return (
        <div className="flex flex-col items-start gap-1">
            <CompensacionEstado dominio="pago" valor={excluded ? "NO_PAGABLE" : state === "PAGADA" ? "PAGADA" : paid > 0 ? "PAGO_PARCIAL" : "PENDIENTE"} />
            {!["PAGADA", "PAGO_PARCIAL"].includes(state) && <CompensacionEstado dominio="liquidacion" valor={state} />}
        </div>
    );
};

export const liquidationRows = (items: Liquidacion[]): Record<string, unknown>[] =>
    items.map((item) => ({
        id: item.id,
        persona: item.colaboradorNombre,
        documento: item.colaboradorDocumento,
        sueldo: item.totalSueldo,
        bonos: item.totalBonos,
        comisiones: item.totalComisiones,
        descuentos: item.totalDescuentos,
        total: item.totalPagar,
        pagado: item.totalPagado,
        saldo: ["ANULADA", "REEMPLAZADA"].includes(item.estado) ? null : Math.max(0, item.totalPagar - item.totalPagado),
        estado: item.estado,
    }));
const amount = (key: string, header: string, tone = "text-secondary"): ColumnDef => ({
    key,
    header,
    align: "right",
    render: (value) => <span className={`whitespace-nowrap tabular-nums ${tone}`}>{value == null ? "—" : compensationMoney.format(Number(value))}</span>,
});
export const liquidationColumns: ColumnDef[] = [
    { key: "persona", header: "Colaborador", render: (value, row) => <PersonaCell name={String(value)} detail={String(row.documento ?? "")} /> },
    amount("sueldo", "Sueldo"),
    amount("bonos", "Bonos", "text-success-primary"),
    amount("comisiones", "Bonos por Comisión", "text-success-primary"),
    amount("descuentos", "Penalidades", "text-error-primary"),
    amount("total", "Total a pagar", "font-semibold text-success-primary"),
    amount("pagado", "Pagado"),
    amount("saldo", "Saldo pendiente", "text-warning-primary"),
    { key: "estado", header: "Estado de pago", render: (value, row) => <LiquidacionEstado state={String(value)} paid={Number(row.pagado)} /> },
];
