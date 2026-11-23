import { type ReactNode, useState } from "react";
import { AlertMessage } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { grupoDeEstado } from "@/features/compensaciones/shared/compensacion-estados";
import { supabase } from "@/lib/supabase";
import { atcDescuentos } from "../shared/atc-conceptos";
import { NotasCell } from "../shared/compensacion-cells";
import { CompensacionFechaCell } from "../shared/compensacion-fecha-cell";
import { CompensacionPanel } from "../shared/compensacion-panel";
import { usePersonalConsulta } from "../shared/use-personal-consulta";

export const DescuentoPersonalTable = ({
    codigo,
    month,
    refresh,
    toolbar,
    perfil,
}: {
    codigo: string;
    month: string;
    refresh: number;
    toolbar?: ReactNode;
    perfil?: "FACTURACION" | "PAGOS" | "MARKETING";
}) => {
    const [page, setPage] = useState(1);
    const [size, setSize] = useState(20);
    const { data, busy, error } = usePersonalConsulta(async () => {
        const permitidos =
            perfil === "FACTURACION"
                ? ["FAC_UNIFORME", "FAC_INDISCIPLINA"]
                : perfil === "PAGOS"
                  ? ["PAG_UNIFORME", "PAG_INDISCIPLINA"]
                  : perfil === "MARKETING"
                    ? ["MKT_UNIFORME", "MKT_INDISCIPLINA"]
                    : null;
        if (permitidos ? !permitidos.includes(codigo) : !atcDescuentos.some((item) => item.codigo === codigo))
            throw new Error("Concepto de descuento no disponible");
        if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) throw new Error("Selecciona un mes válido");
        if (perfil) {
            const result = await supabase.rpc("f_get_compensacion_mis_bonos_descuentos_detalle", {
                p_mes: `${month}-01`,
                p_vista: "SEGUIMIENTO",
                p_concepto: codigo,
                p_pagina: page,
                p_tamano: size,
            });
            if (result.error) throw result.error;
            if (!result.data || !Array.isArray(result.data.items)) throw new Error("No se recibió el detalle del concepto");
            const detail = result.data as {
                items: { id: string; fecha: string; descripcion: string; estado: string; importe: number | null; pendiente?: boolean | null }[];
                total: number;
            };
            // El detalle trae estados de seguimiento (p. ej. PROVISIONAL con monto calculado): se agrupan igual que en el Dashboard.
            return {
                ...detail,
                items: detail.items.map((item) => ({ ...item, motivo: item.descripcion, estado: grupoDeEstado(item.estado, item.pendiente) })),
            };
        }
        const result = await supabase.rpc("f_get_compensacion_atc_descuentos", {
            p_codigo: codigo,
            p_mes: `${month}-01`,
            p_pagina: page,
            p_tamano: size,
        });
        if (result.error) throw result.error;
        return result.data as { items: { id: number; fecha: string; motivo: string; estado: string; importe: number | null }[]; total: number };
    }, [codigo, month, page, size, refresh, perfil]);
    const columns: ColumnDef[] = [
        {
            key: "fecha",
            header: "Fecha",
            render: (value) => (
                <CompensacionFechaCell
                    value={typeof value === "string" && /^\d{4}-\d{2}-\d{2}$/.test(value) ? `${value}T12:00:00-05:00` : value}
                    includeTime={false}
                />
            ),
        },
        { key: "motivo", header: "Motivo", render: (value) => <NotasCell value={value} /> },
        {
            key: "estado",
            header: "Estado",
            render: (value) => <CompensacionEstado dominio="registro" valor={value} />,
        },
        {
            key: "importe",
            header: "Monto",
            align: "right",
            render: (value) => (value == null ? "Por validar" : new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" }).format(Number(value))),
        },
    ];
    return (
        <div className="min-w-0 space-y-3 [&_td]:text-xs">
            <div className="sm:max-w-xs">
                <CompensacionPanel title="Registros del Mes">
                    <p className="mt-1 text-display-xs font-semibold text-primary tabular-nums">{busy || error || !data ? "—" : data.total}</p>
                    <p className="mt-1 text-xs text-tertiary">Del concepto seleccionado, en todos los estados.</p>
                </CompensacionPanel>
            </div>
            {error && <AlertMessage tone="error">{error}</AlertMessage>}
            <DataTable
                density="compact"
                wrapText
                columns={columns}
                data={data?.items ?? []}
                isLoading={busy}
                page={page}
                pageSize={size}
                totalPages={Math.max(1, Math.ceil((data?.total ?? 0) / size))}
                onPageChange={setPage}
                onPageSizeChange={(value) => {
                    setSize(value);
                    setPage(1);
                }}
                emptyMessage={error ? "Consulta no disponible" : "Sin registros de este concepto en el mes"}
                toolbar={toolbar}
            />
        </div>
    );
};
