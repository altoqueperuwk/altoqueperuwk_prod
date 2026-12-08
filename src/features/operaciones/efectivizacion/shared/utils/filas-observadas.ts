import { montoANumero } from "@/features/operaciones/conciliacion/utils/lectura-conciliacion";
import { type ExcelParserRoute, type ExcelRow, PartialExcelArchiveError, readExcelRowsFromFile } from "./excel-parser";

/** Fila del archivo que el usuario debe revisar. */
export interface FilaObservada {
    /** ERROR: no se registró. ADVERTENCIA: se registró, pero con un dato dudoso. */
    tipo: "ERROR" | "ADVERTENCIA";
    archivo: string;
    /** Número de fila en el archivo; null cuando el problema es del archivo o de toda la carga. */
    numero: number | null;
    motivo: string;
    dni: string;
    codigo: string;
    monto: string;
    /** AAAA-MM-DD del depósito; vacía si no se pudo leer. */
    fecha: string;
    /** Texto de la fila tal como viene en el archivo. */
    original: string;
}

export interface OrigenFila {
    archivo: string;
    numero: number;
    original: string;
    fechaLegible: boolean;
}

export interface LecturaCarga {
    rows: ExcelRow[];
    /** Origen de cada elemento de `rows`, en el mismo orden. */
    origenes: OrigenFila[];
    observadas: FilaObservada[];
    /** Aviso de lectura parcial de un ZIP. */
    aviso: string | null;
    /** El archivo no dejó ninguna fila para procesar. */
    error: Error | null;
}

// Descartes intencionales del lector: no son errores.
const descartesEsperados = new Set(["No es un depósito en efectivo", "Fila de totales"]);

const sinDatos = { tipo: "ERROR" as const, dni: "", codigo: "", monto: "", fecha: "" };

export const leerParaCargar = async (file: File, ruta: ExcelParserRoute): Promise<LecturaCarga> => {
    const origenes: OrigenFila[] = [];
    const observadas: FilaObservada[] = [];

    try {
        const rows = await readExcelRowsFromFile(file, ruta, {
            fila: ({ archivo, numero, original, fila, motivo, fechaLegible }) => {
                if (fila) origenes.push({ archivo, numero, original, fechaLegible });
                else if (motivo && !descartesEsperados.has(motivo)) observadas.push({ archivo, numero, original, motivo, ...sinDatos });
            },
        });

        return { rows, origenes, observadas, aviso: null, error: null };
    } catch (error) {
        if (error instanceof PartialExcelArchiveError) {
            const archivos = error.fallidos.map(({ archivo, motivo }) => ({ archivo, numero: null, original: "", motivo, ...sinDatos }));
            return { rows: error.rows, origenes, observadas: [...observadas, ...archivos], aviso: error.message, error: null };
        }

        return { rows: [], origenes: [], observadas, aviso: null, error: error instanceof Error ? error : new Error("Error al leer el archivo.") };
    }
};

const motivoServidor = (motivo: string) => {
    if (/^dni/i.test(motivo)) return "DNI inválido";
    if (/^monto/i.test(motivo)) return "Monto inválido";
    if (/regla activa/i.test(motivo)) return "Sin regla activa";
    return motivo || "No se pudo registrar";
};

const texto = (valor: unknown) => String(valor ?? "").trim();

// El lector puede devolver años imposibles; ante la duda la fecha queda vacía.
const fechaValida = (origen: OrigenFila | undefined, row: ExcelRow | undefined) =>
    (origen?.fechaLegible && /^20\d{2}-\d{2}-\d{2}/.exec(texto(row?.fecha_pago))?.[0]) || "";

const detalleDe = (respuesta: Record<string, unknown>, estado: string) =>
    (Array.isArray(respuesta.detalle) ? (respuesta.detalle as Record<string, unknown>[]) : []).filter((item) => item.estado === estado);

/** El número `fila` de la base es la posición enviada (0: toda la carga). */
const filaDeDetalle = (
    item: Record<string, unknown>,
    rows: ExcelRow[],
    origenes: OrigenFila[],
    nombreArchivo: string,
) => {
    const posicion = Number(item.fila) - 1;
    const row = rows[posicion];
    const origen = origenes[posicion];

    return {
        row,
        origen,
        datos: {
            archivo: origen?.archivo || nombreArchivo,
            numero: origen?.numero ?? null,
            original: origen?.original ?? "",
            dni: texto(item.dni ?? row?.dni),
            codigo: texto(item.codigo_operacion ?? row?.codigo_operacion),
            monto: texto(item.monto ?? row?.monto),
            fecha: fechaValida(origen, row),
        },
    };
};

/** Filas que la base rechazó. */
export const observadasDeCarga = (
    respuesta: Record<string, unknown>,
    rows: ExcelRow[],
    origenes: OrigenFila[],
    nombreArchivo: string,
): FilaObservada[] =>
    detalleDe(respuesta, "ERROR").map((item) => ({
        ...filaDeDetalle(item, rows, origenes, nombreArchivo).datos,
        tipo: "ERROR",
        motivo: motivoServidor(texto(item.error_motivo ?? item.motivo)),
    }));

// Igual que f_get_tb_parse_documento: sin dígitos no hay documento y, si faltan, rellena con ceros.
// Solo el servicio 3 rellena a la izquierda, así que ahí 7 dígitos es un DNI que perdió su cero.
const problemaDocumento = (dni: string, idServicio: number) => {
    const digitos = dni.replace(/\D/g, "").length;
    if (!digitos) return "Se registró sin DNI";
    if (digitos < 8 && !(digitos === 7 && idServicio === 3)) return "DNI incompleto";
    return null;
};

/** Filas que la base sí registró, pero con un dato que conviene revisar. */
export const advertenciasDeCarga = (
    respuesta: Record<string, unknown>,
    rows: ExcelRow[],
    origenes: OrigenFila[],
    nombreArchivo: string,
    idServicio: number,
): FilaObservada[] =>
    detalleDe(respuesta, "PROCESADO").flatMap((item) => {
        const { row, origen, datos } = filaDeDetalle(item, rows, origenes, nombreArchivo);
        if (!row) return [];

        const problemas = [
            problemaDocumento(row.dni, idServicio),
            montoANumero(row.monto) ? null : "Se registró en S/ 0.00",
            !origen?.fechaLegible ? "Sin fecha: se usó la de hoy" : datos.fecha ? null : "Revisar la fecha",
        ].filter(Boolean);

        return problemas.length ? [{ ...datos, tipo: "ADVERTENCIA" as const, motivo: problemas.join(" · ") }] : [];
    });
