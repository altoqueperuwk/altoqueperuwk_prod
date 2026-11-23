import { Download01, XClose } from "@untitledui/icons";
import { MonthPicker } from "@/components/application/date-picker/month-picker";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { CompensacionFiltros } from "@/features/compensaciones/shared/compensacion-filtros";
import { CompensacionDatePicker } from "../shared/compensacion-date-picker";

export interface SafetyPayFiltrosProps {
    month: string;
    onMonthChange: (value: string) => void;
    documento: string;
    onDocumentoChange: (value: string) => void;
    nombreCliente: string;
    onNombreClienteChange: (value: string) => void;
    colaborador: string;
    onColaboradorChange: (value: string) => void;
    bank: string;
    onBankChange: (value: string) => void;
    code: string;
    codeOptions: string[];
    onCodeChange: (value: string) => void;
    from: string;
    onFromChange: (value: string) => void;
    to: string;
    onToChange: (value: string) => void;
    duplicates: boolean;
    onDuplicatesChange: (value: boolean) => void;
    onClear: () => void;
    exporting: boolean;
    exportDisabled: boolean;
    onExport: () => void;
}

export const SafetyPayFiltros = ({
    month,
    onMonthChange,
    documento,
    onDocumentoChange,
    nombreCliente,
    onNombreClienteChange,
    colaborador,
    onColaboradorChange,
    bank,
    onBankChange,
    code,
    codeOptions,
    onCodeChange,
    from,
    onFromChange,
    to,
    onToChange,
    duplicates,
    onDuplicatesChange,
    onClear,
    exporting,
    exportDisabled,
    onExport,
}: SafetyPayFiltrosProps) => (
    <CompensacionFiltros toolbar>
        <div className="flex flex-wrap items-end gap-2">
            <Input
                aria-label="Filtrar por DNI"
                className="w-full sm:w-32"
                placeholder="DNI"
                inputMode="numeric"
                maxLength={9}
                size="sm"
                value={documento}
                onChange={(value) => onDocumentoChange(value.replace(/\D/g, "").slice(0, 9))}
            />
            <Input
                aria-label="Filtrar por cliente"
                className="w-full sm:w-56"
                placeholder="Nombre Cliente"
                maxLength={200}
                size="sm"
                value={nombreCliente}
                onChange={onNombreClienteChange}
            />
            <Input
                aria-label="Filtrar por colaborador"
                className="w-full sm:w-56"
                placeholder="Nombre o DNI Colaborador"
                maxLength={200}
                size="sm"
                value={colaborador}
                onChange={onColaboradorChange}
            />
            <div className="w-44">
                <CompensacionDatePicker hideLabel label="Desde" value={from} onChange={onFromChange} />
            </div>
            <div className="w-44">
                <CompensacionDatePicker hideLabel label="Hasta" value={to} onChange={onToChange} />
            </div>
            <MonthPicker hideLabel label="Periodo" value={month} allowAllMonths={false} onChange={onMonthChange} />
            <div className="w-40">
                <Select
                    aria-label="Filtrar por banco"
                    size="sm"
                    selectedKey={bank}
                    items={[{ id: "", label: "Todos" }, ...["CMR", "IBK", "IO", "Sin banco"].map((id) => ({ id, label: id }))]}
                    onSelectionChange={(key) => onBankChange(String(key ?? ""))}
                >
                    {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                </Select>
            </div>
            <div className="w-40">
                <Select
                    aria-label="Filtrar por código"
                    size="sm"
                    selectedKey={code}
                    items={[{ id: "", label: "Todos" }, ...codeOptions.map((id) => ({ id, label: id }))]}
                    onSelectionChange={(key) => onCodeChange(String(key ?? ""))}
                >
                    {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                </Select>
            </div>
            <div className="w-48">
                <Select
                    aria-label="Filtrar por riesgo"
                    size="sm"
                    selectedKey={duplicates ? "duplicados" : "todos"}
                    items={[
                        { id: "todos", label: "Todos los códigos" },
                        { id: "duplicados", label: "Solo duplicados" },
                    ]}
                    onSelectionChange={(key) => onDuplicatesChange(key === "duplicados")}
                >
                    {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                </Select>
            </div>
            <Button size="sm" color="secondary" iconLeading={XClose} onClick={onClear}>
                Limpiar
            </Button>
            <Button size="sm" color="primary" iconLeading={Download01} isLoading={exporting} isDisabled={exportDisabled} onClick={onExport}>
                Descargar Excel
            </Button>
        </div>
    </CompensacionFiltros>
);
