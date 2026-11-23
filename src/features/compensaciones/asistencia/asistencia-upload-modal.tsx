import { useEffect, useState } from "react";
import { CheckCircle, File05, Save01, UploadCloud02, XClose } from "@untitledui/icons";
import { AnimatePresence, motion } from "motion/react";
import { FileUpload, getReadableFileSize } from "@/components/application/file-upload/file-upload-base";
import { Button } from "@/components/base/buttons/button";
import { useAlert } from "@/components/shared/alert-center";
import { CompensacionEstado } from "@/features/compensaciones/shared/compensacion-estado";
import { CompensacionDialogHeader } from "../shared/compensacion-dialog-chrome";
import { CompensacionSurface } from "../shared/compensacion-surface";
import { parseAsistenciaExcel } from "./asistencia-excel-parser";
import { asistenciaService } from "./asistencia.service";
import type { AsistenciaValidationResult } from "./asistencia.types";

interface AsistenciaUploadModalProps {
    inline?: boolean;
    isOpen: boolean;
    onClose: () => void;
    onConfirmed: () => void;
}

export const AsistenciaUploadModal = ({ isOpen, onClose, onConfirmed, inline = false }: AsistenciaUploadModalProps) => {
    const notify = useAlert();
    const [file, setFile] = useState<File | null>(null);
    const [validation, setValidation] = useState<AsistenciaValidationResult | null>(null);
    const [isProcessing, setIsProcessing] = useState(false);
    const [isConfirming, setIsConfirming] = useState(false);
    const [sourceRows, setSourceRows] = useState<Record<number, number>>({});
    const [fileSummary, setFileSummary] = useState("");

    useEffect(() => {
        if (!isOpen) {
            setFile(null);
            setValidation(null);
            setSourceRows({});
            setFileSummary("");
            setIsProcessing(false);
            setIsConfirming(false);
        }
    }, [isOpen]);

    const processFile = async (selected: File) => {
        if (!/\.(xlsx|xls|csv)$/i.test(selected.name)) return notify("validation", "Selecciona un archivo XLSX, XLS o CSV.");
        setFile(selected);
        setValidation(null);
        setSourceRows({});
        setFileSummary("");
        setIsProcessing(true);
        try {
            const parsed = await parseAsistenciaExcel(selected);
            const source = Object.fromEntries(parsed.rows.map((row) => [row.numero_fila, Number(row.datos_origen.fila_excel ?? row.numero_fila)]));
            setSourceRows(source);
            setFileSummary(
                `${new Set(Object.values(source)).size} filas de origen · ${parsed.rows.length} marcaciones leídas · ${parsed.rows.every((row) => row.documento) ? "Identificación por DNI/documento" : "Identificación por código o documento"}`,
            );
            const load = await asistenciaService.registerCarga(selected, parsed.hash, parsed.sheetName);
            const idCarga = Number(load.id);
            const state = String(load.estado_carga ?? "");

            if (state === "CONFIRMADA") {
                notify("success", "Este archivo ya fue confirmado anteriormente.");
                onConfirmed();
                return;
            }
            if (state === "VALIDADA") {
                const existing = (await asistenciaService.getCargas()).find((item) => item.id === idCarga);
                if (!existing) throw new Error("No se pudo recuperar la validación existente");
                setValidation({
                    idCarga,
                    estadoCarga: existing.estadoCarga,
                    fechaDesde: existing.fechaDesde,
                    fechaHasta: existing.fechaHasta,
                    totalFilas: existing.totalFilas,
                    totalValidas: existing.totalValidas,
                    totalInvalidas: existing.totalInvalidas,
                    totalDuplicadas: existing.totalDuplicadas,
                    errores: [],
                });
                return;
            }
            setValidation(await asistenciaService.validateCarga(idCarga, parsed.rows));
        } catch (error) {
            notify("error", error && typeof error === "object" && "message" in error ? String(error.message) : "No fue posible procesar el archivo");
        } finally {
            setIsProcessing(false);
        }
    };

    const confirm = async () => {
        if (!validation) return;
        setIsConfirming(true);
        try {
            await asistenciaService.confirmCarga(validation.idCarga);
            notify("success", "Archivo confirmado y jornadas consolidadas.");
            onConfirmed();
        } catch (error) {
            notify("error", error instanceof Error ? error.message : "No fue posible confirmar la carga");
        } finally {
            setIsConfirming(false);
        }
    };

    return (
        <AnimatePresence>
            {isOpen && (
                <CompensacionSurface title="Importar asistencia" onClose={onClose} busy={isProcessing || isConfirming} inline={inline}>
                    <motion.div
                        initial={{ opacity: 0, scale: 0.97 }}
                        animate={{ opacity: 1, scale: 1 }}
                        exit={{ opacity: 0, scale: 0.97 }}
                        transition={{ duration: 0.18 }}
                        className={
                            inline
                                ? "w-full min-w-0 overflow-hidden rounded-2xl border border-secondary bg-primary shadow-xs"
                                : "relative z-10 w-full max-w-2xl rounded-xl bg-primary p-6 shadow-xl"
                        }
                    >
                        <CompensacionDialogHeader
                            title={<>Importar Asistencia</>}
                            onClose={inline ? undefined : onClose}
                            busy={isProcessing || isConfirming}
                            inline={inline}
                        />

                        <div className={inline ? "bg-primary p-4" : "mt-6"}>
                            <div>
                                {fileSummary && <p className="mb-3 text-xs text-secondary">{fileSummary}</p>}
                                {!file ? (
                                    <FileUpload.DropZone
                                        labels={{ upload: "Elegir archivo", attach: "", drag: "o arrástralo aquí" }}
                                        accept=".xlsx,.xls,.csv"
                                        allowsMultiple={false}
                                        maxSize={20 * 1024 * 1024}
                                        hint="XLSX, XLS o CSV hasta 20 MB"
                                        onDropFiles={(files) => files[0] && void processFile(files[0])}
                                        onDropUnacceptedFiles={() => notify("validation", "Formato de archivo no compatible.")}
                                        onSizeLimitExceed={() => notify("validation", "El archivo supera los 20 MB.")}
                                    />
                                ) : (
                                    <div className="flex items-center gap-3 rounded-xl border border-secondary p-4">
                                        <span className="flex size-10 items-center justify-center rounded-lg bg-secondary text-fg-quaternary">
                                            <File05 className="size-5" />
                                        </span>
                                        <div className="min-w-0 flex-1">
                                            <p className="truncate text-sm font-medium text-primary">{file.name}</p>
                                            <p className="mt-0.5 text-xs text-tertiary">{getReadableFileSize(file.size)}</p>
                                        </div>
                                        {validation && <CompensacionEstado dominio="importacion" valor={"VALIDADA"} />}
                                    </div>
                                )}

                                {isProcessing && (
                                    <div className="mt-5 rounded-xl bg-secondary p-5 text-center">
                                        <UploadCloud02 className="mx-auto size-6 animate-pulse text-brand-secondary" />
                                        <p className="mt-2 text-sm font-medium text-primary">Leyendo y validando marcaciones...</p>
                                        <p className="mt-1 text-xs text-tertiary">El archivo todavía no afecta las jornadas consolidadas.</p>
                                    </div>
                                )}

                                {validation && (
                                    <div className="mt-5 space-y-4">
                                        <div className="grid gap-3 sm:grid-cols-4">
                                            <div className="rounded-lg bg-secondary p-3">
                                                <p className="text-xs text-tertiary">Marcaciones</p>
                                                <p className="mt-1 text-lg font-semibold text-primary">{validation.totalFilas}</p>
                                            </div>
                                            <div className="rounded-lg bg-success-secondary p-3">
                                                <p className="text-xs text-success-primary">Válidas</p>
                                                <p className="mt-1 text-lg font-semibold text-success-primary">{validation.totalValidas}</p>
                                            </div>
                                            <div className="rounded-lg bg-error-primary p-3">
                                                <p className="text-xs text-error-primary">Inválidas</p>
                                                <p className="mt-1 text-lg font-semibold text-error-primary">{validation.totalInvalidas}</p>
                                            </div>
                                            <div className="rounded-lg bg-warning-primary p-3">
                                                <p className="text-xs text-warning-primary">Duplicadas</p>
                                                <p className="mt-1 text-lg font-semibold text-warning-primary">{validation.totalDuplicadas}</p>
                                            </div>
                                        </div>
                                        {validation.errores.length > 0 && (
                                            <div className="max-h-44 overflow-y-auto rounded-lg border border-secondary">
                                                <div className="border-b border-secondary bg-secondary px-3 py-2 text-xs font-semibold text-tertiary">
                                                    Primeros errores detectados
                                                </div>
                                                {validation.errores.slice(0, 20).map((error, index) => (
                                                    <div
                                                        key={`${error.numero_fila}-${index}`}
                                                        className="flex gap-3 border-b border-secondary px-3 py-2 text-xs last:border-b-0"
                                                    >
                                                        <span className="shrink-0 font-medium text-primary">
                                                            Fila {sourceRows[error.numero_fila] ?? error.numero_fila}
                                                        </span>
                                                        <span className="text-error-primary">{error.mensaje}</span>
                                                    </div>
                                                ))}
                                            </div>
                                        )}
                                        <div className="flex items-start gap-3 rounded-lg bg-secondary p-3">
                                            <CheckCircle className="mt-0.5 size-5 shrink-0 text-brand-secondary" />
                                            <p className="text-xs text-tertiary">
                                                Al confirmar se consolidarán únicamente las marcaciones válidas. Las filas inválidas y duplicadas permanecerán
                                                como evidencia de la carga.
                                            </p>
                                        </div>
                                    </div>
                                )}
                            </div>

                            <div className="mt-4 flex flex-wrap justify-end gap-3">
                                <div>
                                    {file && !isProcessing && !validation && (
                                        <Button size="sm" color="secondary" onClick={() => setFile(null)}>
                                            Elegir otro archivo
                                        </Button>
                                    )}
                                </div>
                                <div className="flex gap-3">
                                    <Button size="sm" color="secondary" iconLeading={XClose} isDisabled={isProcessing || isConfirming} onClick={onClose}>
                                        {inline ? "Limpiar archivo" : "Cancelar"}
                                    </Button>
                                    <Button
                                        size="sm"
                                        color="primary"
                                        iconLeading={Save01}
                                        isDisabled={!validation || validation.totalValidas === 0}
                                        isLoading={isConfirming}
                                        onClick={() => void confirm()}
                                    >
                                        Confirmar carga
                                    </Button>
                                </div>
                            </div>
                        </div>
                    </motion.div>
                </CompensacionSurface>
            )}
        </AnimatePresence>
    );
};
