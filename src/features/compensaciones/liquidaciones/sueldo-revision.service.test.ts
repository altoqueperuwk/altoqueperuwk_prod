import { beforeEach, describe, expect, it, vi } from "vitest";
import { liquidacionesService } from "./liquidaciones.service";

const { rpcMock } = vi.hoisted(() => ({ rpcMock: vi.fn() }));
vi.mock("@/lib/supabase", () => ({ supabase: { rpc: rpcMock } }));

const review = {
    id: 5,
    version: "snapshot-v1",
    estado: "CALCULADA",
    motivo: "Revisión independiente",
    fuente_vigente: true,
    puede_aprobar: true,
    puede_observar: true,
    puede_rechazar: true,
    puede_reabrir: false,
    puede_pagar: false,
};
describe("Sueldos: revisión vigente y saldos verificables", () => {
    beforeEach(() => rpcMock.mockReset());
    it("recupera la versión y las capacidades del servidor", async () => {
        rpcMock.mockResolvedValue({ data: review, error: null });
        expect(await liquidacionesService.getReview(5)).toEqual(review);
        expect(rpcMock).toHaveBeenCalledWith("f_get_compensacion_sueldo_revision", { p_id_liquidacion: 5 });
    });
    it.each([null, { ...review, id: 6 }, { ...review, version: "" }, { ...review, puede_pagar: "false" }])(
        "rechaza una revisión incompleta o ajena",
        async (data) => {
            rpcMock.mockResolvedValue({ data, error: null });
            await expect(liquidacionesService.getReview(5)).rejects.toThrow("No se pudo verificar");
        },
    );
    it("envía la misma versión revisada y el motivo al decidir", async () => {
        rpcMock.mockResolvedValue({ data: { id: 5 }, error: null });
        await liquidacionesService.reviewDecision(5, "snapshot-v1", "APROBAR", " Revisión del sustento completada ");
        expect(rpcMock).toHaveBeenCalledExactlyOnceWith("f_post_compensacion_sueldo_revision", {
            p_id_liquidacion: 5,
            p_version: "snapshot-v1",
            p_accion: "APROBAR",
            p_comentario: "Revisión del sustento completada",
        });
    });
    it("no consulta una decisión sin versión o sin motivo suficiente", () => {
        expect(() => liquidacionesService.reviewDecision(5, "", "APROBAR", "Motivo de revisión")).toThrow();
        expect(() => liquidacionesService.reviewDecision(5, "v1", "RECHAZAR", "corto")).toThrow();
        expect(rpcMock).not.toHaveBeenCalled();
    });
    it.each([null, { resumen: {}, movimientos: [] }, { id_liquidacion: 6, resumen: {}, movimientos: [] }])(
        "no convierte un error de saldo en cero",
        async (data) => {
            rpcMock.mockResolvedValue({ data, error: null });
            await expect(liquidacionesService.getPayments(5)).rejects.toThrow("No se pudo verificar");
        },
    );
    it("propaga un fallo de permiso sin habilitar acciones", async () => {
        const error = new Error("Sin permiso de Sueldos");
        rpcMock.mockResolvedValue({ data: null, error });
        await expect(liquidacionesService.getReview(5)).rejects.toBe(error);
    });
    it("distingue una consulta ausente de una lista de períodos vacía", async () => {
        rpcMock.mockResolvedValueOnce({ data: null, error: null }).mockResolvedValueOnce({ data: [], error: null });
        await expect(liquidacionesService.getPeriods()).rejects.toThrow("No se recibió");
        expect(await liquidacionesService.getPeriods()).toEqual([]);
    });
    it("no presenta una respuesta de sueldos incompleta como tabla vacía", async () => {
        rpcMock.mockResolvedValue({ data: {}, error: null });
        await expect(liquidacionesService.getList({ periodId: 5, search: "", status: "", page: 1, pageSize: 20 })).rejects.toThrow("No se recibió");
    });
});
