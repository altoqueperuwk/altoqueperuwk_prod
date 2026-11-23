import { describe, expect, it } from "vitest";
import { prepararCambiosParametros } from "./configuracion-parametros";

describe("Cambios de parámetros", () => {
    it("omite campos sin cambios y envía referencia anterior", () => {
        expect(prepararCambiosParametros({ "goal-2": "200", "rule-1": "0.3" }, { "goal-2": "200", "rule-1": "0.2" })).toEqual([
            { tipo: "REGLA", id: 1, anterior: "0.2", valor: "0.3" },
        ]);
    });
    it("mapea horarios y minutos sin convertir porcentajes", () => {
        expect(
            prepararCambiosParametros(
                { "journey-1-entry": "08:00", "journey-1-break": "60", "rule-2": "0.4" },
                { "journey-1-entry": "09:00", "journey-1-break": "30", "rule-2": "0.3" },
            ).map((x) => x.tipo),
        ).toEqual(["ENTRADA", "REFRIGERIO", "REGLA"]);
    });
    it.each(["", "-1", "NaN", "Infinity", "abc"])("rechaza importe inválido %s antes de llamar al backend", (value) => {
        expect(() => prepararCambiosParametros({ "rule-1": value }, { "rule-1": "2" })).toThrow();
    });
    it("mapea la tolerancia por cargo y exige minutos enteros", () => {
        expect(prepararCambiosParametros({ "cargotol-2": "10", "cargotol-3": "5" }, { "cargotol-2": "5", "cargotol-3": "5" })).toEqual([
            { tipo: "TOLERANCIA_CARGO", id: 2, anterior: "5", valor: "10" },
        ]);
        for (const value of ["2.5", "1441", "-1", ""]) {
            expect(() => prepararCambiosParametros({ "cargotol-2": value }, { "cargotol-2": "5" })).toThrow();
        }
    });
    it("rechaza claves desconocidas y horarios fuera de rango", () => {
        expect(() => prepararCambiosParametros({ "other-1": "1" }, { "other-1": "0" })).toThrow();
        expect(() => prepararCambiosParametros({ "journey-1-entry": "25:00" }, { "journey-1-entry": "09:00" })).toThrow();
    });
});
