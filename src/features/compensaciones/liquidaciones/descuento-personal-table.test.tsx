import { cleanup, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { DescuentoPersonalTable } from "./descuento-personal-table";

const state = vi.hoisted(() => ({
    data: {
        items: [
            { id: 1, fecha: "2026-10-01", motivo: "Descuento cero", estado: "APROBADO", importe: 0 as number | null },
            { id: 2, fecha: "2026-10-02", motivo: "En revisión", estado: "PENDIENTE", importe: null as number | null },
        ],
        total: 2,
    },
    busy: false,
    error: "",
}));
vi.mock("../shared/use-personal-consulta", () => ({ usePersonalConsulta: () => state }));
vi.mock("@/lib/supabase", () => ({ supabase: { rpc: vi.fn() } }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));

afterEach(cleanup);
beforeEach(() => {
    state.error = "";
});

it("conserva el día de una fecha SQL, cero aprobado y montos pendientes", async () => {
    render(<DescuentoPersonalTable codigo="PENALIDAD_TARDANZA" month="2026-10" refresh={0} toolbar={<button>Consultar mes</button>} />);
    await waitFor(() => expect(screen.getByText("01/10/2026")).toBeInTheDocument());
    await waitFor(() => expect(screen.getByText("02/10/2026")).toBeInTheDocument());
    await waitFor(() => expect(screen.getByText(/0\.00/)).toBeInTheDocument());
    await waitFor(() => expect(screen.getByText("Por validar")).toBeInTheDocument());
    expect(screen.getByRole("button", { name: "Consultar mes" })).toBeInTheDocument();
    const metric = screen.getByRole("heading", { name: "Registros del Mes" });
    expect(metric.closest("section")).toHaveTextContent("2");
    expect(metric.compareDocumentPosition(screen.getByRole("button", { name: "Consultar mes" })) & Node.DOCUMENT_POSITION_FOLLOWING).toBeTruthy();
    expect(screen.queryByRole("columnheader", { name: /^id$/i })).toBeNull();
});
