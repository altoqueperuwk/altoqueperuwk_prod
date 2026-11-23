import { useEffect, useRef, useState } from "react";
import { Copy01, Download01, Eye, RefreshCw01, XClose } from "@untitledui/icons";
import QRCodeStyling from "qr-code-styling";
import { Button as AriaButton } from "react-aria-components";
import { Dialog, Modal, ModalOverlay } from "@/components/application/modals/modal";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { AlertMessage, useAlert } from "@/components/shared/alert-center";
import { type CalificacionPropia, calificacionPublicaService, calificacionUrl } from "@/features/compensaciones/evidencias/calificacion-publica.service";
import { CompensacionPanel } from "@/features/compensaciones/shared/compensacion-panel";

const errorMessage = (cause: unknown) => (cause && typeof cause === "object" && "message" in cause ? String(cause.message) : "No se pudo cargar tu enlace");

export const MiEnlaceQrPanel = ({ alerts = false }: { alerts?: boolean } = {}) => {
    const notify = useAlert();
    const [link, setLink] = useState<CalificacionPropia | null>(null);
    const [busy, setBusy] = useState(true);
    const [error, setError] = useState("");
    const [confirm, setConfirm] = useState(false);
    const [retry, setRetry] = useState(0);
    const [previewOpen, setPreviewOpen] = useState(false);
    const previewRef = useRef<HTMLDivElement>(null);
    const ref = useRef<HTMLSpanElement>(null);
    const qr = useRef<QRCodeStyling | null>(null);
    const generationLock = useRef(false);
    const origin = import.meta.env.VITE_CALIFICACIONES_PUBLIC_ORIGIN || window.location.origin;
    const [url, setUrl] = useState("");
    useEffect(() => {
        let cancelled = false;
        setBusy(true);
        setError("");
        const load = async () => {
            calificacionUrl("0".repeat(64), origin);
            const value = await calificacionPublicaService.propia();
            if (!cancelled) {
                setLink(value);
                setUrl(calificacionUrl(value.token, origin));
            }
        };
        load()
            .catch((cause) => {
                if (!cancelled) setError(errorMessage(cause));
            })
            .finally(() => {
                if (!cancelled) setBusy(false);
            });
        return () => {
            cancelled = true;
        };
    }, [origin, retry]);
    useEffect(() => {
        if (!url || !ref.current) return;
        const element = ref.current;
        qr.current = new QRCodeStyling({ width: 144, height: 144, margin: 6, dotsOptions: { type: "square", roundSize: false }, data: url, type: "svg" });
        qr.current.append(element);
        return () => {
            element.replaceChildren();
            qr.current = null;
        };
    }, [url]);
    useEffect(() => {
        if (!previewOpen || !url || !previewRef.current) return;
        const element = previewRef.current;
        const preview = new QRCodeStyling({ width: 360, height: 360, margin: 15, dotsOptions: { type: "square", roundSize: false }, data: url, type: "svg" });
        preview.append(element);
        return () => {
            element.replaceChildren();
        };
    }, [previewOpen, url]);
    const regenerate = async () => {
        if (generationLock.current) return;
        generationLock.current = true;
        setBusy(true);
        try {
            calificacionUrl("0".repeat(64), origin);
            const value = await calificacionPublicaService.propia(true);
            setLink(value);
            setUrl(calificacionUrl(value.token, origin));
            setConfirm(false);
            notify("success", "Nuevo enlace y QR disponibles. El anterior ya no funciona.");
        } catch (cause) {
            notify("error", errorMessage(cause));
        } finally {
            generationLock.current = false;
            setBusy(false);
        }
    };
    return (
        <>
            <CompensacionPanel title="Mi Enlace y QR">
                {busy && !link && (
                    <p role="status" className="text-sm text-tertiary">
                        Preparando tu enlace y QR…
                    </p>
                )}
                {link && (
                    <>
                        <div className="flex min-w-0 flex-col items-center gap-3">
                            <div className="flex w-full min-w-0 flex-col items-center gap-1 rounded-xl border border-secondary bg-secondary p-2">
                                <AriaButton
                                    aria-label="Ampliar QR"
                                    isDisabled={busy}
                                    onPress={() => setPreviewOpen(true)}
                                    className="shrink-0 cursor-pointer rounded-lg outline-focus-ring focus-visible:outline-2 focus-visible:outline-offset-2 disabled:cursor-not-allowed"
                                >
                                    <span ref={ref} className="block size-36 overflow-hidden rounded-lg" />
                                </AriaButton>
                                <div className="flex justify-center gap-1.5">
                                    <ButtonUtility
                                        size="xs"
                                        color="tertiary"
                                        icon={Eye}
                                        tooltip="Ampliar QR"
                                        isDisabled={busy}
                                        onClick={() => setPreviewOpen(true)}
                                    />
                                    <ButtonUtility
                                        size="xs"
                                        color="tertiary"
                                        icon={Copy01}
                                        tooltip="Copiar QR"
                                        isDisabled={busy}
                                        onClick={async () => {
                                            try {
                                                if (!navigator.clipboard?.write || typeof ClipboardItem === "undefined")
                                                    throw new Error("Copia de imágenes no disponible");
                                                const image = await qr.current?.getRawData("png");
                                                if (!(image instanceof Blob)) throw new Error("QR no disponible");
                                                await navigator.clipboard.write([new ClipboardItem({ "image/png": image })]);
                                                notify("success", "QR copiado");
                                            } catch {
                                                notify("error", "Este navegador no pudo copiar la imagen. Usa Descargar QR.");
                                            }
                                        }}
                                    />
                                    <ButtonUtility
                                        size="xs"
                                        color="tertiary"
                                        icon={Download01}
                                        tooltip="Descargar QR"
                                        isDisabled={busy}
                                        onClick={async () => {
                                            try {
                                                if (!qr.current) throw new Error("QR no disponible");
                                                await qr.current.download({ name: "mi-qr-calificacion", extension: "png" });
                                                notify("success", "QR descargado");
                                            } catch {
                                                notify("error", "No se pudo descargar el QR");
                                            }
                                        }}
                                    />
                                </div>
                            </div>
                            <div className="flex w-full min-w-0 items-center gap-1 rounded-lg border border-secondary bg-secondary p-1">
                                <a
                                    className="min-w-0 flex-1 truncate rounded px-2 py-1 text-xs text-brand-secondary outline-focus-ring focus-visible:outline-2"
                                    href={url}
                                    title={url}
                                    target="_blank"
                                    rel="noreferrer"
                                >
                                    {url}
                                </a>
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={Copy01}
                                    tooltip="Copiar enlace"
                                    className="shrink-0"
                                    isDisabled={busy}
                                    onClick={async () => {
                                        try {
                                            await navigator.clipboard.writeText(url);
                                            notify("success", "Enlace copiado");
                                        } catch {
                                            notify("error", "No se pudo copiar. Copia el enlace mostrado.");
                                        }
                                    }}
                                />
                                <ButtonUtility
                                    size="xs"
                                    color="tertiary"
                                    icon={RefreshCw01}
                                    tooltip="Renovar enlace y QR"
                                    className="shrink-0"
                                    isDisabled={busy || confirm}
                                    onClick={() => setConfirm(true)}
                                />
                            </div>
                        </div>
                        {confirm && (
                            <div className="mt-3 border-t border-secondary pt-3">
                                <div className="space-y-3">
                                    <p className="text-xs text-warning-primary">¿Regenerar? Los enlaces y QR que compartiste antes dejarán de funcionar.</p>
                                    <div className="flex flex-wrap gap-2">
                                        <Button size="sm" isLoading={busy} isDisabled={busy} onClick={regenerate}>
                                            Confirmar regeneración
                                        </Button>
                                        <Button size="sm" color="secondary" isDisabled={busy} onClick={() => setConfirm(false)}>
                                            Cancelar
                                        </Button>
                                    </div>
                                </div>
                            </div>
                        )}
                    </>
                )}
                {error && (
                    <div className="mt-3 space-y-3">
                        {alerts ? (
                            <AlertMessage tone="error">{error}</AlertMessage>
                        ) : (
                            <p role="alert" className="text-sm text-error-primary">
                                {error}
                            </p>
                        )}
                        {!link && (
                            <Button size="sm" color="secondary" isDisabled={busy} onClick={() => setRetry((value) => value + 1)}>
                                Reintentar
                            </Button>
                        )}
                    </div>
                )}
            </CompensacionPanel>
            <ModalOverlay isOpen={previewOpen} isDismissable onOpenChange={setPreviewOpen} className="items-center p-4">
                <Modal className="max-w-md">
                    <Dialog aria-label="QR de Calificación" className="relative rounded-2xl bg-primary p-6 pt-12 shadow-xl outline-hidden">
                        <ButtonUtility
                            icon={XClose}
                            tooltip="Cerrar QR"
                            color="tertiary"
                            size="xs"
                            className="absolute top-3 right-3"
                            onClick={() => setPreviewOpen(false)}
                        />
                        <div
                            ref={previewRef}
                            role="img"
                            aria-label="QR de calificación para escanear"
                            className="mx-auto aspect-square w-full max-w-90 overflow-hidden rounded-xl [&>svg]:size-full"
                        />
                    </Dialog>
                </Modal>
            </ModalOverlay>
        </>
    );
};
