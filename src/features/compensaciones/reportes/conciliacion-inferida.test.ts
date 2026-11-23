import ExcelJS from "exceljs";
import { Blob as NodeBlob } from "node:buffer";
import { webcrypto } from "node:crypto";
import { readFileSync, readdirSync } from "node:fs";
import { resolve } from "node:path";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { buildReporteFile } from "./reportes-export";
import type { ReporteColumna } from "./reportes.types";

// Integración con la captura RPC de desarrollo; no ejecuta ni paga nada desde Vitest.
const reference: { label: string; month: string; expected: Record<string, number> } = JSON.parse(
    readFileSync(resolve("refactorizacion_compensaciones/fixtures/conciliacion-inferida.json"), "utf8"),
);
const directory = resolve("refactorizacion_compensaciones/ejecuciones");
const run = readdirSync(directory)
    .filter((name) => name.startsWith("CONCILIACION-INFERIDA-"))
    .sort()
    .at(-1);
if (!run) throw new Error("Ejecuta primero scripts/conciliar-mes-inferido.cjs contra desarrollo");
const evidence = JSON.parse(readFileSync(resolve(directory, run, "resultado.json"), "utf8"));
const keys = Object.keys(reference.expected) as (keyof typeof reference.expected)[];
const columns: ReporteColumna[] = keys.map((key) => ({ key, label: key, kind: "money" }));

describe("Conciliación inferida: captura backend y exportación frontend", () => {
    beforeEach(() => {
        vi.stubGlobal("Blob", NodeBlob);
        vi.stubGlobal("crypto", webcrypto);
    });
    afterEach(() => vi.unstubAllGlobals());

    it("la captura RPC abierta y cerrada coincide con la referencia independiente", () => {
        expect(evidence.status).toBe("synthetic_reconciled_rolled_back");
        expect(evidence.rollback).toBe(true);
        expect(evidence.productionCompared).toBe(false);
        for (const source of [evidence.snapshots.open, evidence.snapshots.closed]) {
            expect(source.items).toHaveLength(1);
            for (const key of keys) expect(Number(source.items[0][key]), key).toBe(reference.expected[key]);
        }
    });

    it.each(["open", "closed"])("CSV y XLSX de %s conservan cada importe del backend", async (state) => {
        const source = evidence.snapshots[state];
        const csv = await buildReporteFile("CSV", reference.label, reference.month, columns, source.items, {});
        const contents = await csv.blob.text();
        for (const expected of Object.values(reference.expected)) {
            expect(contents).toContain(new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" }).format(expected));
        }
        const xlsx = await buildReporteFile("XLSX", reference.label, reference.month, columns, source.items, {});
        const workbook = new ExcelJS.Workbook();
        await workbook.xlsx.load(Buffer.from(await xlsx.blob.arrayBuffer()) as unknown as Parameters<typeof workbook.xlsx.load>[0]);
        const sheet = workbook.getWorksheet("Reporte")!;
        keys.forEach((key, index) => expect(sheet.getCell(5, index + 1).value, key).toBe(reference.expected[key]));
    });
});
