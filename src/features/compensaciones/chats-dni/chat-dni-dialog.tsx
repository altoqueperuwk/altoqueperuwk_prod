import { useRef, useState } from "react";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { useAlert } from "@/components/shared/alert-center";
import { oracionValidacion } from "@/features/compensaciones/shared/compensacion-validacion";
import { fechaLima } from "../evidencias/tarjeta-tercero-form";
import { CompensacionDialogFooter } from "../shared/compensacion-dialog-chrome";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { chatsDniService } from "./chats-dni.service";

/** Registra un chat por DNI. La clave se conserva entre reintentos para no duplicar el envío. */
export const ChatDniDialog = ({ month, onClose, onSaved }: { month: string; onClose: () => void; onSaved: () => void }) => {
    const notify = useAlert();

    const todayLima = fechaLima();
    const [year, mon] = month.split("-").map(Number);
    const lastDay = new Date(Date.UTC(year, mon, 0)).toISOString().slice(0, 10);
    const today = todayLima < lastDay ? todayLima : lastDay;
    const [dni, setDni] = useState("");
    const [date, setDate] = useState(today);

    const [saving, setSaving] = useState(false);
    const key = useRef(crypto.randomUUID());
    const lock = useRef(false);
    const submit = async () => {
        if (lock.current) return;
        const problemasDeCampos1: string[] = [];
        if (!/^\d{8}$/.test(dni)) problemasDeCampos1.push("El DNI debe tener 8 dígitos.");
        if (!date || date > todayLima) problemasDeCampos1.push("La fecha de atención no puede ser futura.");
        if (problemasDeCampos1.length) return notify("validation", oracionValidacion(problemasDeCampos1));
        if (date.slice(0, 7) !== month) return notify("validation", "La fecha debe pertenecer al mes seleccionado.");
        lock.current = true;
        setSaving(true);

        try {
            await chatsDniService.register(dni, date, key.current);
            onSaved();
        } catch (cause) {
            notify("error", cause instanceof Error ? cause.message : "No se pudo registrar el chat");
        } finally {
            lock.current = false;
            setSaving(false);
        }
    };
    return (
        <CompensacionSurface title="Registrar chat por DNI" onClose={onClose} busy={saving}>
            <form
                className="mx-auto flex w-full max-w-md flex-col overflow-hidden rounded-xl border border-secondary bg-primary shadow-xl"
                onSubmit={(event) => {
                    event.preventDefault();
                    void submit();
                }}
            >
                <CompensacionDialogHeader title={<>Registrar chat por DNI</>} onClose={onClose} busy={saving}>
                    <p className="text-xs text-tertiary">El cliente debe estar registrado. Un mismo DNI cuenta una sola vez por mes.</p>
                </CompensacionDialogHeader>
                <div className="min-h-0 flex-1 space-y-4 overflow-y-auto p-4">
                    <Input
                        label="DNI del cliente"
                        size="sm"
                        isRequired
                        placeholder="12345678"
                        inputMode="numeric"
                        maxLength={8}
                        isDisabled={saving}
                        value={dni}
                        onChange={(value) => {
                            setDni(value.replace(/\D/g, "").slice(0, 8));
                        }}
                    />
                    <Input
                        label="Fecha de atención"
                        size="sm"
                        type="date"
                        isRequired
                        isDisabled={saving}
                        value={date}
                        onChange={(value) => {
                            setDate(value);
                        }}
                    />
                </div>
                <CompensacionDialogFooter>
                    <Button size="sm" color="secondary" isDisabled={saving} onClick={onClose}>
                        Cancelar
                    </Button>
                    <Button size="sm" type="submit" isLoading={saving}>
                        Registrar chat
                    </Button>
                </CompensacionDialogFooter>
            </form>
        </CompensacionSurface>
    );
};
