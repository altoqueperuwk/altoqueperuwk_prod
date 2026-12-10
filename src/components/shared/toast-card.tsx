import { type FC, type ReactNode } from "react";
import { XClose } from "@untitledui/icons";
import { motion } from "motion/react";
import { cx } from "@/utils/cx";

export type ToastColor = "success" | "error" | "warning" | "blue" | "gray";

/** Icono destacado: círculo claro con halo. La tarjeta es oscura en ambos modos, así que no cambia con el tema. */
const COLORS: Record<ToastColor, string> = {
    success: "bg-[#dcfae6] text-[#067647] ring-[#dcfae6]/20",
    error: "bg-[#fee4e2] text-[#d92d20] ring-[#fee4e2]/20",
    warning: "bg-[#fef0c7] text-[#b54708] ring-[#fef0c7]/20",
    blue: "bg-[#dbeafe] text-[#1d4ed8] ring-[#dbeafe]/20",
    gray: "bg-[#e9edf5] text-[#475467] ring-[#e9edf5]/20",
};

const VIEWPORT_ID = "atk-toast-viewport";

/** Pila única arriba a la derecha: todos los avisos del sistema salen aquí y no se superponen. */
export const getToastViewport = () => {
    let viewport = document.getElementById(VIEWPORT_ID);
    if (!viewport) {
        viewport = document.createElement("div");
        viewport.id = VIEWPORT_ID;
        viewport.className = "pointer-events-none fixed top-4 right-4 z-[9999] flex max-w-[calc(100vw-2rem)] flex-col items-end gap-3";
        // Mantiene el aviso utilizable cuando hay una ventana emergente abierta.
        viewport.setAttribute("data-react-aria-top-layer", "true");
        document.body.appendChild(viewport);
    }
    return viewport;
};

export const ToastCard = ({
    color,
    icon: Icon,
    title,
    message,
    role,
    onClose,
}: {
    color: ToastColor;
    icon: FC<{ className?: string }>;
    title: string;
    message?: ReactNode;
    role: "alert" | "status";
    onClose: () => void;
}) => (
    <motion.div
        role={role}
        initial={{ opacity: 0, x: 48 }}
        animate={{ opacity: 1, x: 0 }}
        exit={{ opacity: 0, x: 48 }}
        transition={{ duration: 0.2, ease: "easeOut" }}
        className="atk-toast pointer-events-auto flex w-84 max-w-full items-start gap-2.5 rounded-lg p-2.5"
    >
        <span aria-hidden="true" className={cx("m-0.5 flex size-6 shrink-0 items-center justify-center rounded-full ring-2", COLORS[color])}>
            <Icon className="size-3.5" />
        </span>
        <div className="flex min-w-0 flex-1 flex-col">
            <p className="text-xs/4.5 font-semibold text-white">{title}</p>
            {message && <p className="text-xs/4.5 break-words text-white/80">{message}</p>}
        </div>
        <button
            type="button"
            aria-label="Cerrar aviso"
            onClick={onClose}
            className="-mt-0.5 -mr-0.5 flex size-6 shrink-0 cursor-pointer items-center justify-center rounded-md text-white/65 transition duration-100 ease-linear hover:bg-white/10 hover:text-white"
        >
            <XClose aria-hidden="true" className="size-4" />
        </button>
    </motion.div>
);
