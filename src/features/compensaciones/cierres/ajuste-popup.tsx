import { useEffect, useRef, useState } from "react";
import { Check, RefreshCw01, Save01, XClose } from "@untitledui/icons";
import { AnimatePresence, motion } from "motion/react";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { Select } from "@/components/base/select/select";
import { TextArea } from "@/components/base/textarea/textarea";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { oracionValidacion } from "@/features/compensaciones/shared/compensacion-validacion";
import { CompensacionDialogFooter } from "../shared/compensacion-dialog-chrome";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { cierresService } from "./cierres.service";
import type { AjusteCatalogo, AjusteCompensacion, AjusteCreateValues } from "./cierres.types";

interface PopupProps {
    isOpen: boolean;
    periodId: number;
    onClose: () => void;
    onSaved: () => void;
}
const emptyForm = (periodId: number): AjusteCreateValues => ({
    periodId,
    collaboratorId: 0,
    conceptId: 0,
    nature: "INGRESO",
    amount: 0,
    reason: "",
    evidenceUrl: "",
});

export const AjustePopup = (props: PopupProps & { inline?: boolean }) => <AjustePopupContent key={`${props.periodId}:${props.isOpen}`} {...props} />;

const AjustePopupContent = ({ isOpen, periodId, onClose, onSaved, inline = false }: PopupProps & { inline?: boolean }) => {
    const notify = useAlert();
    const requestKey = useRef<string | null>(null);
    if (!requestKey.current) requestKey.current = crypto.randomUUID();
    const saveLock = useRef(false);
    const mounted = useRef(false);
    const [catalogError, setCatalogError] = useState("");
    const [catalogRetry, setCatalogRetry] = useState(0);
    useEffect(() => {
        mounted.current = true;
        return () => {
            mounted.current = false;
        };
    }, []);
    const [catalog, setCatalog] = useState<AjusteCatalogo>({ colaboradores: [], conceptos: [] });
    const [form, setForm] = useState<AjusteCreateValues>(() => emptyForm(periodId));
    const [isLoading, setIsLoading] = useState(true);
    const [isSaving, setIsSaving] = useState(false);
    const setValue = <K extends keyof AjusteCreateValues>(key: K, value: AjusteCreateValues[K]) => setForm((current) => ({ ...current, [key]: value }));

    useEffect(() => {
        if (!isOpen || !periodId) return;
        let active = true;
        setCatalog({ colaboradores: [], conceptos: [] });
        setCatalogError("");
        setIsLoading(true);
        cierresService
            .getAdjustmentCatalog(periodId)
            .then((result) => {
                if (active) setCatalog(result);
            })
            .catch((error) => {
                if (active) setCatalogError(error instanceof Error ? error.message : "No fue posible cargar el catálogo");
            })
            .finally(() => {
                if (active) setIsLoading(false);
            });
        return () => {
            active = false;
        };
    }, [notify, isOpen, periodId, catalogRetry]);

    const selectConcept = (id: number) => {
        const concept = catalog.conceptos.find((item) => item.id === id);
        setForm((current) => ({ ...current, conceptId: id, nature: concept?.naturaleza ?? current.nature }));
    };
    const save = async () => {
        if (saveLock.current || isLoading || catalogError || !isOpen || !periodId) return;
        const problemasDeCampos1: string[] = [];
        if (!form.collaboratorId || !form.conceptId || !Number.isFinite(form.amount) || form.amount <= 0)
            problemasDeCampos1.push("Colaborador, concepto y monto son obligatorios.");
        if (form.reason.trim().length < 10) problemasDeCampos1.push("El motivo debe tener al menos 10 caracteres.");
        if (problemasDeCampos1.length) return notify("validation", oracionValidacion(problemasDeCampos1));
        saveLock.current = true;
        setIsSaving(true);
        try {
            await cierresService.createAdjustment({ ...form, requestKey: requestKey.current! });
            if (!mounted.current) return;
            requestKey.current = crypto.randomUUID();
            setForm(emptyForm(periodId));
            notify("success", "Ajuste enviado a revisión.");
            onSaved();
        } catch (error) {
            if (!mounted.current) return;
            notify("error", error instanceof Error ? error.message : "No fue posible registrar el ajuste");
        } finally {
            saveLock.current = false;
            if (mounted.current) setIsSaving(false);
        }
    };

    return (
        <AnimatePresence>
            {isOpen && (
                <CompensacionSurface title="Ajuste de compensación" onClose={onClose} busy={isSaving} inline={inline}>
                    <motion.div
                        initial={{ opacity: 0, scale: 0.97, y: 10 }}
                        animate={{ opacity: 1, scale: 1, y: 0 }}
                        exit={{ opacity: 0, scale: 0.97, y: 10 }}
                        transition={{ duration: 0.18 }}
                        className={
                            inline
                                ? "flex w-full flex-col overflow-hidden rounded-xl border border-secondary bg-primary"
                                : "relative z-10 flex max-h-[92vh] w-full max-w-2xl flex-col overflow-hidden rounded-xl bg-primary shadow-xl"
                        }
                    >
                        <CompensacionDialogHeader title={<>Nuevo Ajuste Posterior</>} onClose={inline ? undefined : onClose} busy={isSaving} inline={inline}>
                            <div>
                                <p className="mt-1 text-sm text-tertiary">El ajuste será revisado antes de incorporarse a la liquidación.</p>
                            </div>
                        </CompensacionDialogHeader>
                        <div className="flex-1 space-y-4 overflow-y-auto p-6">
                            {isLoading ? (
                                <p role="status" className="text-xs text-tertiary">
                                    Cargando catálogo…
                                </p>
                            ) : catalogError ? (
                                <div className="space-y-3">
                                    <AlertMessage tone="error">{catalogError}</AlertMessage>
                                    <Button size="sm" color="primary" iconLeading={RefreshCw01} onClick={() => setCatalogRetry((value) => value + 1)}>
                                        Reintentar Catálogo
                                    </Button>
                                </div>
                            ) : (
                                <div className="grid gap-4 sm:grid-cols-2">
                                    <Select
                                        label="Colaborador"
                                        isDisabled={isSaving}
                                        size="sm"
                                        isRequired
                                        items={catalog.colaboradores.map((item) => ({
                                            id: item.id,
                                            label: `${item.nombre} · ${item.documento} · ${item.sucursal}`,
                                        }))}
                                        selectedKey={form.collaboratorId}
                                        onSelectionChange={(key) => setValue("collaboratorId", key ? Number(key) : 0)}
                                    >
                                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                    </Select>
                                    <Select
                                        label="Concepto"
                                        isDisabled={isSaving}
                                        size="sm"
                                        isRequired
                                        items={catalog.conceptos.map((item) => ({
                                            id: item.id,
                                            label: `${item.nombre} · ${item.naturaleza === "INGRESO" ? "Ingreso" : "Descuento"}`,
                                        }))}
                                        selectedKey={form.conceptId}
                                        onSelectionChange={(key) => selectConcept(key ? Number(key) : 0)}
                                    >
                                        {(item) => <Select.Item id={item.id}>{item.label}</Select.Item>}
                                    </Select>
                                    <Input label="Naturaleza" size="sm" value={form.nature === "INGRESO" ? "Ingreso" : "Descuento"} isDisabled />
                                    <Input
                                        label="Monto"
                                        isDisabled={isSaving}
                                        size="sm"
                                        type="number"
                                        isRequired
                                        value={form.amount ? String(form.amount) : ""}
                                        onChange={(value) => setValue("amount", Number(value))}
                                    />
                                    <div className="sm:col-span-2">
                                        <Input
                                            label="Enlace de sustento"
                                            isDisabled={isSaving}
                                            size="sm"
                                            type="url"
                                            value={form.evidenceUrl}
                                            onChange={(value) => setValue("evidenceUrl", value)}
                                            placeholder="https://..."
                                        />
                                    </div>
                                </div>
                            )}
                            <TextArea
                                label="Motivo"
                                isDisabled={isSaving}
                                size="sm"
                                rows={4}
                                isRequired
                                hint="Mínimo 10 caracteres."
                                value={form.reason}
                                onChange={(value) => setValue("reason", value)}
                                placeholder="Explica el origen del ajuste y por qué debe aplicarse en este período"
                            />
                        </div>
                        <div className="flex justify-end gap-3 border-t border-secondary px-6 py-4">
                            {
                                <Button
                                    size="sm"
                                    color="secondary"
                                    iconLeading={XClose}
                                    isDisabled={isSaving}
                                    onClick={() => {
                                        if (inline) {
                                            setForm(emptyForm(periodId));
                                            requestKey.current = crypto.randomUUID();
                                        } else onClose();
                                    }}
                                >
                                    Cancelar
                                </Button>
                            }
                            <Button
                                size="sm"
                                color="primary"
                                iconLeading={Save01}
                                isLoading={isSaving}
                                isDisabled={isLoading || isSaving || Boolean(catalogError)}
                                onClick={() => void save()}
                            >
                                Guardar
                            </Button>
                        </div>
                    </motion.div>
                </CompensacionSurface>
            )}
        </AnimatePresence>
    );
};

interface ActionProps {
    item: AjusteCompensacion | null;
    action: "APROBAR" | "RECHAZAR" | "ANULAR" | null;
    onClose: () => void;
    onSaved: () => void;
}
export const AjusteActionModal = (props: ActionProps) => <AjusteActionContent key={`${props.item?.id ?? "closed"}:${props.action}`} {...props} />;

const AjusteActionContent = ({ item, action, onClose, onSaved }: ActionProps) => {
    const lock = useRef(false);
    const mounted = useRef(false);
    useEffect(() => {
        mounted.current = true;
        return () => {
            mounted.current = false;
        };
    }, []);
    const notify = useAlert();
    const [comment, setComment] = useState("");
    const [isSaving, setIsSaving] = useState(false);
    useEffect(() => {
        setComment("");
    }, [item, action]);
    const execute = async () => {
        if (!item || !action || lock.current) return;
        if (comment.trim().length < 10) return notify("validation", "El motivo debe tener al menos 10 caracteres.");
        lock.current = true;
        setIsSaving(true);
        try {
            if (action === "ANULAR") await cierresService.annulAdjustment(item.id, comment);
            else await cierresService.decideAdjustment(item.id, action === "APROBAR" ? "APROBADO" : "RECHAZADO", comment);
            if (!mounted.current) return;
            notify("success", `Ajuste ${action === "APROBAR" ? "aprobado" : action === "RECHAZAR" ? "rechazado" : "anulado"}`);
            onSaved();
        } catch (error) {
            if (!mounted.current) return;
            notify("error", error instanceof Error ? error.message : "No fue posible procesar el ajuste");
        } finally {
            lock.current = false;
            if (mounted.current) setIsSaving(false);
        }
    };
    return (
        <AnimatePresence>
            {item && action && (
                <CompensacionSurface title="Ajuste de compensación" onClose={onClose} busy={isSaving}>
                    <motion.div
                        initial={{ opacity: 0, scale: 0.97 }}
                        animate={{ opacity: 1, scale: 1 }}
                        exit={{ opacity: 0, scale: 0.97 }}
                        transition={{ duration: 0.18 }}
                        className="relative z-10 w-full max-w-lg rounded-xl bg-primary shadow-xl"
                    >
                        <CompensacionDialogHeader
                            title={
                                <>
                                    {action === "APROBAR" ? "Aprobar" : action === "RECHAZAR" ? "Rechazar" : "Anular"}ajuste #{item.id}
                                </>
                            }
                            onClose={onClose}
                            busy={isSaving}
                        >
                            <div>
                                <p className="mt-1 text-sm text-tertiary">
                                    {item.colaboradorNombre} · {item.conceptoNombre}
                                </p>
                            </div>
                        </CompensacionDialogHeader>
                        <div className="p-6">
                            <TextArea
                                label="Motivo"
                                isRequired
                                isDisabled={isSaving}
                                hint="Mínimo 10 caracteres."
                                size="sm"
                                rows={4}
                                value={comment}
                                onChange={setComment}
                            />
                        </div>
                        <CompensacionDialogFooter>
                            <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={isSaving} onClick={onClose}>
                                Cancelar
                            </Button>
                            <Button
                                size="sm"
                                color={action === "APROBAR" ? "primary" : "secondary-destructive"}
                                iconLeading={action === "APROBAR" ? Check : XClose}
                                isLoading={isSaving}
                                onClick={() => void execute()}
                            >
                                {action === "APROBAR" ? "Aprobar" : action === "RECHAZAR" ? "Rechazar" : "Anular"}
                            </Button>
                        </CompensacionDialogFooter>
                    </motion.div>
                </CompensacionSurface>
            )}
        </AnimatePresence>
    );
};
