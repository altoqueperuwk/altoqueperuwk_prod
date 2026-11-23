import { beforeEach, expect, it, vi } from "vitest";
import { metaSedeRevisionService } from "./meta-sede-revision.service";

const rpc = vi.hoisted(() => vi.fn());
vi.mock("@/lib/supabase", () => ({ supabase: { rpc } }));
beforeEach(() => {
    vi.resetAllMocks();
    rpc.mockResolvedValue({ data: { items: [], total: 0 }, error: null });
});
it("solicita revisión sin recibir beneficiario ni estado desde el cliente", async () => {
    await metaSedeRevisionService.request("2026-10", " Revisar mi bono ", " ");
    expect(rpc).toHaveBeenCalledExactlyOnceWith("f_post_compensacion_meta_sede_revision", {
        p_mes: "2026-10-01",
        p_motivo: "Revisar mi bono",
        p_enlace: null,
    });
});
it("consulta resultados con mes y paginación del servidor", async () => {
    await metaSedeRevisionService.results("2026-10", 2, 50);
    expect(rpc).toHaveBeenCalledExactlyOnceWith("f_get_compensacion_meta_sede_revisiones", {
        p_mes: "2026-10-01",
        p_pagina: 2,
        p_tamano: 50,
    });
});
it("no consulta con motivo vacío y propaga errores de lectura", async () => {
    await expect(metaSedeRevisionService.request("2026-10", "", "")).rejects.toThrow("motivo");
    expect(rpc).not.toHaveBeenCalled();
    rpc.mockResolvedValue({ data: null, error: { message: "Sin permiso" } });
    await expect(metaSedeRevisionService.results("2026-10", 1, 20)).rejects.toEqual({ message: "Sin permiso" });
});
