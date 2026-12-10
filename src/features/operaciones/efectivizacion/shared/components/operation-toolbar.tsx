import type { ReactNode } from "react";
import { Copy01 } from "@untitledui/icons";
import { Badge } from "@/components/base/badges/badges";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";

interface OperationToolbarProps {
    activeFilter: string;
    actions: string[];
    code?: string;
    codeMaxLength?: number;
    dateFrom?: string;
    dateTo?: string;
    dateRangeLabel?: string;
    dni: string;
    /** Fechas (dd/mm/aaaa) de la tabla activa; sin ellas no se muestra el desplegable. */
    fechas?: string[];
    fecha?: string;
    extraFilters?: ReactNode;
    filters: string[];
    /** Cantidad por filtro; sin ella los botones se muestran sin contador. */
    filterCounts?: Record<string, number>;
    isActionDisabled?: (action: string) => boolean;
    onAction?: (action: string) => void;
    onCodeChange?: (value: string) => void;
    onDateFromChange?: (value: string) => void;
    onDateToChange?: (value: string) => void;
    onDniChange: (value: string) => void;
    onFechaChange?: (value: string) => void;
    onFilterChange: (value: string) => void;
    onCopyTable?: () => void;
    showDateRange?: boolean;
}

export const OperationToolbar = ({
    activeFilter,
    actions,
    code = "",
    codeMaxLength,
    dateFrom = "",
    dateTo = "",
    dateRangeLabel,
    dni,
    fechas,
    fecha = "",
    extraFilters,
    filters,
    filterCounts,
    isActionDisabled,
    onAction,
    onCodeChange,
    onDateFromChange,
    onDateToChange,
    onDniChange,
    onFechaChange,
    onFilterChange,
    onCopyTable,
    showDateRange = false,
}: OperationToolbarProps) => {
    const actionLabels: Record<string, string> = {
        "Emp. Salida": "Empresa Transferencia",
        Transferencia: "Transferir",
    };

    return (
        <div className="flex flex-wrap items-center justify-between gap-3 border-t border-secondary px-4 py-3">
            <div className="flex flex-wrap items-center gap-2">
                {onCodeChange && (
                    <Input
                        size="sm"
                        label=""
                        aria-label="Codigo operacion"
                        placeholder="Cod. Operacion"
                        value={code}
                        maxLength={codeMaxLength}
                        onChange={onCodeChange}
                        className="w-44"
                    />
                )}
                <Input
                    size="sm"
                    label=""
                    aria-label="DNI"
                    placeholder="DNI"
                    value={dni}
                    onChange={onDniChange}
                    className="w-44"
                />
                {fechas && onFechaChange && !showDateRange && (
                    <Select
                        aria-label="Fecha"
                        size="sm"
                        className="w-40"
                        placeholder="Fecha"
                        items={[{ id: "", label: "Todas las fechas" }, ...fechas.map((item) => ({ id: item, label: item }))]}
                        selectedKey={fecha}
                        onSelectionChange={(key) => onFechaChange(String(key ?? ""))}
                    >
                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                    </Select>
                )}
                {extraFilters}
                {showDateRange && (
                    <>
                        {dateRangeLabel && (
                            <span className="ml-2 shrink-0 text-sm font-medium text-secondary">{dateRangeLabel}</span>
                        )}
                        <Input
                            size="sm"
                            label=""
                            aria-label="Fecha Desde"
                            type="date"
                            value={dateFrom}
                            onChange={onDateFromChange}
                            className="w-40"
                        />
                        <Input
                            size="sm"
                            label=""
                            aria-label="Fecha Hasta"
                            type="date"
                            value={dateTo}
                            onChange={onDateToChange}
                            className="w-40"
                        />
                    </>
                )}
                {!showDateRange &&
                    filters.map((filter) => (
                        <Button
                            key={filter}
                            size="sm"
                            color={filter === activeFilter ? "primary" : "tertiary"}
                            className={filter === activeFilter ? "atk-selected" : undefined}
                            onClick={() => onFilterChange(filter)}
                        >
                            {filterCounts?.[filter] === undefined ? (
                                filter
                            ) : (
                                <span className="flex items-center gap-1.5">
                                    {filter}
                                    <Badge size="sm" type="modern" className="atk-count -my-px">
                                        {filterCounts[filter]}
                                    </Badge>
                                </span>
                            )}
                        </Button>
                    ))}
            </div>
            <div className="flex flex-wrap items-center gap-2">
                {actions.map((action) => (
                    <Button
                        key={action}
                        size="sm"
                        color="secondary"
                        className="atk-gold-hover"
                        isDisabled={isActionDisabled?.(action) ?? true}
                        onClick={() => onAction?.(action)}
                    >
                        {actionLabels[action] ?? action}
                    </Button>
                ))}
                {onCopyTable && (
                    <Button
                        size="sm"
                        color="secondary"
                        iconLeading={Copy01}
                        className="atk-gold-hover"
                        onClick={onCopyTable}
                    >
                        Copiar
                    </Button>
                )}
            </div>
        </div>
    );
};
