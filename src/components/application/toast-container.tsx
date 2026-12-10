import { type FC } from "react";
import { createPortal } from "react-dom";
import { AlertCircle, CheckCircle, InfoCircle } from "@untitledui/icons";
import { AnimatePresence } from "motion/react";
import { ToastCard, type ToastColor, getToastViewport } from "@/components/shared/toast-card";
import { useToast } from "@/providers/toast-provider";

const TYPES: Record<"success" | "error" | "info", { title: string; color: ToastColor; icon: FC<{ className?: string }> }> = {
    success: { title: "Listo", color: "success", icon: CheckCircle },
    error: { title: "Error", color: "error", icon: AlertCircle },
    info: { title: "Aviso", color: "blue", icon: InfoCircle },
};

export function ToastContainer() {
    const { toasts, removeToast } = useToast();

    return createPortal(
        <AnimatePresence>
            {toasts.map((toast) => {
                const config = TYPES[toast.type];
                return (
                    <ToastCard
                        key={toast.id}
                        role={toast.type === "error" ? "alert" : "status"}
                        color={config.color}
                        icon={config.icon}
                        title={config.title}
                        message={toast.message}
                        onClose={() => removeToast(toast.id)}
                    />
                );
            })}
        </AnimatePresence>,
        getToastViewport(),
    );
}
