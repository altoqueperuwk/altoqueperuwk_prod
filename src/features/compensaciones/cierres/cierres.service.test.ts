import { beforeEach, describe, expect, it, vi } from "vitest";
import { cierresService } from "./cierres.service";

const { rpc } = vi.hoisted(() => ({ rpc: vi.fn() }));
vi.mock("@/lib/supabase", () => ({ supabase: { rpc } }));
const validation = () => ({
    id_periodo: 1,
    version: "snapshot-hash",
    periodo: "2026-10-01",
    estado_periodo: "ABIERTO",
    politica_pago: "EXIGIR_PAGO_TOTAL",
    puede_cerrar: true,
    bloqueos: [],
    advertencias: [],
    totales: {
        total_colaboradores: 2,
        total_sueldo: 1000,
        total_bonos: 10,
        total_comisiones: 20,
        total_descuentos: 5,
        total_pagar: 1025,
        total_pagado: 1025,
        total_pendiente: 0,
    },
});
beforeEach(() => rpc.mockReset());
describe("Cierres: contratos versionados", () => {
    it("consulta únicamente el catálogo propio de Cierres y mapea metadatos con agregados nulos", async () => {
        rpc.mockResolvedValueOnce({
            data: [
                {
                    id: "4",
                    periodo: "2026-10-01",
                    nombre: "Octubre 2026",
                    fecha_inicio: "2026-10-01",
                    fecha_fin: "2026-10-31",
                    estado_periodo: "EN_REVISION",
                    numero_calculo: "2",
                    total_pagar: 9999,
                },
            ],
            error: null,
        });
        expect(await cierresService.getPeriods()).toEqual([
            {
                id: 4,
                periodo: "2026-10-01",
                nombre: "Octubre 2026",
                fechaInicio: "2026-10-01",
                fechaFin: "2026-10-31",
                estado: "EN_REVISION",
                numeroCalculo: 2,
                totalLiquidaciones: null,
                liquidacionesPendientes: null,
                totalPagar: null,
                totalPagado: null,
                solicitudesAsistenciaPendientes: null,
                eventosPendientes: null,
            },
        ]);
        expect(rpc).toHaveBeenCalledExactlyOnceWith("f_get_compensacion_cierre_periodos", {});
    });
    it("preserva un catálogo vacío real y propaga denegación sin consultar Sueldos", async () => {
        rpc.mockResolvedValueOnce({ data: [], error: null });
        expect(await cierresService.getPeriods()).toEqual([]);
        rpc.mockResolvedValueOnce({ data: null, error: new Error("Sin acceso a Cierres") });
        await expect(cierresService.getPeriods()).rejects.toThrow("Sin acceso a Cierres");
        expect(rpc.mock.calls.every(([name]) => name === "f_get_compensacion_cierre_periodos")).toBe(true);
    });
    it.each([null, {}, [{ nombre: "Sin identificador", estado_periodo: "ABIERTO" }]])("no presenta catálogo malformado como lista vacía", async (data) => {
        rpc.mockResolvedValueOnce({ data, error: null });
        await expect(cierresService.getPeriods()).rejects.toThrow(/catálogo/);
        expect(rpc).toHaveBeenCalledOnce();
    });
    it("conserva la versión y permite leer contratos anteriores sin habilitar un cierre sin versión", async () => {
        rpc.mockResolvedValueOnce({ data: validation(), error: null });
        expect(await cierresService.prevalidate(1, true)).toMatchObject({
            version: "snapshot-hash",
            idPeriodo: 1,
            puedeCerrar: true,
            totales: { totalPendiente: 0 },
        });
        const old = { ...validation(), version: undefined };
        rpc.mockResolvedValueOnce({ data: old, error: null });
        expect((await cierresService.prevalidate(1, true)).version).toBeUndefined();
    });
    it("cierra solo por la nueva RPC con período, política y versión exactos", async () => {
        rpc.mockResolvedValueOnce({ data: { id_cierre: 4 }, error: null });
        await cierresService.close(1, false, "token-actual");
        expect(rpc).toHaveBeenCalledExactlyOnceWith("f_post_compensacion_cierre_versionado", {
            p_id_periodo: 1,
            p_exigir_pago_total: false,
            p_version: "token-actual",
        });
    });
    it.each(["", "   ", undefined, null, 0])("no realiza RPC con versión inválida %s", async (value) => {
        await expect(cierresService.close(1, true, value as string)).rejects.toThrow("versión válida");
        expect(rpc).not.toHaveBeenCalled();
    });
    it("no convierte prevalidación incompleta en totales cero", async () => {
        rpc.mockResolvedValueOnce({ data: { ...validation(), totales: { total_colaboradores: 0 } }, error: null });
        await expect(cierresService.prevalidate(1, true)).rejects.toThrow("incompleta");
    });
    it("conserva el error de versión del servidor", async () => {
        rpc.mockResolvedValueOnce({ data: null, error: new Error("El período cambió") });
        await expect(cierresService.close(1, true, "anterior")).rejects.toThrow("El período cambió");
    });
    it("adjunta la clave de solicitud junto al sustento sin alterar la RPC de ajustes", async () => {
        rpc.mockResolvedValueOnce({ data: { id: 4 }, error: null });
        await cierresService.createAdjustment({
            periodId: 1,
            collaboratorId: 2,
            conceptId: 3,
            nature: "INGRESO",
            amount: 5,
            reason: "  Motivo comprobado  ",
            evidenceUrl: " https://example.com/evidencia ",
            requestKey: "uuid-estable",
        });
        expect(rpc).toHaveBeenCalledExactlyOnceWith(
            "f_post_tb_compensacion_ajuste",
            expect.objectContaining({
                p_id_periodo_destino: 1,
                p_motivo: "Motivo comprobado",
                p_evidencia: [
                    { tipo: "SUSTENTO", url: "https://example.com/evidencia" },
                    { tipo: "SOLICITUD_AJUSTE", clave: "uuid-estable" },
                ],
            }),
        );
    });
    it("conserva el contrato antiguo de ajuste cuando no se proporciona clave", async () => {
        rpc.mockResolvedValueOnce({ data: { id: 4 }, error: null });
        await cierresService.createAdjustment({
            periodId: 1,
            collaboratorId: 2,
            conceptId: 3,
            nature: "DESCUENTO",
            amount: 5,
            reason: "Motivo",
            evidenceUrl: "",
        });
        expect(rpc).toHaveBeenCalledWith("f_post_tb_compensacion_ajuste", expect.objectContaining({ p_evidencia: [] }));
    });
});
