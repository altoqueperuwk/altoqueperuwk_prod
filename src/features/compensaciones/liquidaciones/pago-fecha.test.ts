import { describe, expect, it } from "vitest";
import { pagoFechaISO, pagoFechaLocal } from "./pago-fecha";

describe("fecha de pago en Lima", () => {
    it("mantiene Lima aunque el navegador esté en otra zona", () => {
        expect(pagoFechaLocal(new Date("2026-11-05T02:20:00Z"))).toBe("2026-11-04T21:20");
        expect(pagoFechaISO("2026-11-04T21:20")).toBe("2026-11-05T02:20:00.000Z");
    });
    it("conserva un instante que ya tiene zona horaria", () => {
        expect(pagoFechaISO("2026-11-04T21:20:00-05:00")).toBe("2026-11-05T02:20:00.000Z");
    });
    it.each(["", "2026-02-30T12:00", "2026-11-04T25:00", "2026-11-04", "2026-11-04T12:00:00"])("rechaza fecha ambigua o inexistente: %s", (value) => {
        expect(() => pagoFechaISO(value)).toThrow();
    });
});
