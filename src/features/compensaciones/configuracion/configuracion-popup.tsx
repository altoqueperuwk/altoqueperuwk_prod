import { useEffect, useRef, useState } from "react";
import { Save01, XClose } from "@untitledui/icons";
import { AnimatePresence, motion } from "motion/react";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { TextArea } from "@/components/base/textarea/textarea";
import { useAlert } from "@/components/shared/alert-center";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionSurface } from "../shared/compensacion-surface";

export type ConfigValue = string | number | boolean | null;
export interface ConfigField {
    key: string;
    label: string;
    type?: "text" | "number" | "date" | "month" | "time" | "textarea" | "select";
    required?: boolean;
    placeholder?: string;
    items?: { id: string | number; label: string }[];
    disabled?: boolean;
}
interface Props {
    isDisabled?: boolean;
    inline?: boolean;
    isOpen: boolean;
    title: string;
    description: string;
    fields: ConfigField[];
    initialValues: Record<string, ConfigValue>;
    onClose: () => void;
    onSave: (values: Record<string, ConfigValue>) => Promise<void>;
}

export const ConfiguracionPopup = ({ isOpen, title, description, fields, initialValues, onClose, onSave, inline = false, isDisabled = false }: Props) => {
    const notify = useAlert();
    const [values, setValues] = useState(initialValues);
    const [isSaving, setIsSaving] = useState(false);
    const session = useRef(0);
    const saving = useRef(false);
    const initialKey = JSON.stringify(initialValues);
    useEffect(() => {
        if (isOpen) setValues(JSON.parse(initialKey));
        saving.current = false;
        setIsSaving(false);
        return () => {
            session.current++;
        };
    }, [initialKey, isOpen]);
    const save = async () => {
        if (!isOpen || saving.current || isDisabled) return;
        const missing = fields.find(
            (field) =>
                field.required &&
                (values[field.key] === "" ||
                    values[field.key] === null ||
                    values[field.key] === undefined ||
                    (typeof values[field.key] === "string" && !String(values[field.key]).trim()) ||
                    (field.required && field.type === "select" && String(values[field.key]) === "0")),
        );
        if (missing) return notify("error", `${missing.label} es obligatorio`);
        const current = session.current;
        saving.current = true;
        setIsSaving(true);
        try {
            await onSave(values);
        } catch (cause) {
            if (current === session.current)
                notify("error", cause && typeof cause === "object" && "message" in cause ? String(cause.message) : "No se pudo guardar la configuración");
        } finally {
            if (current === session.current) {
                saving.current = false;
                setIsSaving(false);
            }
        }
    };
    return (
        <AnimatePresence>
            {isOpen && (
                <CompensacionSurface title={title} onClose={onClose} busy={isSaving} inline={inline}>
                    <motion.div
                        initial={{ opacity: 0, scale: 0.97, y: 10 }}
                        animate={{ opacity: 1, scale: 1, y: 0 }}
                        exit={{ opacity: 0, scale: 0.97, y: 10 }}
                        transition={{ duration: 0.18 }}
                        className={
                            inline
                                ? "flex w-full flex-col overflow-hidden rounded-xl border border-secondary bg-primary"
                                : "relative z-10 flex max-h-[92vh] w-full max-w-3xl flex-col overflow-hidden rounded-xl bg-primary shadow-xl"
                        }
                    >
                        <CompensacionDialogHeader title={<>{title}</>} onClose={inline ? undefined : onClose} busy={isSaving} inline={inline}>
                            <div>
                                <p className="mt-1 text-sm text-tertiary">{description}</p>
                            </div>
                        </CompensacionDialogHeader>
                        <div
                            className={`grid flex-1 gap-4 overflow-y-auto p-6 sm:grid-cols-2 ${inline ? "relative -mt-2 rounded-xl border-t border-secondary bg-primary" : ""}`}
                        >
                            {fields.map((field) =>
                                field.type === "textarea" ? (
                                    <div key={field.key} className="sm:col-span-2">
                                        <TextArea
                                            label={field.label}
                                            size="sm"
                                            rows={4}
                                            isRequired={field.required}
                                            isDisabled={field.disabled || isSaving || isDisabled}
                                            value={String(values[field.key] ?? "")}
                                            onChange={(value) => setValues((current) => ({ ...current, [field.key]: value }))}
                                        />
                                    </div>
                                ) : field.type === "select" ? (
                                    <Select
                                        key={field.key}
                                        label={field.label}
                                        size="sm"
                                        isRequired={field.required}
                                        isDisabled={field.disabled || isSaving || isDisabled}
                                        placeholder={field.placeholder ?? "Selecciona"}
                                        items={field.items ?? []}
                                        selectedKey={(values[field.key] as string | number | null) ?? ""}
                                        onSelectionChange={(key) => setValues((current) => ({ ...current, [field.key]: key === null ? "" : key }))}
                                    >
                                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                    </Select>
                                ) : (
                                    <Input
                                        key={field.key}
                                        label={field.label}
                                        size="sm"
                                        type={field.type ?? "text"}
                                        isRequired={field.required}
                                        isDisabled={field.disabled || isSaving || isDisabled}
                                        placeholder={field.placeholder}
                                        value={String(values[field.key] ?? "")}
                                        onChange={(value) => setValues((current) => ({ ...current, [field.key]: value }))}
                                    />
                                ),
                            )}
                        </div>
                        <div className="flex justify-end gap-3 border-t border-secondary px-6 py-4">
                            {!inline && (
                                <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={isSaving} onClick={onClose}>
                                    Cancelar
                                </Button>
                            )}
                            <Button size="sm" color="primary" iconLeading={Save01} isLoading={isSaving} isDisabled={isDisabled} onClick={() => void save()}>
                                Guardar
                            </Button>
                        </div>
                    </motion.div>
                </CompensacionSurface>
            )}
        </AnimatePresence>
    );
};
