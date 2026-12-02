import { useState } from "react";
import { ChevronDown, SearchLg } from "@untitledui/icons";
import { useFilter } from "react-aria";
import {
    Autocomplete as AriaAutocomplete,
    Button as AriaButton,
    Dialog as AriaDialog,
    DialogTrigger as AriaDialogTrigger,
    Input as AriaInput,
    ListBox as AriaListBox,
    Popover as AriaPopover,
    SearchField as AriaSearchField,
} from "react-aria-components";
import { SelectItem } from "@/components/base/select/select-item";
import { SelectContext } from "@/components/base/select/select-shared";
import { cx } from "@/utils/cx";

interface EmpresaSelectProps {
    empresas: { id: number; label: string }[];
    seleccionada: number | null;
    placeholder: string;
    isDisabled?: boolean;
    className?: string;
    onChange: (id: number) => void;
}

/** Desplegable de una sola empresa con el buscador como primer elemento de la lista. */
export const EmpresaSelect = ({ empresas, seleccionada, placeholder, isDisabled, className, onChange }: EmpresaSelectProps) => {
    const { contains } = useFilter({ sensitivity: "base" });
    const [abierto, setAbierto] = useState(false);
    const [busqueda, setBusqueda] = useState("");
    const actual = empresas.find((empresa) => empresa.id === seleccionada);

    return (
        <SelectContext.Provider value={{ size: "sm" }}>
            <AriaDialogTrigger
                isOpen={abierto}
                onOpenChange={(siguiente) => {
                    setAbierto(siguiente);
                    setBusqueda("");
                }}
            >
                <AriaButton
                    aria-label={`Empresa: ${actual?.label ?? placeholder}`}
                    isDisabled={isDisabled}
                    className={({ isFocusVisible, isPressed }) =>
                        cx(
                            "atk-input flex cursor-pointer items-center gap-2 rounded-lg bg-primary px-3 py-2 text-left text-sm shadow-xs ring-1 ring-primary outline-hidden transition duration-100 ease-linear ring-inset disabled:cursor-not-allowed disabled:opacity-50",
                            (isFocusVisible || isPressed) && "ring-2 ring-brand",
                            className,
                        )
                    }
                >
                    <span className={cx("min-w-0 flex-1 truncate", actual ? "font-medium text-primary" : "text-placeholder")}>
                        {actual?.label ?? placeholder}
                    </span>
                    <ChevronDown aria-hidden="true" className="size-4 shrink-0 stroke-[2.25px] text-fg-quaternary" />
                </AriaButton>

                <AriaPopover
                    placement="bottom"
                    offset={4}
                    className={({ isEntering, isExiting }) =>
                        cx(
                            "w-(--trigger-width) overflow-hidden rounded-lg bg-primary shadow-lg ring-1 ring-secondary_alt outline-hidden",
                            isEntering && "duration-150 ease-out animate-in fade-in",
                            isExiting && "duration-100 ease-in animate-out fade-out",
                        )
                    }
                >
                    <AriaDialog aria-label="Elegir empresa" className="outline-hidden">
                        <AriaAutocomplete filter={contains} inputValue={busqueda} onInputChange={setBusqueda}>
                            <AriaSearchField aria-label="Buscar empresa" autoFocus className="border-b border-secondary">
                                <div className="flex items-center gap-2 px-3 py-2.5">
                                    <SearchLg aria-hidden="true" className="size-4 shrink-0 text-fg-quaternary" />
                                    <AriaInput
                                        placeholder="Buscar empresa"
                                        className="w-full appearance-none bg-transparent text-sm text-primary outline-hidden placeholder:text-placeholder"
                                    />
                                </div>
                            </AriaSearchField>
                            <AriaListBox
                                aria-label="Empresas"
                                items={empresas}
                                selectionMode="single"
                                disallowEmptySelection
                                selectedKeys={seleccionada === null ? [] : [seleccionada]}
                                onSelectionChange={(keys) => {
                                    const [id] = keys === "all" ? [] : [...keys];
                                    if (id !== undefined) onChange(Number(id));
                                    setAbierto(false);
                                    setBusqueda("");
                                }}
                                renderEmptyState={() => <p className="px-3 py-4 text-center text-sm text-tertiary">No hay empresas con ese nombre.</p>}
                                className="max-h-68 overflow-y-auto py-1 outline-hidden"
                            >
                                {(empresa) => (
                                    <SelectItem id={empresa.id} textValue={empresa.label}>
                                        {empresa.label}
                                    </SelectItem>
                                )}
                            </AriaListBox>
                        </AriaAutocomplete>
                    </AriaDialog>
                </AriaPopover>
            </AriaDialogTrigger>
        </SelectContext.Provider>
    );
};
