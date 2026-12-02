import ExcelJS from "exceljs";
import { describe, expect, it } from "vitest";
import type { FilaConciliada, ResultadoFila } from "../services/conciliacion.service";
import { construirExcelFaltantes } from "./descarga-no-encontradas";

const fila = (numero: number, resultado: ResultadoFila): FilaConciliada => ({
    archivo: "banco.txt",
    numero,
    original: "=trama",
    dni: null,
    codigo: "00000123",
    monto: 10.5,
    fecha: "2026-08-22",
    resultado,
    motivo: "motivo",
    operacion: null,
});

describe("descarga de filas no encontradas", () => {
    it("incluye no encontradas y no leídas, con código y trama como texto", async () => {
        const buffer = await construirExcelFaltantes([fila(2, "VALIDADA"), fila(3, "NO_ENCONTRADA"), fila(4, "REVISAR"), fila(5, "NO_LEIDA")]);
        const libro = new ExcelJS.Workbook();
        await libro.xlsx.load(buffer);
        const filas = libro.getWorksheet("No registrados")!.getSheetValues().slice(2) as unknown[][];

        // Las celdas vacías llegan como huecos del arreglo.
        expect(filas.map((valores) => Array.from(valores, (valor) => valor ?? "").slice(1))).toEqual([
            ["banco.txt", 3, "No registrado", "22/08/2026", "00000123", 10.5, "", "motivo", "=trama"],
            ["banco.txt", 5, "Error de lectura", "22/08/2026", "00000123", 10.5, "", "motivo", "=trama"],
        ]);
    });
});
