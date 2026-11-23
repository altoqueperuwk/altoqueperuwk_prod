import type { ColumnDef } from "@/components/shared/data-table";
import { CompensacionDataTable as DataTable } from "../shared/compensacion-data-table";
import { CompensacionEstado } from "../shared/compensacion-estado";
import { estadoVisual } from "../shared/compensacion-estados";
import { CompensacionPanel } from "../shared/compensacion-panel";
import type { AsistenciaCabecera } from "./asistencia.types";

const marcacion = (code: string | undefined, side?: "entrada" | "salida") =>
    code === "SIN_MARCACION" && side ? (side === "entrada" ? "SIN_ENTRADA" : "SIN_SALIDA") : code;
export const asistenciaStatus = (code: string | undefined, side?: "entrada" | "salida") => {
    const { label, tone } = estadoVisual("asistencia", marcacion(code, side));
    return { label, color: tone };
};
export const AsistenciaStatusBadge = ({ code, side }: { code?: string; side?: "entrada" | "salida" }) => (
    <CompensacionEstado dominio="asistencia" valor={marcacion(code, side)} detalle={code} />
);

const confirmationFormatter = new Intl.DateTimeFormat("es-PE", {
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    timeZone: "America/Lima",
});
const confirmationTimeFormatter = new Intl.DateTimeFormat("es-PE", {
    hour: "numeric",
    minute: "2-digit",
    timeZone: "America/Lima",
});

/** Panel de la última carga; usa DataTable para conservar la información del registro administrativo. */
export const AsistenciaArchivoPanel = ({ cabecera, isLoading }: { cabecera: AsistenciaCabecera | null; isLoading: boolean }) => {
    const columns: ColumnDef[] = [
        {
            key: "archivo",
            header: "Archivo",
            width: "58%",
            render: (value) => <span className="font-medium break-all text-primary">{String(value)}</span>,
        },
        {
            key: "estado",
            header: "Estado",
            width: "18%",
            render: (value) => (value ? <CompensacionEstado dominio="importacion" valor={String(value)} /> : <span className="text-xs text-tertiary">—</span>),
        },
        {
            key: "confirmado",
            header: "Fecha de confirmación",
            render: (value) => {
                if (!value) return <span className="text-xs text-tertiary">—</span>;
                const date = new Date(String(value));
                return (
                    <div className="space-y-1 text-xs text-tertiary">
                        <p>{confirmationFormatter.format(date)}</p>
                        <p>{confirmationTimeFormatter.format(date)}</p>
                    </div>
                );
            },
        },
    ];
    const data: Record<string, unknown>[] = [
        {
            id: cabecera?.archivo?.id ?? "archivo",
            archivo: isLoading ? "Consultando…" : (cabecera?.archivo?.nombreArchivo ?? "Sin archivo confirmado"),
            estado: cabecera?.archivo ? "CONFIRMADA" : "",
            confirmado: cabecera?.archivo?.fechaConfirmacion ?? null,
        },
    ];

    return (
        <CompensacionPanel title="Último Archivo Cargado">
            <DataTable
                columns={columns}
                data={data}
                isLoading={isLoading}
                page={1}
                totalPages={1}
                pageSize={1}
                onPageChange={() => undefined}
                onPageSizeChange={() => undefined}
                hidePagination
                emptyMessage="Sin archivo confirmado"
                emptyDescription="No hay una carga de asistencia confirmada."
            />
        </CompensacionPanel>
    );
};
