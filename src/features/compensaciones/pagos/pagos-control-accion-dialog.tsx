import { Save01, XClose } from "@untitledui/icons";
import { Button } from "@/components/base/buttons/button";
import { Checkbox } from "@/components/base/checkbox/checkbox";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { TextArea } from "@/components/base/textarea/textarea";
import { CompensacionDialogFooter, CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionSurface } from "../shared/compensacion-surface";

export type PagosAccion = { mode: "voucher" | "revision" | "cuadre" | "descargo"; id: number; evidence?: string; state?: string };

const titulo = (mode: PagosAccion["mode"]) => (mode === "cuadre" ? "Revisión de Cuadre" : mode === "descargo" ? "Presentar Descargo" : "Voucher");

export const PagosAccionDialog = ({
    action,
    esAdmin,
    saving,
    disabled,
    invalid,
    evidence,
    reason,
    decision,
    confirm,
    onEvidence,
    onReason,
    onDecision,
    onConfirm,
    onClose,
    onSave,
}: {
    action: PagosAccion;
    esAdmin: boolean;
    saving: boolean;
    disabled: boolean;
    invalid: boolean;
    evidence: string;
    reason: string;
    decision: string;
    confirm: boolean;
    onEvidence: (v: string) => void;
    onReason: (v: string) => void;
    onDecision: (v: string) => void;
    onConfirm: (v: boolean) => void;
    onClose: () => void;
    onSave: () => void;
}) => (
    <CompensacionSurface title={titulo(action.mode)} busy={saving} onClose={onClose}>
        <div className="flex flex-col overflow-hidden">
            <CompensacionDialogHeader title={<>{titulo(action.mode)}</>} onClose={onClose} busy={saving} />
            <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4">
                <Input
                    label="Evidencia"
                    placeholder="https://…"
                    value={evidence}
                    onChange={onEvidence}
                    isDisabled={saving || action.mode === "revision"}
                    maxLength={2000}
                />
                {action.mode === "revision" && evidence && (
                    <a href={evidence} target="_blank" rel="noopener noreferrer" className="text-sm text-brand-secondary underline">
                        Abrir evidencia
                    </a>
                )}
                {action.mode !== "voucher" && <TextArea label="Motivo" value={reason} onChange={onReason} rows={4} isRequired isDisabled={saving} />}
                {(action.mode === "revision" || (action.mode === "cuadre" && esAdmin)) && (
                    <Select
                        label="Decisión"
                        selectedKey={decision}
                        isDisabled={saving}
                        onSelectionChange={(id) => onDecision(String(id))}
                        items={
                            action.mode === "revision"
                                ? [
                                      { id: "VALIDADO", label: "Validar" },
                                      { id: "OBSERVADO", label: "Observar" },
                                  ]
                                : [
                                      { id: "VALIDADO", label: "Aprobar" },
                                      { id: "RECHAZADO", label: "Rechazar" },
                                  ]
                        }
                    >
                        {(item) => <Select.Item {...item} />}
                    </Select>
                )}
                {action.mode === "cuadre" && esAdmin && decision !== "RECHAZADO" && (
                    <Checkbox label="Verifiqué la conciliación con el banco y su evidencia" isSelected={confirm} onChange={onConfirm} />
                )}
            </div>
            <CompensacionDialogFooter>
                <Button color="secondary" size="sm" iconLeading={XClose} isDisabled={saving} onClick={onClose}>
                    Cancelar
                </Button>
                <Button color="primary" size="sm" iconLeading={Save01} isDisabled={disabled || invalid} onClick={onSave}>
                    Guardar
                </Button>
            </CompensacionDialogFooter>
        </div>
    </CompensacionSurface>
);
