import { type FC, type ReactNode, useState } from "react";
import { AlertTriangle, Check, CheckCircle, Copy01, Download01, Eye, File06, FileSearch02, SearchLg, SlashCircle01, XCircle } from "@untitledui/icons";
import { Dialog, Modal, ModalOverlay } from "@/components/application/modals/modal";
import { Badge } from "@/components/base/badges/badges";
import { Button } from "@/components/base/buttons/button";
import { Input } from "@/components/base/input/input";
import { formatMoney } from "@/features/operaciones/efectivizacion/shared/utils/money";
import { useToast } from "@/providers/toast-provider";
import { cx } from "@/utils/cx";
import type { Conciliacion, FilaConciliada, OperacionSistema, ResultadoFila } from "../services/conciliacion.service";
import { descargarFaltantes, filasFaltantes } from "../utils/descarga-no-encontradas";
import { formatDia, formatDni, formatFechaHora } from "../utils/formato";
import type { ControlCabecera } from "../utils/lectura-conciliacion";

const resultados: Record<ResultadoFila, { etiqueta: string; color: "success" | "warning" | "error" | "gray"; borde: string }> = {
    VALIDADA: { etiqueta: "Registrado", color: "success", borde: "border-l-transparent" },
    REVISAR: { etiqueta: "Observado", color: "warning", borde: "border-l-fg-warning-primary" },
    NO_ENCONTRADA: { etiqueta: "No registrado", color: "error", borde: "border-l-fg-error-primary" },
    NO_LEIDA: { etiqueta: "Error de lectura", color: "gray", borde: "border-l-fg-quaternary" },
};

const coloresFlujo: Record<string, "brand" | "blue" | "orange" | "gray"> = { Efectivizacion: "brand", POS: "blue", Derivado: "orange" };

const columnasArchivo = [
    "Flujo",
    "Cod. Op.",
    "DNI",
    "Monto Depósito",
    "Fecha Depósito",
    "Estado Op.",
    "Nombre Archivo",
    "Fila Archivo",
    "Trama Archivo",
    "Fecha Conciliación",
    "Estado Conciliación",
    "Acciones",
];

const indicadores: {
    id: ResultadoFila | null;
    etiqueta: string;
    campo: keyof Conciliacion["resumen"];
    icono: FC<{ className?: string }>;
    tono: string;
}[] = [
    { id: null, etiqueta: "Filas del archivo", campo: "total", icono: File06, tono: "text-fg-tertiary" },
    { id: "VALIDADA", etiqueta: "Registrados", campo: "validadas", icono: CheckCircle, tono: "text-fg-success-primary" },
    { id: "REVISAR", etiqueta: "Observados", campo: "revisar", icono: AlertTriangle, tono: "text-fg-warning-primary" },
    {
        id: "NO_ENCONTRADA",
        etiqueta: "No registrados",
        campo: "no_encontradas",
        icono: XCircle,
        tono: "text-fg-error-primary",
    },
    { id: "NO_LEIDA", etiqueta: "Error de lectura", campo: "no_leidas", icono: SlashCircle01, tono: "text-fg-quaternary" },
];

/** El porqué del estado. Una eliminada cuenta como registrada, pero se avisa. */
const detalle = (fila: FilaConciliada) => fila.motivo ?? (fila.resultado === "VALIDADA" && fila.operacion?.eliminada ? "Eliminada en el sistema" : null);

const Flujo = ({ flujo }: { flujo?: string }) =>
    flujo ? (
        <Badge size="sm" color={coloresFlujo[flujo] ?? "gray"}>
            {flujo}
        </Badge>
    ) : (
        <span className="text-tertiary">—</span>
    );

const Estado = ({ operacion }: { operacion: Pick<OperacionSistema, "estado" | "eliminada" | "directo_caja"> | null }) =>
    operacion ? (
        <span className="flex flex-col items-start gap-1">
            <Badge size="sm" color={operacion.eliminada ? "error" : "gray"}>
                {operacion.eliminada ? "Eliminada" : (operacion.estado ?? "Sin estado")}
            </Badge>
            {operacion.directo_caja && (
                <Badge size="sm" color="brand">
                    Directo a caja
                </Badge>
            )}
        </span>
    ) : (
        <span className="text-tertiary">—</span>
    );

const Tabla = ({ columnas, children }: { columnas: string[]; children: ReactNode }) => (
    <table className="w-full min-w-[940px] text-left text-xs">
        <thead className="bg-secondary font-semibold text-tertiary">
            <tr>
                {columnas.map((columna) => (
                    <th
                        key={columna}
                        scope="col"
                        className={cx(
                            "px-2.5 py-2 align-bottom",
                            columna === "Monto Depósito" && "text-right",
                            (columna === "Trama Archivo" || columna === "Acciones") && "text-center",
                        )}
                    >
                        {columna}
                    </th>
                ))}
            </tr>
        </thead>
        <tbody className="text-primary [&>tr]:border-t [&>tr]:border-secondary [&>tr:hover]:bg-primary_hover [&>tr>td]:px-2.5 [&>tr>td]:py-2 [&>tr>td]:align-middle">
            {children}
        </tbody>
    </table>
);

const Vacio = ({ titulo, detalle }: { titulo: string; detalle?: string }) => (
    <div className="flex min-h-48 flex-col items-center justify-center gap-2 px-6 py-8 text-center">
        <span className="atk-dropzone-icon flex size-11 items-center justify-center rounded-full">
            <FileSearch02 aria-hidden="true" className="size-5" />
        </span>
        <p className="text-sm font-semibold text-primary">{titulo}</p>
        {detalle && <p className="max-w-sm text-sm text-tertiary">{detalle}</p>}
    </div>
);

const NombreArchivo = ({ nombre }: { nombre: string }) => (
    <span className="block max-w-40 truncate" title={nombre}>
        {nombre}
    </span>
);

const FilaArchivo = ({
    fila,
    fechaConciliacion,
    confirmando,
    onVerTrama,
    onConfirmar,
}: {
    fila: FilaConciliada;
    fechaConciliacion: string;
    confirmando: boolean;
    onVerTrama: () => void;
    onConfirmar: () => void;
}) => (
    <tr>
        <td className={cx("border-l-3", resultados[fila.resultado].borde)}>
            <Flujo flujo={fila.operacion?.flujo} />
        </td>
        <td className="font-semibold whitespace-nowrap tabular-nums">{fila.codigo ?? "—"}</td>
        <td className="tabular-nums">{formatDni(fila.dni) === "—" ? formatDni(fila.operacion?.dni) : formatDni(fila.dni)}</td>
        <td className="text-right font-semibold whitespace-nowrap tabular-nums">{fila.monto === null ? "—" : formatMoney(fila.monto)}</td>
        <td className="whitespace-nowrap tabular-nums">{formatDia(fila.fecha)}</td>
        <td>
            <Estado operacion={fila.operacion} />
        </td>
        <td>
            <NombreArchivo nombre={fila.archivo} />
        </td>
        <td className="font-semibold tabular-nums">{fila.numero}</td>
        <td className="text-center">
            <Button
                size="xs"
                color="tertiary"
                iconLeading={Eye}
                aria-label={`Ver trama de la fila ${fila.numero}`}
                isDisabled={!fila.original}
                onClick={onVerTrama}
            />
        </td>
        <td className="tabular-nums">{formatFechaHora(fechaConciliacion)}</td>
        <td>
            <Badge size="sm" color={resultados[fila.resultado].color}>
                {resultados[fila.resultado].etiqueta}
            </Badge>
            {detalle(fila) && (
                <span className="mt-0.5 block max-w-40 truncate text-tertiary" title={detalle(fila)!}>
                    {detalle(fila)}
                </span>
            )}
        </td>
        <td className="text-center">
            {(fila.resultado === "NO_ENCONTRADA" || fila.resultado === "NO_LEIDA") && (
                <Button
                    size="xs"
                    color="tertiary"
                    iconLeading={Check}
                    aria-label={`Confirmar que la fila ${fila.numero} se solucionó`}
                    isLoading={confirmando}
                    isDisabled={!fila.original}
                    onClick={onConfirmar}
                />
            )}
        </td>
    </tr>
);

const TramaModal = ({ fila, onClose }: { fila: FilaConciliada | null; onClose: () => void }) => {
    const { addToast } = useToast();
    const copiar = (texto: string) =>
        navigator.clipboard
            .writeText(texto)
            .then(() => addToast("success", "Trama copiada."))
            .catch(() => addToast("error", "No se pudo copiar la trama."));

    return (
        <ModalOverlay isDismissable isOpen={fila !== null} onOpenChange={(abierto) => !abierto && onClose()}>
            <Modal className="max-w-2xl">
                <Dialog aria-label="Trama del archivo">
                    {fila && (
                        <div className="w-full rounded-xl border border-secondary bg-primary p-5 shadow-xl">
                            <h2 className="text-lg font-semibold text-primary">Trama del archivo</h2>
                            <p className="text-sm break-all text-tertiary">
                                {fila.archivo} · fila {fila.numero}
                            </p>
                            <pre className="atk-tile mt-3 max-h-60 overflow-auto rounded-lg p-3 font-mono text-xs break-all whitespace-pre-wrap text-primary">
                                {fila.original}
                            </pre>
                            <p className="mt-3 flex flex-wrap items-center gap-2 text-sm text-secondary">
                                <Badge size="sm" color={resultados[fila.resultado].color}>
                                    {resultados[fila.resultado].etiqueta}
                                </Badge>
                                {detalle(fila)}
                            </p>
                            <div className="mt-5 flex justify-end gap-2">
                                <Button size="sm" color="secondary" iconLeading={Copy01} onClick={() => void copiar(fila.original)}>
                                    Copiar
                                </Button>
                                <Button size="sm" color="primary" onClick={onClose}>
                                    Cerrar
                                </Button>
                            </div>
                        </div>
                    )}
                </Dialog>
            </Modal>
        </ModalOverlay>
    );
};

const coincide = (texto: string, valores: (string | number | null)[]) =>
    !texto ||
    valores.some((valor) =>
        String(valor ?? "")
            .toLowerCase()
            .includes(texto),
    );

interface ConciliacionResultadoProps {
    /** Sin conciliación se muestra la misma estructura vacía. */
    conciliacion: Conciliacion | null;
    controles: ControlCabecera[];
    avisos: string[];
    nombreArchivo: string;
    cargando: boolean;
    /** Marca la fila como solucionada; el padre guarda y devuelve la conciliación al día. */
    onConfirmar: (fila: FilaConciliada) => Promise<void>;
}

export const ConciliacionResultado = ({ conciliacion, controles, avisos, nombreArchivo, cargando, onConfirmar }: ConciliacionResultadoProps) => {
    const { addToast } = useToast();
    const [filtro, setFiltro] = useState<ResultadoFila | null>(null);
    const [busqueda, setBusqueda] = useState("");
    const [trama, setTrama] = useState<FilaConciliada | null>(null);
    const [confirmando, setConfirmando] = useState<number | null>(null);

    const resumen = conciliacion?.resumen;
    const filas = conciliacion?.filas ?? [];
    const texto = busqueda.trim().toLowerCase();
    const visibles = filas.filter(
        (fila) => (!filtro || fila.resultado === filtro) && coincide(texto, [fila.codigo, formatDni(fila.dni), fila.monto?.toFixed(2) ?? null, fila.numero]),
    );
    const faltantes = filasFaltantes(filas).length;
    const confirmar = async (fila: FilaConciliada) => {
        setConfirmando(fila.numero);
        try {
            await onConfirmar(fila);
        } finally {
            setConfirmando(null);
        }
    };
    const descargar = () => descargarFaltantes(filas, nombreArchivo).catch(() => addToast("error", "No se pudo generar el Excel."));

    const vacio = cargando ? (
        <Vacio titulo="Conciliando..." />
    ) : !conciliacion ? (
        <Vacio titulo="Aún no hay resultados" detalle="Sube el archivo del banco y pulsa Procesar, o elige una conciliación anterior." />
    ) : null;

    return (
        <div className="flex flex-col gap-4">
            {controles
                .filter((control) => !control.cuadra)
                .map((control) => (
                    <p
                        key={control.archivo}
                        role="alert"
                        className="rounded-lg border border-error_subtle bg-error-primary px-4 py-3 text-sm text-error-primary"
                    >
                        {control.archivo}: la cabecera declara {control.registrosDeclarados} registros por {formatMoney(control.totalDeclarado)} y se leyeron{" "}
                        {control.registrosLeidos} por {formatMoney(control.totalLeido)}.
                    </p>
                ))}
            {avisos.map((aviso) => (
                <p key={aviso} role="alert" className="border-warning_subtle rounded-lg border bg-warning-primary px-4 py-3 text-sm text-warning-primary">
                    {aviso}
                </p>
            ))}

            <div className="grid grid-cols-2 gap-3 sm:grid-cols-3 md:grid-cols-5">
                {indicadores.map(({ id, etiqueta, campo, icono: Icono, tono }) => (
                    <button
                        key={campo}
                        type="button"
                        aria-pressed={conciliacion ? filtro === id : false}
                        disabled={!conciliacion}
                        onClick={() => setFiltro(id)}
                        className={cx(
                            "atk-card flex cursor-pointer flex-col justify-between gap-1 rounded-xl border border-secondary bg-primary p-3 text-left transition duration-100 ease-linear hover:border-brand disabled:cursor-default disabled:hover:border-secondary",
                            conciliacion && filtro === id && "border-brand ring-1 ring-brand",
                        )}
                    >
                        <span className="flex items-start justify-between gap-2">
                            <span className="text-xs font-medium text-tertiary">{etiqueta}</span>
                            <Icono className={cx("size-5 shrink-0", tono)} />
                        </span>
                        <span className="text-2xl font-semibold text-primary tabular-nums">{resumen ? resumen[campo] : "—"}</span>
                    </button>
                ))}
            </div>

            <div className="atk-card overflow-hidden rounded-xl border border-secondary bg-primary shadow-xs">
                <div className="flex flex-wrap items-center justify-between gap-2 border-b border-secondary p-3">
                    <Input
                        size="sm"
                        aria-label="Buscar en la tabla"
                        placeholder="Código, DNI o monto"
                        icon={SearchLg}
                        className="w-full sm:w-64"
                        value={busqueda}
                        isDisabled={!conciliacion}
                        onChange={setBusqueda}
                    />
                    <Button size="sm" color="secondary" iconLeading={Download01} isDisabled={!faltantes} onClick={() => void descargar()}>
                        Descargar no registrados ({faltantes})
                    </Button>
                </div>

                <div className="overflow-x-auto">
                    {vacio ??
                        (visibles.length ? (
                            <Tabla columnas={columnasArchivo}>
                                {visibles.map((fila) => (
                                    <FilaArchivo
                                        key={`${fila.archivo}-${fila.numero}`}
                                        fila={fila}
                                        fechaConciliacion={conciliacion!.fecha_registro}
                                        confirmando={confirmando === fila.numero}
                                        onVerTrama={() => setTrama(fila)}
                                        onConfirmar={() => void confirmar(fila)}
                                    />
                                ))}
                            </Tabla>
                        ) : (
                            <Vacio titulo="No hay filas con este filtro." />
                        ))}
                </div>
            </div>

            <TramaModal fila={trama} onClose={() => setTrama(null)} />
        </div>
    );
};
