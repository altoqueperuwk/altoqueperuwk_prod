import { beforeEach, expect, it, vi } from "vitest";
import { type SafetyPayPanelFiltro, getSafetyPayPanel } from "./safetypay-panel.service";

const rpc = vi.hoisted(() => vi.fn());
vi.mock("@/lib/supabase", () => ({ supabase: { rpc } }));
const filters: SafetyPayPanelFiltro = {
    mes: "2026-10",
    documento: "",
    nombreCliente: "",
    colaborador: "",
    banco: "",
    codigo: "",
    duplicados: false,
    pagina: 2,
    tamano: 20,
};
beforeEach(() => {
    vi.resetAllMocks();
    rpc.mockResolvedValue({ data: { items: [], resumen: {}, meta: {}, bancos: [], codigos: [], ranking: [] }, error: null });
});
it("envía límites opcionales al servidor junto con la paginación", async () => {
    await getSafetyPayPanel({ ...filters, desde: "2026-10-10", hasta: "2026-10-25" });
    expect(rpc).toHaveBeenCalledWith(
        "f_get_compensacion_atc_safetypay_panel_filtros",
        expect.objectContaining({ p_desde: "2026-10-10", p_hasta: "2026-10-25", p_pagina: 2 }),
    );
    await getSafetyPayPanel(filters);
    expect(rpc).toHaveBeenLastCalledWith("f_get_compensacion_atc_safetypay_panel_filtros", expect.objectContaining({ p_desde: null, p_hasta: null }));
});
it("rechaza rangos invertidos antes de consultar", async () => {
    await expect(getSafetyPayPanel({ ...filters, desde: "2026-10-25", hasta: "2026-10-10" })).rejects.toThrow("Desde");
    expect(rpc).not.toHaveBeenCalled();
});

it("limita tarjetas antiguas a cuatro dígitos y conserva sus ceros iniciales", async () => {
    rpc.mockResolvedValueOnce({
        data: {
            items: [
                { id: 1, tarjeta: "4111 2222 3333 0007" },
                { id: 2, tarjeta: "0012" },
                { id: 3, tarjeta: null },
            ],
            resumen: {},
            meta: {},
            bancos: [],
            codigos: [],
            ranking: [],
        },
        error: null,
    });
    const result = await getSafetyPayPanel(filters);
    expect(result.items.map((row) => row.tarjeta)).toEqual(["0007", "0012", null]);
});
