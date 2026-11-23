import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { MetaSedeRevisionModal } from "./meta-sede-revision-modal";

const mocks = vi.hoisted(() => ({ request: vi.fn(), results: vi.fn() }));
vi.mock("./meta-sede-revision.service", () => ({ metaSedeRevisionService: mocks }));

vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));
vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div role="dialog">{children}</div> }));
afterEach(cleanup);
beforeEach(() => {
    vi.resetAllMocks();
    mocks.request.mockResolvedValue({ id: 1, estado: "PENDIENTE" });
    mocks.results.mockResolvedValue({ items: [], total: 0 });
});
const open = (mode: "request" | "result", onSaved = vi.fn()) => {
    render(<MetaSedeRevisionModal mode={mode} month="2026-10" sede="Sede Lince" onSaved={onSaved} onClose={vi.fn()} />);
    return onSaved;
};
it("exige un motivo y envía la solicitud para el mes del panel", async () => {
    const saved = open("request");
    expect(screen.getByRole("button", { name: "Solicitar" })).toBeDisabled();
    fireEvent.change(screen.getByLabelText(/Motivo de Revisión/), { target: { value: "La meta ya se alcanzó" } });
    fireEvent.click(screen.getByRole("button", { name: "Solicitar" }));
    await waitFor(() => expect(saved).toHaveBeenCalledOnce());
    expect(mocks.request).toHaveBeenCalledExactlyOnceWith("2026-10", "La meta ya se alcanzó", "");
});
it("conserva el motivo ante un error del servidor", async () => {
    mocks.request.mockRejectedValue({ message: "Ya tienes una solicitud en curso" });
    const saved = open("request");
    fireEvent.change(screen.getByLabelText(/Motivo de Revisión/), { target: { value: "Revisar chats" } });
    fireEvent.click(screen.getByRole("button", { name: "Solicitar" }));
    expect(await screen.findByText("Ya tienes una solicitud en curso")).toBeTruthy();
    expect(screen.getByLabelText(/Motivo de Revisión/)).toHaveValue("Revisar chats");
    expect(saved).not.toHaveBeenCalled();
});
it("muestra la respuesta y el estado reales de revisión", async () => {
    mocks.results.mockResolvedValue({
        total: 1,
        items: [
            {
                id: 1,
                estado: "RECHAZADO",
                motivo: "Revisar mi bono",
                fecha_solicitud: "2026-10-29T12:00:00-05:00",
                respuesta: "La sede no alcanzó el 100%",
                revisor: "Administración",
                decision: "RECHAZADO",
                fecha_respuesta: "2026-10-29T13:00:00-05:00",
                importe_aprobado: null,
            },
        ],
    });
    open("result");
    expect(await screen.findByText("La sede no alcanzó el 100%")).toBeTruthy();
    expect(screen.getByText("Rechazado")).toBeTruthy();
    expect(mocks.results).toHaveBeenCalledWith("2026-10", 1, 20);
});
it("permite consultar nuevamente cuando falla el resultado", async () => {
    mocks.results.mockRejectedValueOnce({ message: "Sin conexión" }).mockResolvedValueOnce({ items: [], total: 0 });
    open("result");
    expect(await screen.findByText("Sin conexión")).toBeTruthy();
    fireEvent.click(screen.getByRole("button", { name: "Recargar resultados" }));
    expect(await screen.findByText("Sin Solicitudes de Revisión")).toBeTruthy();
    expect(mocks.results).toHaveBeenCalledTimes(2);
});
