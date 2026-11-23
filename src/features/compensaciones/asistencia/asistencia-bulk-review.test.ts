import { describe, expect, it, vi } from "vitest";
import { approveAsistenciaBatch } from "./asistencia-bulk-review";
import type { AsistenciaSolicitud } from "./asistencia.types";

const request = (id: number, puedeResolver = true) =>
    ({ id, puedeResolver, estadoSolicitud: "PENDIENTE", colaboradorNombre: `Persona ${id}` }) as AsistenciaSolicitud;
describe("Aprobación masiva de asistencia", () => {
    it("aprueba cada seleccionada con el mismo motivo auditado", async () => {
        const resolve = vi.fn().mockResolvedValue({});
        expect(await approveAsistenciaBatch([request(1), request(2)], " Revisión QA ", resolve)).toEqual({ approved: [1, 2], failed: [] });
        expect(resolve).toHaveBeenNthCalledWith(1, 1, "APROBADA", "Revisión QA");
        expect(resolve).toHaveBeenNthCalledWith(2, 2, "APROBADA", "Revisión QA");
    });
    it("informa fallos parciales y continúa sin volver a aprobar las exitosas", async () => {
        const resolve = vi.fn().mockResolvedValueOnce({}).mockRejectedValueOnce(new Error("La jornada cambió; actualiza")).mockResolvedValueOnce({});
        expect(await approveAsistenciaBatch([request(1), request(2), request(3)], "QA", resolve)).toEqual({
            approved: [1, 3],
            failed: [{ id: 2, persona: "Persona 2", message: "La jornada cambió; actualiza" }],
        });
    });
    it("no ejecuta solicitudes sin permiso, incluidas las propias", async () => {
        const resolve = vi.fn();
        await expect(approveAsistenciaBatch([request(1), request(2, false)], "QA", resolve)).rejects.toThrow("puedas aprobar");
        expect(resolve).not.toHaveBeenCalled();
    });
    it("rechaza solicitudes ya resueltas", async () => {
        const resolve = vi.fn();
        await expect(approveAsistenciaBatch([{ ...request(1), estadoSolicitud: "APROBADA" }], "QA", resolve)).rejects.toThrow("pendientes");
        expect(resolve).not.toHaveBeenCalled();
    });
    it("rechaza una solicitud propia aunque llegue marcada como resoluble", async () => {
        const resolve = vi.fn();
        await expect(approveAsistenciaBatch([{ ...request(1), esSolicitudPropia: true }], "QA", resolve)).rejects.toThrow("puedas aprobar");
        expect(resolve).not.toHaveBeenCalled();
    });
    it("requiere motivo y una selección", async () => {
        const resolve = vi.fn();
        await expect(approveAsistenciaBatch([request(1)], " ", resolve)).rejects.toThrow("obligatorio");
        await expect(approveAsistenciaBatch([], "QA", resolve)).rejects.toThrow("Selecciona");
        expect(resolve).not.toHaveBeenCalled();
    });
});
