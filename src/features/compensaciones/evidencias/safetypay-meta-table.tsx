import type { ComponentProps } from "react";
import { Edit03, Trash01 } from "@untitledui/icons";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import { safetypayColumns } from "./safetypay-columns";
import { SafetyPayFiltros } from "./safetypay-filtros";
import type { SafetyPayCodigo, SafetyPayPanel } from "./safetypay-panel.service";

export const SafetyPayMetaTable = ({
    data,
    busy,
    error,
    page,
    size,
    onPageChange,
    onPageSizeChange,
    filters,
    onEdit,
    onDelete,
    exporting,
    exportDisabled,
    onExport,
}: {
    data: SafetyPayPanel | null;
    busy: boolean;
    error: string;
    page: number;
    size: number;
    onPageChange: (page: number) => void;
    onPageSizeChange: (size: number) => void;
    filters: Omit<ComponentProps<typeof SafetyPayFiltros>, "exporting" | "exportDisabled" | "onExport">;
    onEdit: (row: SafetyPayCodigo) => void;
    onDelete: (row: SafetyPayCodigo) => void;
    exporting: boolean;
    exportDisabled: boolean;
    onExport: () => void;
}) => (
    <section aria-label="Códigos SafetyPay" className="min-w-0 space-y-3 [&_table]:min-w-[88rem]">
        {data && data.resumen.sin_codigo_cliente > 0 && (
            <p className="text-xs text-tertiary">
                {data.resumen.sin_codigo_cliente} registro(s) anterior(es) no tienen código cliente; no se inventa ese dato.
            </p>
        )}
        <DataTable
            rowAccent
            density="compact"
            wrapText
            columns={safetypayColumns}
            data={busy || error ? [] : (data?.items ?? []).map((row) => ({ ...row }))}
            isLoading={busy}
            page={page}
            pageSize={size}
            totalPages={Math.max(1, Math.ceil((data?.total ?? 0) / size))}
            onPageChange={onPageChange}
            onPageSizeChange={onPageSizeChange}
            emptyMessage={error ? "Consulta no disponible" : "Sin códigos SafetyPay en este período"}
            toolbar={<SafetyPayFiltros {...filters} exporting={exporting} exportDisabled={exportDisabled} onExport={onExport} />}
            renderActions={(row) => {
                const item = row as unknown as SafetyPayCodigo;
                if (item.puede_modificar !== true || String(item.estado).trim().toUpperCase() !== "PENDIENTE") return null;
                return (
                    <div className="flex items-center gap-1">
                        <ButtonUtility
                            size="xs"
                            color="tertiary"
                            icon={Edit03}
                            tooltip="Editar código pendiente"
                            className={compensationTableActionClass}
                            onClick={() => onEdit(item)}
                        />
                        <ButtonUtility
                            size="xs"
                            color="tertiary"
                            icon={Trash01}
                            tooltip="Eliminar código pendiente"
                            className={compensationTableActionClass}
                            onClick={() => onDelete(item)}
                        />
                    </div>
                );
            }}
        />
    </section>
);
