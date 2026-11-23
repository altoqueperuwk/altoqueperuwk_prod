import { describe, expect, it } from "vitest";
import { CUOTA_MENSAJES, CUOTA_RESPUESTAS, agruparCuotas, cuotaValida, esCuotaCalidad } from "./configuracion-cuota";
import type { MetaSede } from "./configuracion.types";

const meta = (id: number, codigoIndicador: string, periodo: string, idSucursal = 5, sucursalNombre = "Lince"): MetaSede => ({
    id,
    idPlanVersion: 1,
    planNombre: "Plan",
    numeroVersion: 1,
    estadoVersion: "BORRADOR",
    idSucursal,
    sucursalNombre,
    codigoIndicador,
    periodo,
    valorMeta: 100,
    unidad: "UNIDAD",
    configuracion: {},
    idEstado: 1,
    estado: "ACTIVO",
});

describe("Cuota diaria de calidad", () => {
    it("distingue los indicadores de cuota de la meta en monto", () => {
        expect(esCuotaCalidad(meta(1, CUOTA_MENSAJES, "2026-11-01"))).toBe(true);
        expect(esCuotaCalidad(meta(2, CUOTA_RESPUESTAS, "2026-11-01"))).toBe(true);
        expect(esCuotaCalidad(meta(3, "SAFETYPAY_MONTO", "2026-11-01"))).toBe(false);
    });
    it("agrupa mensajes y respuestas por sede y mes, del más reciente al más antiguo", () => {
        const groups = agruparCuotas([
            meta(1, CUOTA_MENSAJES, "2026-10-01"),
            meta(2, CUOTA_MENSAJES, "2026-11-01"),
            meta(3, CUOTA_RESPUESTAS, "2026-11-01"),
            meta(4, "SAFETYPAY_MONTO", "2026-11-01"),
            meta(5, CUOTA_RESPUESTAS, "2026-11-01", 6, "Norte"),
        ]);
        expect(groups.map((group) => group.clave)).toEqual(["5-2026-11", "6-2026-11", "5-2026-10"]);
        expect(groups[0].mensajes?.id).toBe(2);
        expect(groups[0].respuestas?.id).toBe(3);
        expect(groups[1].mensajes).toBeNull();
        expect(groups[2].respuestas).toBeNull();
    });
    it.each([
        ["350", true],
        [175, true],
        ["", false],
        [null, false],
        ["0", false],
        ["-3", false],
        ["3.5", false],
        ["abc", false],
        ["100001", false],
    ])("valida la cuota %s", (value, expected) => {
        expect(cuotaValida(value)).toBe(expected);
    });
});
