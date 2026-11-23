import { readFile } from "node:fs/promises";
import { describe, expect, it } from "vitest";
import * as XLSX from "xlsx";
import { parseAsistenciaExcel } from "./asistencia-excel-parser";

const makeFile = (rows: unknown[][], name = "asistencia.xlsx") => {
    const workbook = XLSX.utils.book_new();
    XLSX.utils.book_append_sheet(workbook, XLSX.utils.aoa_to_sheet(rows), "Marcaciones");
    const buffer = XLSX.write(workbook, { type: "array", bookType: "xlsx" });
    return new File([buffer], name, { type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" });
};

describe("parseAsistenciaExcel", () => {
    it("expande Total Punches por columnas y DNI, conservando todas las horas", async () => {
        const result = await parseAsistenciaExcel(
            makeFile([
                ["Total Punches"],
                ["Department", "Punch Records", "Date", "Person Name", "No. of Punch(s)", "Person ID", "Weekday"],
                ["Pagos", "08:54, 08:57, 18:06", "2026-09-02", "Persona prueba", 3, "01234567", "Wed"],
                ["Pagos", "18:18", "2026-09-12", "Persona prueba", 1, "01234567", "Sat"],
            ]),
        );
        expect(result.rows).toHaveLength(4);
        expect(result.rows.map((row) => row.fecha_hora)).toEqual([
            "2026-09-02T08:54:00-05:00",
            "2026-09-02T08:57:00-05:00",
            "2026-09-02T18:06:00-05:00",
            "2026-09-12T18:18:00-05:00",
        ]);
        expect(result.rows.every((row) => row.documento === "01234567" && row.codigo_huellero === null && row.tipo_marcacion === "DESCONOCIDA")).toBe(true);
        expect(new Set(result.rows.map((row) => row.numero_fila)).size).toBe(4);
        expect(result.rows[1].datos_origen).toMatchObject({ fila_excel: 3, indice_marcacion: 2 });
    });
    it("lee una hora Excel numérica y una fecha Excel sin inventar medianoche", async () => {
        const result = await parseAsistenciaExcel(
            makeFile([
                ["Person ID", "Date", "No. of Punch(s)", "Punch Records"],
                ["01234567", 46277, 1, (18 * 60 + 18) / 1440],
            ]),
        );
        expect(result.rows[0].fecha_hora).toMatch(/T18:18:00-05:00$/);
    });
    it.each([
        ["08:54, 18:06", 3, "cantidad"],
        ["08:54, 25:06", 2, "inválida"],
        ["08:54, texto", 2, "inválida"],
        ["", 0, "faltan"],
    ])("rechaza Punch Records inconsistentes sin importar parcialmente (%s)", async (hours, count, error) => {
        await expect(
            parseAsistenciaExcel(
                makeFile([
                    ["Person ID", "Date", "No. of Punch(s)", "Punch Records"],
                    ["01234567", "2026-09-02", count, hours],
                ]),
            ),
        ).rejects.toThrow(new RegExp(`Fila 2:.*${error}`));
    });
    it("no completa identificadores cortos con ceros inventados", async () => {
        const result = await parseAsistenciaExcel(
            makeFile([
                ["Person ID", "Date", "Punch Records"],
                [12345, "2026-09-02", "08:54, 18:06"],
            ]),
        );
        expect(result.rows[0].documento).toBe("12345");
    });
    it("conserva horas repetidas para que el servidor valide duplicados", async () => {
        const result = await parseAsistenciaExcel(
            makeFile([
                ["Person ID", "Date", "Punch Records"],
                ["01234567", "2026-09-02", "08:54, 08:54, 18:06"],
            ]),
        );
        expect(result.rows).toHaveLength(3);
        expect(result.rows[0].fecha_hora).toBe(result.rows[1].fecha_hora);
    });
    it.runIf(Boolean(process.env.ASISTENCIA_HUELLERO_SAMPLE))("lee el archivo de huellero entregado sin modificarlo", async () => {
        const bytes = await readFile(process.env.ASISTENCIA_HUELLERO_SAMPLE!);
        const result = await parseAsistenciaExcel(new File([bytes], "Total Punches.xlsx"));
        expect(result.sheetName).toBe("Total Punches");
        expect(result.rows).toHaveLength(47);
        expect(new Set(result.rows.map((row) => row.datos_origen.fila_excel)).size).toBe(23);
        expect(result.rows.every((row) => /^\d{8}$/.test(row.documento ?? "") && row.fecha_hora.includes("T") && !row.fecha_hora.includes("T00:00"))).toBe(
            true,
        );
        expect(result.rows.filter((row) => row.datos_origen.fila_excel === 13)).toHaveLength(1);
        expect(result.rows.find((row) => row.datos_origen.fila_excel === 13)?.fecha_hora).toBe("2026-09-12T18:18:00-05:00");
    });
    it("normaliza una columna combinada de fecha y hora", async () => {
        const result = await parseAsistenciaExcel(
            makeFile([
                ["Código huellero", "Nombre", "Fecha Hora", "Tipo"],
                ["A-01", "Ana Pérez", "20/09/2026 09:05:00", "Entrada"],
            ]),
        );

        expect(result.sheetName).toBe("Marcaciones");
        expect(result.hash).toHaveLength(64);
        expect(result.rows[0]).toMatchObject({
            codigo_huellero: "A-01",
            fecha_hora: "2026-09-20T09:05:00-05:00",
            tipo_marcacion: "ENTRADA",
        });
    });

    it("combina columnas separadas de fecha y hora", async () => {
        const result = await parseAsistenciaExcel(
            makeFile([
                ["DNI", "Fecha", "Time", "In/Out"],
                ["12345678", "2026-09-20", "18:10", "Out"],
            ]),
        );

        expect(result.rows[0]).toMatchObject({
            documento: "12345678",
            fecha_hora: "2026-09-20T18:10:00-05:00",
            tipo_marcacion: "SALIDA",
        });
    });
});
