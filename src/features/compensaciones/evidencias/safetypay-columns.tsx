import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { MontoCell, NombreCell } from "../shared/compensacion-cells";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";

export const safetypayColumns: ColumnDef[] = [
    { key: "documento", header: "DNI", render: (value) => <span className="whitespace-nowrap tabular-nums">{String(value || "—")}</span> },
    {
        key: "cliente",
        header: "Cliente",
        render: (value) => <NombreCell value={value || "Cliente sin nombre"} />,
    },
    {
        key: "codigo_cliente",
        header: "Código cliente",
        render: (value, row) => (
            <div className="space-y-1">
                <span className="whitespace-nowrap tabular-nums">{String(value || "—")}</span>
                {row.duplicado === true && <CompensacionEstado dominio="elegibilidad" valor="EN_REVISION" detalle="Duplicado de riesgo" />}
            </div>
        ),
    },
    { key: "tarjeta", header: "Tarjeta", render: (value) => <span className="whitespace-nowrap tabular-nums">{value ? `•••• ${value}` : "—"}</span> },
    { key: "banco", header: "Banco" },
    {
        key: "codigo",
        header: "Código",
        render: (value) => (value ? <span className="text-primary">{String(value)}</span> : "—"),
    },
    {
        key: "monto",
        header: "Monto efectivizado",
        align: "right",
        render: (value) => <MontoCell value={value} />,
    },
    { key: "operacion", header: "Operación", render: (value) => <span className="break-all tabular-nums">{String(value || "—")}</span> },
    { key: "colaborador", header: "Colaborador", render: (value) => <NombreCell value={value} /> },
    {
        key: "fecha",
        header: "Fecha",
        render: (value) => (
            <div className="whitespace-nowrap">
                <CompensacionFechaCell value={value} />
            </div>
        ),
    },
    {
        key: "estado",
        header: "Estado",
        render: (value) => (
            <CompensacionEstado
                dominio="operacion"
                valor={String(value ?? "")
                    .trim()
                    .toUpperCase()}
            />
        ),
    },
];
