import * as XLSX from "xlsx";
import { normalizeExcelHeader } from "@/features/operaciones/efectivizacion/shared/utils/excel-parser";

export interface OperacionCierre {
    id_operacion: number;
    codigo_operacion: string | null;
    dni: string | null;
    fecha_deposito: string | null;
    monto_bruto: string | null;
    comision: string | null;
    transferencia: string | null;
}

interface FilaSafetyPay {
    fila: number;
    referencia: string;
    dni: string;
    monto: string;
    pagado: string;
}

const campos = ["referencia", "dni", "monto", "estado", "pagado"] as const;
const texto = (value: unknown) => String(value ?? "").trim();

const centavos = (value: string | null) => {
    const match = /^(\d+)(?:\.(\d{1,2}))?$/.exec(texto(value));
    return match ? BigInt(match[1]) * 100n + BigInt((match[2] ?? "").padEnd(2, "0")) : null;
};

const fechaValida = (value: string) => {
    const match = /^(\d{1,2})\/(\d{1,2})\/(\d{4}|\d{2})(?=$|[ ,])/.exec(value);
    if (!match) return false;
    const [, day, month, year] = match;
    const fullYear = Number(year.length === 2 ? "20" + year : year);
    const date = new Date(Date.UTC(fullYear, Number(month) - 1, Number(day)));
    return date.getUTCDate() === Number(day) && date.getUTCMonth() === Number(month) - 1 && date.getUTCFullYear() === fullYear;
};

export function leerSafetyPay(buffer: ArrayBuffer) {
    const contenido = new TextDecoder().decode(buffer);
    const matrices = /<(?:html|table)\b/i.test(contenido.slice(0, 4096))
        ? Array.from(new DOMParser().parseFromString(contenido, "text/html").querySelectorAll("table"),
            (table) => Array.from(table.rows, (row) => Array.from(row.cells, (cell) => texto(cell.textContent))))
        : (() => {
            const workbook = XLSX.read(buffer, { type: "array", dateNF: "dd/mm/yyyy" });
            return workbook.SheetNames.map((name) => XLSX.utils.sheet_to_json<string[]>(workbook.Sheets[name], {
                header: 1, raw: false, defval: "", blankrows: true, dateNF: "dd/mm/yyyy",
            }));
        })();

    for (const matrix of matrices) {
        const header = matrix.findIndex((row) => campos.every((campo) => row.map(normalizeExcelHeader).includes(campo)));
        if (header < 0) continue;

        const indices = matrix[header].map(normalizeExcelHeader);
        const filas: FilaSafetyPay[] = [];
        const invalidas: { fila: number; motivo: string }[] = [];
        let excluidas = 0;
        matrix.slice(header + 1).forEach((row, index) => {
            if (!row.some((cell) => texto(cell))) return;
            const fila = header + index + 2;
            const [referencia, dni, monto, estado, pagado] = campos.map((campo) => texto(row[indices.indexOf(campo)]));
            if (normalizeExcelHeader(estado) !== "pagado") {
                if (estado) excluidas++;
                else invalidas.push({ fila, motivo: "Falta el estado." });
                return;
            }
            const importe = centavos(monto);
            if (!referencia || importe === null || importe <= 0n || !fechaValida(pagado)) {
                invalidas.push({ fila, motivo: "Referencia, monto o fecha de pago inválidos." });
                return;
            }
            filas.push({ fila, referencia, dni, monto, pagado });
        });
        return { filas, invalidas, excluidas };
    }
    throw new Error("El archivo debe incluir Referencia, DNI, Monto, Estado y Pagado.");
}

function agrupar<T>(items: T[], getKey: (item: T) => string) {
    const grupos = new Map<string, T[]>();
    for (const item of items) {
        const key = getKey(item);
        if (!key) continue;
        const grupo = grupos.get(key);
        if (grupo) grupo.push(item);
        else grupos.set(key, [item]);
    }
    return grupos;
}

export function conciliarSafetyPay(operaciones: OperacionCierre[], filas: FilaSafetyPay[]) {
    const porCodigo = agrupar(operaciones, (op) => texto(op.codigo_operacion));
    const porReferencia = agrupar(filas, (fila) => fila.referencia);
    const validaciones = new Map(operaciones.map((op) => {
        const codigo = texto(op.codigo_operacion);
        const candidatos = porReferencia.get(codigo) ?? [];
        const monto = centavos(op.monto_bruto);
        const [fila] = candidatos;
        let estado = "Requiere revisión";
        let motivo: string;
        if (!codigo || !/^\d+$/.test(texto(op.dni)) || monto === null || monto <= 0n) {
            motivo = "La operación del cierre tiene datos incompletos o inválidos.";
        } else if ((porCodigo.get(codigo)?.length ?? 0) > 1 || candidatos.length > 1) {
            motivo = "La referencia está repetida.";
        } else if (!fila) {
            estado = "Sin coincidencia en el XLS";
            motivo = "El archivo no contiene una fila válida con esta referencia.";
        } else if (!/^\d+$/.test(fila.dni)) {
            motivo = "El archivo no tiene un DNI numérico para confirmar la coincidencia.";
        } else if (fila.dni !== texto(op.dni) || centavos(fila.monto) !== monto) {
            motivo = fila.dni !== texto(op.dni) && centavos(fila.monto) !== monto ? "DNI y monto distintos."
                : fila.dni !== texto(op.dni) ? "DNI distinto." : "Monto distinto.";
        } else {
            estado = "Recaudación validada";
            motivo = "";
        }
        return [op.id_operacion, { estado, motivo, candidatos }] as const;
    }));
    return { validaciones, noEncontradas: filas.filter((fila) => !porCodigo.has(fila.referencia)) };
}
