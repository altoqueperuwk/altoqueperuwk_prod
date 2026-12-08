// @vitest-environment node
import ExcelJS from "exceljs";
import { describe, expect, it } from "vitest";
import { construirExcelObservadas } from "./descarga-observadas";

describe("descarga de filas observadas", () => {
    it("escribe archivo, fila, trama y posible error", async () => {
        const buffer = await construirExcelObservadas([
            {
                tipo: "ADVERTENCIA",
                archivo: "demo.xlsx",
                numero: 4,
                motivo: "Se registró en S/ 0.00",
                dni: "45678901",
                codigo: "00123",
                monto: "abc",
                fecha: "2026-12-07",
                original: "=SUMA(1) | texto",
            },
        ]);

        const libro = new ExcelJS.Workbook();
        await libro.xlsx.load(buffer);
        const valores = libro.getWorksheet("Filas observadas")!.getRow(2).values;

        // El texto del archivo queda como texto, nunca como fórmula; sin DNI, código ni monto.
        expect(valores).toEqual([undefined, "demo.xlsx", 4, "=SUMA(1) | texto", "Se registró en S/ 0.00", "Advertencia"]);
    });
});
