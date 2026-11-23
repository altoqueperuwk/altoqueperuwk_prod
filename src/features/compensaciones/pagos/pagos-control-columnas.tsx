import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionEstado } from "../shared/compensacion-estado";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { money } from "./pagos-control-formato";

export const columnasOperaciones: ColumnDef[] = [
    { key: "dni", header: "DNI", render: (v) => <span className="whitespace-nowrap tabular-nums">{String(v)}</span> },
    { key: "cliente", header: "Cliente" },
    { key: "codigo", header: "Operación" },
    {
        key: "monto",
        header: "Monto efectivizado",
        align: "right",
        render: (v) => <span className="whitespace-nowrap text-primary tabular-nums">{money(v)}</span>,
    },
    { key: "fecha", header: "Fecha de pago", render: (v) => <CompensacionFechaCell value={String(v)} /> },
    { key: "limite", header: "Vence", render: (v) => (v ? <CompensacionFechaCell value={String(v)} /> : "Al pagar") },
    { key: "cierre_estado", header: "Fecha de cierre", render: (v) => <CompensacionEstado dominio="cierre" valor={v} /> },
    {
        key: "voucher_estado",
        header: "Voucher",
        render: (v, row) => (
            <div className="space-y-1">
                <CompensacionEstado dominio="comprobante" valor={v} />
                {row.entrega_tardia === true && <p className="text-xs text-warning-primary">Fuera de plazo · por revisar</p>}
            </div>
        ),
    },
];

export const columnasIncidencias: ColumnDef[] = [
    { key: "concepto", header: "Concepto" },
    { key: "fecha", header: "Fecha", render: (v) => <CompensacionFechaCell value={String(v)} /> },
    { key: "motivo", header: "Detalle" },
    { key: "estado", header: "Estado", render: (v) => <CompensacionEstado dominio="registro" valor={v} /> },
    { key: "importe", header: "Monto", align: "right", render: (v) => (v == null ? "Pendiente" : money(v)) },
];
