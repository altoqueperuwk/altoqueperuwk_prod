import { type FC, useEffect, useRef } from "react";
import { createPortal } from "react-dom";
import { AlertCircle, AlertTriangle, CheckCircle, InfoCircle, Lightbulb02 } from "@untitledui/icons";
import { AnimatePresence } from "motion/react";
import { ToastCard, type ToastColor, getToastViewport } from "./toast-card";

export type AlertTone = "error" | "validation" | "notice" | "success" | "info";

const TONES: Record<AlertTone, { title: string; icon: FC<{ className?: string }>; color: ToastColor; duration: number; role: "alert" | "status" }> = {
    error: { title: "Error", icon: AlertCircle, color: "error", duration: 8000, role: "alert" },
    validation: { title: "Revisa los datos", icon: AlertTriangle, color: "warning", duration: 8000, role: "alert" },
    notice: { title: "Aviso", icon: InfoCircle, color: "blue", duration: 6000, role: "status" },
    success: { title: "Listo", icon: CheckCircle, color: "success", duration: 3000, role: "status" },
    info: { title: "Dato", icon: Lightbulb02, color: "gray", duration: 5000, role: "status" },
};

/**
 * Aviso arriba a la derecha: icono destacado, título del tipo y mensaje debajo. Cada tipo trae su título, icono, color y
 * duración de autocierre; `duration` solo se pasa si el aviso necesita otro valor.
 */
export const ValidationAlert = ({
    items,
    onClose,
    duration,
    tone = "validation",
    open = items.length > 0,
}: {
    items: string[];
    onClose: () => void;
    duration?: number;
    tone?: AlertTone;
    /** Por defecto se muestra cuando hay elementos; úsalo para avisos que solo llevan título. */
    open?: boolean;
}) => {
    const config = TONES[tone];
    const message =
        items.length <= 1
            ? (items[0] ?? "")
            : `${items
                  .map((item) => item.trim().replace(/[.;]+$/, ""))
                  .filter(Boolean)
                  .join(", ")}.`;
    const ms = duration ?? config.duration;
    const closeRef = useRef(onClose);
    useEffect(() => {
        closeRef.current = onClose;
    }, [onClose]);
    useEffect(() => {
        if (!open) return;
        const timer = setTimeout(() => closeRef.current(), ms);
        return () => clearTimeout(timer);
    }, [open, items.join("|"), ms]);

    if (typeof document === "undefined") return null;
    return createPortal(
        <AnimatePresence>
            {open && (
                <ToastCard
                    key="validation-alert"
                    role={config.role}
                    color={config.color}
                    icon={config.icon}
                    title={config.title}
                    message={message}
                    onClose={onClose}
                />
            )}
        </AnimatePresence>,
        getToastViewport(),
    );
};
