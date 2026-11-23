import { useEffect, useState } from "react";
import { Edit03, Plus, Save01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { type ColumnDef } from "@/components/shared/data-table";
import { StatusBadge } from "@/components/shared/status-badge";
import { CompensacionDataTable as DataTable } from "@/features/compensaciones/shared/compensacion-data-table";
import { compensationTableActionClass } from "../shared/compensacion-table-styles";
import type { CatalogItem } from "./colaboradores.types";

export interface CuentaFicha {
    id?: number;
    idBanco: number;
    bancoOriginal?: number;
    tipoCuenta: string;
    numeroCuenta: string;
    esPrincipal: boolean;
    dirty?: boolean;
    eliminar?: boolean;
}

export const cuentasFichaError = (rows: CuentaFicha[]) =>
    rows.some(
        (account) =>
            !account.eliminar &&
            (!account.idBanco ||
                !account.numeroCuenta.trim() ||
                (!account.id && !/^\d+$/.test(account.numeroCuenta.trim())) ||
                (account.id && account.idBanco !== account.bancoOriginal && account.numeroCuenta.includes("*"))),
    )
        ? "Completa banco y número de cuenta. Si cambias de banco, ingresa el nuevo número completo."
        : "";

const emptyAccount = (principal = false): CuentaFicha => ({ idBanco: 0, tipoCuenta: "AHORROS", numeroCuenta: "", esPrincipal: principal });
const accountTypes = [
    { id: "AHORROS", label: "Ahorros" },
    { id: "CORRIENTE", label: "Corriente" },
];

export const CuentasFicha = ({
    rows,
    bancos,
    onChange,
    loading,
    error,
    onRequestRemove,
    onPendingChange,
}: {
    rows: CuentaFicha[];
    bancos: CatalogItem[];
    onChange: (rows: CuentaFicha[]) => void;
    loading: boolean;
    error: string;
    onRequestRemove?: (index: number) => void;
    onPendingChange?: (pending: boolean) => void;
}) => {
    const notify = useAlert();
    const [newAccount, setNewAccount] = useState(() => emptyAccount(!rows.some((row) => !row.eliminar)));
    const [editingIndex, setEditingIndex] = useState<number | null>(null);
    const [edited, setEdited] = useState<CuentaFicha | null>(null);
    const bankItems = bancos.map((bank) => ({ id: bank.id, label: bank.nombre }));
    const pending = Boolean(newAccount.idBanco || newAccount.numeroCuenta.trim() || editingIndex !== null);
    useEffect(() => {
        onPendingChange?.(pending);
    }, [pending, onPendingChange]);
    const add = () => {
        const message = cuentasFichaError([newAccount]);
        if (message) return notify("error", message);
        onChange([
            ...rows.map((row) => (newAccount.esPrincipal && row.esPrincipal ? { ...row, esPrincipal: false, dirty: true } : row)),
            { ...newAccount, dirty: true },
        ]);
        setNewAccount(emptyAccount());
    };
    const finishEdit = () => {
        if (editingIndex === null || !edited) return;
        const message = cuentasFichaError([edited]);
        if (message) return notify("error", message);
        onChange(
            rows.map((row, index) =>
                index === editingIndex ? { ...edited, dirty: true } : edited.esPrincipal && row.esPrincipal ? { ...row, esPrincipal: false, dirty: true } : row,
            ),
        );
        setEditingIndex(null);
        setEdited(null);
    };
    const disabled = loading || Boolean(error);
    const visibleRows = rows.map((row, index) => ({ ...row, id: row.id ?? `new-${index}`, sourceIndex: index })).filter((row) => !row.eliminar);
    const columns: ColumnDef[] = [
        {
            key: "idBanco",
            header: "Banco",
            width: "10rem",
            render: (_, row) =>
                editingIndex === Number(row.sourceIndex) && edited ? (
                    <Select
                        aria-label={`Banco ${Number(row.sourceIndex) + 1}`}
                        size="sm"
                        items={bankItems}
                        selectedKey={edited.idBanco || null}
                        onSelectionChange={(key) => setEdited({ ...edited, idBanco: Number(key) })}
                    >
                        {(bank) => <Select.Item id={bank.id}>{bank.label}</Select.Item>}
                    </Select>
                ) : (
                    <span className="whitespace-nowrap">{bancos.find((bank) => bank.id === row.idBanco)?.nombre || "Sin banco"}</span>
                ),
        },
        {
            key: "tipoCuenta",
            header: "Tipo",
            width: "8.5rem",
            render: (_, row) =>
                editingIndex === Number(row.sourceIndex) && edited ? (
                    <Select
                        aria-label={`Tipo ${Number(row.sourceIndex) + 1}`}
                        size="sm"
                        items={accountTypes}
                        selectedKey={edited.tipoCuenta}
                        onSelectionChange={(key) => setEdited({ ...edited, tipoCuenta: String(key) })}
                    >
                        {(type) => <Select.Item id={type.id}>{type.label}</Select.Item>}
                    </Select>
                ) : (
                    <span className="whitespace-nowrap text-secondary">{row.tipoCuenta === "AHORROS" ? "Ahorros" : "Corriente"}</span>
                ),
        },
        {
            key: "numeroCuenta",
            header: "Nro. de Cuenta",
            render: (_, row) =>
                editingIndex === Number(row.sourceIndex) && edited ? (
                    <Input
                        aria-label={`Nro. de Cuenta ${Number(row.sourceIndex) + 1}`}
                        size="sm"
                        value={edited.numeroCuenta}
                        onChange={(numeroCuenta) => setEdited({ ...edited, numeroCuenta })}
                    />
                ) : (
                    <span className="whitespace-nowrap tabular-nums">{String(row.numeroCuenta)}</span>
                ),
        },
        {
            key: "esPrincipal",
            header: "Principal",
            width: "5rem",
            render: (_, row) =>
                editingIndex === Number(row.sourceIndex) && edited ? (
                    <input
                        type="checkbox"
                        aria-label={`Cuenta principal ${Number(row.sourceIndex) + 1}`}
                        checked={edited.esPrincipal}
                        onChange={(event) => setEdited({ ...edited, esPrincipal: event.target.checked })}
                    />
                ) : (
                    <StatusBadge>{row.esPrincipal ? "Sí" : "No"}</StatusBadge>
                ),
        },
    ];
    return (
        <div className="space-y-3">
            <div className="grid min-w-0 items-end gap-2 sm:grid-cols-2 md:grid-cols-[10rem_8.5rem_minmax(10rem,1fr)_auto_auto] [&_label]:whitespace-nowrap [&>div]:min-w-0">
                <Select
                    label="Banco"
                    placeholder="Selecciona"
                    size="sm"
                    items={bankItems}
                    selectedKey={newAccount.idBanco || null}
                    isDisabled={disabled || editingIndex !== null}
                    onSelectionChange={(key) => setNewAccount((current) => ({ ...current, idBanco: Number(key) }))}
                >
                    {(bank) => <Select.Item id={bank.id}>{bank.label}</Select.Item>}
                </Select>
                <Select
                    label="Tipo"
                    size="sm"
                    items={accountTypes}
                    selectedKey={newAccount.tipoCuenta}
                    isDisabled={disabled || editingIndex !== null}
                    onSelectionChange={(key) => setNewAccount((current) => ({ ...current, tipoCuenta: String(key) }))}
                >
                    {(type) => <Select.Item id={type.id}>{type.label}</Select.Item>}
                </Select>
                <Input
                    label="Nro. de Cuenta"
                    size="sm"
                    inputMode="numeric"
                    className="sm:col-span-2 md:col-span-1"
                    value={newAccount.numeroCuenta}
                    isDisabled={disabled || editingIndex !== null}
                    onChange={(numeroCuenta) => setNewAccount((current) => ({ ...current, numeroCuenta }))}
                />
                <label className="flex min-h-9 items-center gap-2 text-xs text-secondary">
                    <input
                        type="checkbox"
                        aria-label="Nueva cuenta principal"
                        checked={newAccount.esPrincipal}
                        disabled={disabled || editingIndex !== null}
                        onChange={(event) => setNewAccount((current) => ({ ...current, esPrincipal: event.target.checked }))}
                    />
                    Principal
                </label>
                <Button size="sm" color="primary" iconLeading={Plus} isDisabled={disabled || editingIndex !== null} onClick={add}>
                    Agregar
                </Button>
            </div>
            {error && <AlertMessage tone="error">{error}</AlertMessage>}
            <div className="min-w-0 [&_td]:py-2 [&_td]:text-xs [&_th]:py-2">
                <DataTable
                    columns={columns}
                    data={visibleRows}
                    isLoading={loading}
                    density="compact"
                    wrapText
                    hidePagination
                    page={1}
                    totalPages={1}
                    pageSize={Math.max(1, visibleRows.length)}
                    onPageChange={() => {}}
                    onPageSizeChange={() => {}}
                    toolbar={<h3 className="text-xs font-medium text-tertiary">Cuentas Registradas</h3>}
                    renderEmptyState={() => <p className="text-xs text-tertiary">Sin cuentas registradas.</p>}
                    renderActions={(record) => {
                        const index = Number(record.sourceIndex);
                        return editingIndex === index ? (
                            <>
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={Save01}
                                    tooltip={`Guardar Cuenta ${index + 1}`}
                                    className={compensationTableActionClass}
                                    onClick={finishEdit}
                                />
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={XClose}
                                    tooltip={`Cancelar Edición de Cuenta ${index + 1}`}
                                    className={compensationTableActionClass}
                                    onClick={() => {
                                        setEditingIndex(null);
                                        setEdited(null);
                                    }}
                                />
                            </>
                        ) : (
                            <>
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={Edit03}
                                    tooltip={`Editar Cuenta ${index + 1}`}
                                    className={compensationTableActionClass}
                                    isDisabled={editingIndex !== null}
                                    onClick={() => {
                                        setEditingIndex(index);
                                        setEdited({ ...rows[index] });
                                    }}
                                />
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={XClose}
                                    tooltip={`Quitar Cuenta ${index + 1}`}
                                    className={compensationTableActionClass}
                                    isDisabled={editingIndex !== null}
                                    onClick={() => onRequestRemove?.(index)}
                                />
                            </>
                        );
                    }}
                />
            </div>
        </div>
    );
};
