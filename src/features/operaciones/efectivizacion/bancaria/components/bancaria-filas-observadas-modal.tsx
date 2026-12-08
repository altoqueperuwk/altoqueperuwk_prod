import { useState } from "react";
import { Check, ChevronDown, ChevronLeft, ChevronRight, ChevronUp, Copy01, Download01, RefreshCcw01 } from "@untitledui/icons";
import { Dialog, Modal, ModalOverlay } from "@/components/application/modals/modal";
import { Badge } from "@/components/base/badges/badges";
import { Button } from "@/components/base/buttons/button";
import { ButtonUtility } from "@/components/base/buttons/button-utility";
import { formatFechaHora } from "@/features/operaciones/conciliacion/utils/formato";
import { OperacionConfirmModal } from "@/features/operaciones/efectivizacion/shared/components/operacion-confirm-modal";
import type { FilaObservadaGuardada } from "@/features/operaciones/efectivizacion/shared/services/filas-observadas.service";
import { descargarObservadas } from "@/features/operaciones/efectivizacion/shared/utils/descarga-observadas";
import type { FilaObservada } from "@/features/operaciones/efectivizacion/shared/utils/filas-observadas";
import { useToast } from "@/providers/toast-provider";
import { cx } from "@/utils/cx";

interface BancariaFilasObservadasModalProps {
    pendientes: (FilaObservada | FilaObservadaGuardada)[];
    resueltas: FilaObservadaGuardada[];
    isOpen: boolean;
    onClose: () => void;
    onMarcar: (fila: FilaObservadaGuardada, resuelta: boolean) => Promise<void>;
}

// Mismo estilo que las acciones de las bandejas: el borde aparece al pasar el cursor.
const ACCION = "atk-row-action rounded-lg text-fg-quaternary";

/** Caracteres de la trama que se ven antes de "Mostrar todo". */
const LARGO_TRAMA = 40;

const Trama = ({ texto }: { texto: string }) => {
    const [completa, setCompleta] = useState(false);
    if (!texto) return <>—</>;

    // Recogida, los espacios de relleno se juntan para que se vea más dato; completa, va tal cual.
    const resumen = texto.replace(/\s+/g, " ");
    const esLarga = resumen.length > LARGO_TRAMA;
    const etiqueta = completa ? "Mostrar menos" : "Mostrar todo";

    return (
        <span className="flex items-start gap-1">
            <span className={cx("font-mono", completa ? "max-w-md break-all whitespace-pre-wrap" : "whitespace-pre")}>
                {completa ? texto : esLarga ? `${resumen.slice(0, LARGO_TRAMA)}…` : resumen}
            </span>
            {esLarga && (
                <ButtonUtility
                    size="xs"
                    color="tertiary"
                    className={ACCION}
                    icon={completa ? ChevronUp : ChevronDown}
                    tooltip={etiqueta}
                    aria-expanded={completa}
                    onClick={() => setCompleta(!completa)}
                />
            )}
        </span>
    );
};

const FILAS_POR_PAGINA = 15;

const estaGuardada = (fila: FilaObservada | FilaObservadaGuardada): fila is FilaObservadaGuardada => "id" in fila;

export const BancariaFilasObservadasModal = ({ pendientes, resueltas, isOpen, onClose, onMarcar }: BancariaFilasObservadasModalProps) => {
    const { addToast } = useToast();
    const [verResueltas, setVerResueltas] = useState(false);
    const [porConfirmar, setPorConfirmar] = useState<FilaObservadaGuardada | null>(null);
    const [guardando, setGuardando] = useState(false);
    const [pagina, setPagina] = useState(1);

    const filas = verResueltas ? resueltas : pendientes;
    const totalPaginas = Math.max(1, Math.ceil(filas.length / FILAS_POR_PAGINA));
    // Al resolver la última fila de una página se vuelve a la anterior.
    const paginaActual = Math.min(pagina, totalPaginas);
    const inicio = (paginaActual - 1) * FILAS_POR_PAGINA;
    const columnas = ["Archivo", "Fila", "Trama", "Posible error", ...(verResueltas ? ["Resuelta por"] : []), "Acciones"];
    // Se guardan al procesar; antes de eso (o si el archivo no sirvió) no hay qué marcar.
    const haySinGuardar = !verResueltas && pendientes.some((fila) => !estaGuardada(fila) && fila.original);

    const copiar = (texto: string) =>
        navigator.clipboard
            .writeText(texto)
            .then(() => addToast("success", "Trama copiada."))
            .catch(() => addToast("error", "No se pudo copiar la trama."));

    const marcar = async (fila: FilaObservadaGuardada, resuelta: boolean) => {
        setGuardando(true);
        try {
            await onMarcar(fila, resuelta);
            addToast("success", resuelta ? "Fila marcada como resuelta." : "La fila volvió a pendientes.");
            setPorConfirmar(null);
        } catch (error) {
            addToast("error", error instanceof Error ? error.message : "No se pudo guardar.");
        } finally {
            setGuardando(false);
        }
    };

    const cerrar = () => {
        setVerResueltas(false);
        setPagina(1);
        onClose();
    };

    return (
        <ModalOverlay isDismissable isOpen={isOpen} onOpenChange={(abierto) => !abierto && cerrar()}>
            <Modal className="max-w-5xl">
                <Dialog aria-label="Filas observadas">
                    <div className="flex max-h-[85vh] w-full flex-col overflow-hidden rounded-xl bg-primary shadow-xl ring-1 ring-secondary">
                        <div className="atk-strip px-5">
                            <h2 className="atk-strip-title">Filas observadas</h2>
                        </div>
                        <div className="flex flex-wrap items-center gap-2 px-5 pt-4">
                            <Button
                                size="sm"
                                color="secondary"
                                iconLeading={Download01}
                                className="order-last ml-auto"
                                isDisabled={!pendientes.length}
                                onClick={() => void descargarObservadas(pendientes).catch(() => addToast("error", "No se pudo generar el Excel."))}
                            >
                                Descargar pendientes
                            </Button>
                            {[
                                [false, `Pendientes (${pendientes.length})`],
                                [true, `Resueltas (${resueltas.length})`],
                            ].map(([valor, etiqueta]) => (
                                <Button
                                    key={String(etiqueta)}
                                    size="sm"
                                    color={verResueltas === valor ? "primary" : "tertiary"}
                                    aria-pressed={verResueltas === valor}
                                    onClick={() => {
                                        setVerResueltas(valor as boolean);
                                        setPagina(1);
                                    }}
                                >
                                    {etiqueta}
                                </Button>
                            ))}
                        </div>
                        {!verResueltas && (
                            <p className="px-5 pt-3 text-sm text-tertiary">
                                En rojo: no se registraron. En amarillo: se registraron con un dato dudoso, revisa la operación.
                            </p>
                        )}
                        <div className="m-5 flex min-h-0 flex-col overflow-hidden rounded-lg border border-secondary">
                            <div className="min-h-0 overflow-auto">
                                <table className="w-full text-left text-xs">
                                    <thead className="bg-secondary font-semibold text-tertiary">
                                        <tr>
                                            {columnas.map((columna) => (
                                                <th key={columna} scope="col" className="px-3 py-2 whitespace-nowrap">
                                                    {columna}
                                                </th>
                                            ))}
                                        </tr>
                                    </thead>
                                    <tbody className="text-primary [&>tr]:border-t [&>tr]:border-secondary [&>tr>td]:px-3 [&>tr>td]:py-2">
                                        {!filas.length && (
                                            <tr>
                                                <td colSpan={columnas.length} className="py-6 text-center text-tertiary">
                                                    {verResueltas ? "Aún no hay filas resueltas." : "No hay filas pendientes."}
                                                </td>
                                            </tr>
                                        )}
                                        {filas.slice(inicio, inicio + FILAS_POR_PAGINA).map((fila, index) => {
                                            const clave = estaGuardada(fila) ? fila.id : `${fila.archivo}-${fila.numero}-${inicio + index}`;
                                            const etiquetaEstado = verResueltas ? "Reabrir" : "Marcar como resuelta";

                                            return (
                                                <tr key={clave} className="align-top">
                                                    <td>
                                                        <span className="block max-w-40 truncate" title={fila.archivo}>
                                                            {fila.archivo}
                                                        </span>
                                                    </td>
                                                    <td className="font-semibold tabular-nums">{fila.numero ?? "—"}</td>
                                                    <td>
                                                        <Trama texto={fila.original} />
                                                    </td>
                                                    <td>
                                                        <Badge size="sm" color={verResueltas ? "gray" : fila.tipo === "ADVERTENCIA" ? "warning" : "error"}>
                                                            <span className="whitespace-normal">{fila.motivo}</span>
                                                        </Badge>
                                                    </td>
                                                    {verResueltas && estaGuardada(fila) && (
                                                        <td>
                                                            {fila.forma_resolucion === "AUTOMATICA" ? "Automática" : fila.resuelta_por}
                                                            <span className="block text-tertiary">{formatFechaHora(fila.fecha_resolucion)}</span>
                                                        </td>
                                                    )}
                                                    <td>
                                                        <span className="flex items-center gap-1">
                                                            {estaGuardada(fila) && (
                                                                <ButtonUtility
                                                                    size="xs"
                                                                    color="tertiary"
                                                                    className={ACCION}
                                                                    icon={verResueltas ? RefreshCcw01 : Check}
                                                                    tooltip={etiquetaEstado}
                                                                    aria-label={`${etiquetaEstado} la fila ${fila.numero ?? ""}`.trim()}
                                                                    isDisabled={guardando}
                                                                    onClick={() => (verResueltas ? void marcar(fila, false) : setPorConfirmar(fila))}
                                                                />
                                                            )}
                                                            <ButtonUtility
                                                                size="xs"
                                                                color="tertiary"
                                                                className={ACCION}
                                                                icon={Copy01}
                                                                tooltip="Copiar trama"
                                                                aria-label={`Copiar trama de la fila ${fila.numero ?? ""}`.trim()}
                                                                isDisabled={!fila.original}
                                                                onClick={() => void copiar(fila.original)}
                                                            />
                                                        </span>
                                                    </td>
                                                </tr>
                                            );
                                        })}
                                    </tbody>
                                </table>
                            </div>
                            <div className="flex shrink-0 items-center justify-center gap-3 border-t border-secondary px-4 py-2">
                                <Button
                                    aria-label="Página anterior"
                                    size="sm"
                                    color="secondary"
                                    iconLeading={ChevronLeft}
                                    isDisabled={paginaActual <= 1}
                                    onClick={() => setPagina(paginaActual - 1)}
                                />
                                <span className="text-sm text-tertiary tabular-nums">
                                    Página {paginaActual} de {totalPaginas}
                                </span>
                                <Button
                                    aria-label="Página siguiente"
                                    size="sm"
                                    color="secondary"
                                    iconLeading={ChevronRight}
                                    isDisabled={paginaActual >= totalPaginas}
                                    onClick={() => setPagina(paginaActual + 1)}
                                />
                            </div>
                        </div>
                        <div className={cx("flex flex-wrap items-center gap-3 border-t border-secondary px-5 py-3", haySinGuardar ? "justify-between" : "justify-end")}>
                            {haySinGuardar && <p className="text-xs text-tertiary">El check aparece cuando la fila queda guardada al procesar.</p>}
                            <Button size="sm" onClick={cerrar}>
                                Cerrar
                            </Button>
                        </div>
                    </div>

                    <OperacionConfirmModal
                        isOpen={porConfirmar !== null}
                        title={porConfirmar?.tipo === "ADVERTENCIA" ? "Marcar como revisada" : "Marcar como resuelta"}
                        description={
                            porConfirmar?.tipo === "ADVERTENCIA"
                                ? `¿Ya revisaste la operación de la fila ${porConfirmar.numero ?? ""}?`
                                : `¿Ya registraste la operación de la fila ${porConfirmar?.numero ?? ""}? No volverá a salir como error.`
                        }
                        isLoading={guardando}
                        onClose={() => setPorConfirmar(null)}
                        onConfirm={() => porConfirmar && void marcar(porConfirmar, true)}
                    />

                </Dialog>
            </Modal>
        </ModalOverlay>
    );
};
