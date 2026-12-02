import { type ExcelParserRoute, PartialExcelArchiveError, readExcelRowsFromFile } from "@/features/operaciones/efectivizacion/shared/utils/excel-parser";

/** Una fila del archivo del banco, tal como se va a conciliar. */
export interface FilaConciliacion {
    archivo: string;
    /** Número de fila que el usuario ve al abrir el archivo. */
    numero: number;
    /** Trama: el texto de la fila sin transformar. */
    original: string;
    estado: "LEIDA" | "NO_LEIDA";
    motivo: string | null;
    dni: string;
    codigo: string;
    monto: number | null;
    /** Día del depósito, AAAA-MM-DD. */
    fecha: string | null;
    /** El archivo trae la hora junto a la fecha: la carga la guarda sin convertir de Lima. */
    conHora: boolean;
}

/** Lo que la cabecera del TXT de BCP declara contra lo que se leyó de ese archivo. */
export interface ControlCabecera {
    archivo: string;
    registrosDeclarados: number;
    registrosLeidos: number;
    totalDeclarado: number;
    totalLeido: number;
    cuadra: boolean;
}

export interface LecturaConciliacion {
    filas: FilaConciliacion[];
    controles: ControlCabecera[];
    /** Archivos de un ZIP que no se pudieron leer. */
    avisos: string[];
}

/** La misma interpretación de montos que hace el servidor al cargar el archivo. */
export const montoANumero = (valor: string): number | null => {
    let texto = valor.trim();
    if (texto.startsWith("=")) texto = texto.replace(/^.*\(\s*"?([^")]+)"?\s*\).*$/, "$1");
    texto = texto.replace(/[^0-9,.-]/g, "");

    const coma = texto.lastIndexOf(",");
    const punto = texto.lastIndexOf(".");
    if (coma >= 0 && punto >= 0) {
        texto = coma > punto ? texto.replaceAll(".", "").replace(",", ".") : texto.replaceAll(",", "");
    } else if (coma >= 0) {
        const decimal = texto.length - coma - 1 <= 2 && texto.indexOf(",") === coma;
        texto = decimal ? texto.replace(",", ".") : texto.replaceAll(",", "");
    }

    const numero = Number(texto);
    return texto && Number.isFinite(numero) && numero >= 0 ? Math.round(numero * 100) / 100 : null;
};

const centimos = (monto: number) => Math.round(monto * 100);

const estadosPagados = new Set(["", "PAGADO", "COMPRA COMPLETADA"]);

/** Cabecera CREP: «CC», cuenta (11), moneda (1), fecha (8), registros (9) y total en céntimos (15). */
const leerCabeceraBcp = (linea: string) => {
    const match = /^CC\d{11}[A-Z]\d{8}(\d{9})(\d{15})/.exec(linea);
    return match ? { registros: Number(match[1]), total: Number(match[2]) / 100 } : null;
};

export const leerParaConciliar = async (file: File, ruta: ExcelParserRoute): Promise<LecturaConciliacion> => {
    const filas: FilaConciliacion[] = [];
    const cabeceras: { archivo: string; registros: number; total: number }[] = [];
    const avisos: string[] = [];
    let noPagadas = 0;
    const esSafetyPay = ruta === "safetypay" || ruta === "/operaciones/safetypay";

    try {
        await readExcelRowsFromFile(file, ruta, {
            cabecera: ({ archivo, linea }) => {
                const cabecera = leerCabeceraBcp(linea);
                if (cabecera) cabeceras.push({ archivo, ...cabecera });
            },
            fila: ({ archivo, numero, original, fila, motivo, fechaLegible }) => {
                const monto = fila ? montoANumero(fila.monto) : null;
                const codigo = (fila?.codigo_operacion ?? "").trim().toUpperCase();
                const estado = (fila?.estado ?? "").trim().toUpperCase();
                // SafetyPay solo concilia lo pagado: Pendiente o Expirado no se compara.
                if (esSafetyPay && !motivo && !estadosPagados.has(estado)) {
                    noPagadas++;
                    return;
                }
                const problema =
                    motivo ??
                    (!codigo ? "Sin código de operación" : null) ??
                    (monto === null ? "Monto no reconocido" : null) ??
                    (!fechaLegible ? "Fecha de depósito no reconocida" : null);

                filas.push({
                    archivo,
                    numero,
                    original,
                    estado: problema ? "NO_LEIDA" : "LEIDA",
                    motivo: problema,
                    dni: fila?.dni ?? "",
                    codigo,
                    monto,
                    fecha: fila && fechaLegible ? fila.fecha_pago.slice(0, 10) : null,
                    conHora: Boolean(fila && fechaLegible && /[T ](?!00:00)\d{2}:\d{2}/.test(fila.fecha_pago)),
                });
            },
        });
    } catch (error) {
        // Un ZIP con algún archivo ilegible conserva los demás.
        if (error instanceof PartialExcelArchiveError) avisos.push(error.message);
        // Si el lector llegó a ver filas, se informan aunque ninguna sirva para cargar.
        else if (!filas.length) throw error;
    }

    if (noPagadas) avisos.push(`Se omitieron ${noPagadas} filas que no están pagadas (Pendiente o Expirado).`);

    const controles = cabeceras.map(({ archivo, registros, total }) => {
        const leidas = filas.filter((fila) => fila.archivo === archivo && fila.estado === "LEIDA");
        const totalLeido = leidas.reduce((suma, fila) => suma + centimos(fila.monto ?? 0), 0) / 100;
        return {
            archivo,
            registrosDeclarados: registros,
            registrosLeidos: leidas.length,
            totalDeclarado: total,
            totalLeido,
            cuadra: registros === leidas.length && centimos(total) === centimos(totalLeido),
        };
    });

    return { filas, controles, avisos };
};
