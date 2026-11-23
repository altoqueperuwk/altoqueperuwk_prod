import { useState } from "react";
import { Save01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { useAlert } from "@/components/shared/alert-center";
import { CompensacionDialogFooter, CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionSurface } from "../shared/compensacion-surface";
import type { CatalogItem } from "./colaboradores.types";
import { type CuentaFicha, CuentasFicha, cuentasFichaError } from "./cuentas-ficha";

/** Los cambios se confirman con la ficha completa, en una sola transacción. */
export const CuentasDepositoDialog = ({
    rows,
    bancos,
    onSave,
    onClose,
}: {
    rows: CuentaFicha[];
    bancos: CatalogItem[];
    onSave: (rows: CuentaFicha[]) => void;
    onClose: () => void;
}) => {
    const [draft, setDraft] = useState(() => rows.map((row) => ({ ...row })));
    const [removeIndex, setRemoveIndex] = useState<number | null>(null);
    const [pendingAccount, setPendingAccount] = useState(false);
    const notify = useAlert();
    const remove = (index: number) => {
        setDraft((current) =>
            current[index].id
                ? current.map((row, i) => (i === index ? { ...row, eliminar: true, esPrincipal: false, dirty: true } : row))
                : current.filter((_, i) => i !== index),
        );
        setRemoveIndex(null);
    };
    const save = () => {
        if (pendingAccount) return notify("validation", "Agrega la nueva cuenta o guarda la fila en edición antes de confirmar.");
        const error = cuentasFichaError(draft);
        if (error) return notify("validation", error);
        onSave(draft);
    };
    return (
        <CompensacionSurface title="Cuentas para Depósito" onClose={onClose} maxWidth="4xl">
            <div className="flex w-full flex-col overflow-hidden! rounded-xl border border-secondary bg-primary shadow-xl">
                <CompensacionDialogHeader title="Cuentas para Depósito" onClose={onClose} />
                <div className="min-h-0 flex-1 space-y-3 overflow-y-auto p-3">
                    {removeIndex !== null && (
                        <div aria-label="Confirmar quitar cuenta" className="space-y-2 rounded-lg border border-secondary bg-secondary p-3">
                            <p className="text-sm text-primary">¿Quitar esta cuenta de depósito? Se conservará su historial de pagos.</p>
                            <div className="flex justify-end gap-2">
                                <Button size="sm" color="secondary" onClick={() => setRemoveIndex(null)}>
                                    Cancelar
                                </Button>
                                <Button size="sm" color="primary" iconLeading={XClose} onClick={() => remove(removeIndex)}>
                                    Confirmar Quitar Cuenta
                                </Button>
                            </div>
                        </div>
                    )}
                    <fieldset disabled={removeIndex !== null} className="min-w-0">
                        <CuentasFicha
                            rows={draft}
                            bancos={bancos}
                            onChange={setDraft}
                            loading={false}
                            error=""
                            onPendingChange={setPendingAccount}
                            onRequestRemove={(index) => (draft[index].id ? setRemoveIndex(index) : remove(index))}
                        />
                    </fieldset>
                </div>
                <CompensacionDialogFooter>
                    <Button size="sm" color="secondary" iconLeading={XClose} onClick={onClose}>
                        Cancelar Cuentas
                    </Button>
                    <Button size="sm" color="primary" iconLeading={Save01} isDisabled={removeIndex !== null} onClick={save}>
                        Guardar Cuentas
                    </Button>
                </CompensacionDialogFooter>
            </div>
        </CompensacionSurface>
    );
};
