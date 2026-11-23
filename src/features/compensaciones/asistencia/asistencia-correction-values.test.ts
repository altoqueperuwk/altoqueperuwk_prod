import { describe, expect, it } from "vitest";
import { correctionValues, limaTime } from "./asistencia-correction-values";
import type { AsistenciaJornada } from "./asistencia.types";

const jornada = { fecha: "2026-10-10", entradaReal: null, salidaReal: null, estadoDia: "PENDIENTE" } as AsistenciaJornada;
const flags = { ingreso_justificado: false, salida_justificada: false, dia_justificado: false };
describe("Editar asistencia: valores compactos", () => {
    it("completa una jornada pendiente sin conservar un estado incorrecto", () => {
        expect(correctionValues(jornada, "09:01", "18:00", flags)).toMatchObject({
            entrada_real: "2026-10-10T09:01:00-05:00",
            salida_real: "2026-10-10T18:00:00-05:00",
            estado_dia: "COMPLETO",
        });
    });
    it.each([
        ["09:00", "", "FALTA_SALIDA"],
        ["", "18:00", "FALTA_ENTRADA"],
    ])("deduce estado para %s %s", (entry, exit, state) => {
        expect(correctionValues(jornada, entry, exit, flags).estado_dia).toBe(state);
    });
    it("mantiene pendiente si no se cambian las horas", () => expect(correctionValues(jornada, "", "", flags).estado_dia).toBe("PENDIENTE"));
    it("registra justificaciones independientes sin borrar la hora ni inventar minutos", () => {
        const values = correctionValues(jornada, "09:12", "18:00", { ...flags, ingreso_justificado: true, dia_justificado: true });
        expect(values).toMatchObject({
            ingreso_justificado: true,
            salida_justificada: false,
            dia_justificado: true,
            entrada_real: "2026-10-10T09:12:00-05:00",
        });
        expect(values).not.toHaveProperty("minutos_tardanza");
    });
    it("rechaza salida anterior a entrada si no es nocturno", () => expect(() => correctionValues(jornada, "18:00", "09:00", flags)).toThrow("anterior"));
    it("respeta horario nocturno y cambio de fecha", () =>
        expect(correctionValues({ ...jornada, horario: { cruza_medianoche: true } }, "22:00", "06:00", flags).salida_real).toBe("2026-10-11T06:00:00-05:00"));
    it("rechaza horas inválidas", () => expect(() => correctionValues(jornada, "25:00", "18:00", flags)).toThrow("válidas"));
    it("convierte la hora de origen a Lima", () => expect(limaTime("2026-10-10T14:12:00Z")).toBe("09:12"));
    it("conserva estado explícito para los casos avanzados", () =>
        expect(correctionValues(jornada, "", "", flags, "VACACIONES").estado_dia).toBe("VACACIONES"));
});
