import { cleanup, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { DescuentoPersonalTable } from "./descuento-personal-table";

const mocks = vi.hoisted(() => ({ rpc: vi.fn() }));
vi.mock("@/lib/supabase", () => ({ supabase: { rpc: mocks.rpc } }));
vi.mock("@/providers/auth-provider", () => ({ useOptionalAuth: () => ({ user: { id: "facturacion" } }) }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));

afterEach(cleanup);
beforeEach(() => mocks.rpc.mockReset());

it.each(["FAC_UNIFORME", "FAC_INDISCIPLINA"])("consulta %s con el resumen personal, sin RPC exclusiva ATC", async (codigo) => {
    mocks.rpc.mockResolvedValue({
        data: {
            items: [
                { id: "a", fecha: "2026-10-01", descripcion: "Hecho confirmado", estado: "PROVISIONAL", importe: 0 },
                { id: "b", fecha: "2026-10-02", descripcion: "Revisión pendiente", estado: "PENDIENTE", importe: null },
            ],
            total: 2,
        },
        error: null,
    });
    render(<DescuentoPersonalTable codigo={codigo} perfil="FACTURACION" month="2026-10" refresh={0} />);
    await waitFor(() => expect(screen.getByText("Hecho confirmado")).toBeInTheDocument());
    expect(screen.getByText("Por validar")).toBeInTheDocument();
    expect(mocks.rpc).toHaveBeenCalledExactlyOnceWith("f_get_compensacion_mis_bonos_descuentos_detalle", {
        p_mes: "2026-10-01",
        p_vista: "SEGUIMIENTO",
        p_concepto: codigo,
        p_pagina: 1,
        p_tamano: 20,
    });
});

it("conserva el endpoint personal ATC en los consumidores existentes", async () => {
    mocks.rpc.mockResolvedValue({ data: { items: [], total: 0 }, error: null });
    render(<DescuentoPersonalTable codigo="ATC_UNIFORME" month="2026-10" refresh={0} />);
    await waitFor(() =>
        expect(mocks.rpc).toHaveBeenCalledExactlyOnceWith("f_get_compensacion_atc_descuentos", {
            p_codigo: "ATC_UNIFORME",
            p_mes: "2026-10-01",
            p_pagina: 1,
            p_tamano: 20,
        }),
    );
});
