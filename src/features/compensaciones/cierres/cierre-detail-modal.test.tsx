import type { ReactNode } from "react";
import { act, cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { CierreDetailModal } from "./cierre-detail-modal";
import type { CierreMensual } from "./cierres.types";

const mocks = vi.hoisted(() => ({ validateIntegrity: vi.fn(), reopen: vi.fn() }));
vi.mock("./cierres.service", () => ({ cierresService: mocks }));

vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div>{children}</div> }));

const record = (id = 1): CierreMensual => ({
    id,
    idPeriodo: id,
    periodo: "2026-10-01",
    periodoNombre: `Mes ${id}`,
    numeroVersion: 1,
    estado: "VIGENTE",
    snapshot: { periodo: "2026-10-01", total_colaboradores: 2, total_pagar: 100 },
    hashIntegridad: "hash-del-cierre",
    motivoReapertura: null,
    fechaCierre: "2026-11-01T12:00:00Z",
    fechaReversion: null,
    liquidaciones: [],
    totalColaboradores: 2,
    totalSueldo: 90,
    totalBonos: 5,
    totalComisiones: 10,
    totalDescuentos: 5,
    totalPagar: 100,
    totalPagado: 100,
    totalPendiente: 0,
});
const props = { onClose: vi.fn(), onChanged: vi.fn(), canReopen: true };
beforeEach(() => {
    vi.clearAllMocks();
    mocks.validateIntegrity.mockResolvedValue({ integro: true, lineasInvalidas: 0, indiceLineasIntegro: true });
    mocks.reopen.mockResolvedValue({});
});
afterEach(cleanup);
it("reapertura exige diez caracteres después de recortar espacios", async () => {
    render(<CierreDetailModal {...props} item={record()} />);
    await screen.findByText("Cierre verificado");
    fireEvent.change(screen.getByRole("textbox", { name: /Motivo de reapertura/ }), { target: { value: "   corto   " } });
    fireEvent.click(screen.getByRole("button", { name: "Reabrir período" }));
    expect(mocks.reopen).not.toHaveBeenCalled();
    expect(alertSpy).toHaveBeenCalledWith("validation", "El motivo de reapertura debe tener al menos 10 caracteres.");
});
it("muestra error real de integridad y permite reintentar", async () => {
    mocks.validateIntegrity.mockRejectedValueOnce(new Error("Integridad no disponible"));
    render(<CierreDetailModal {...props} item={record()} />);
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Integridad no disponible");
    expect(screen.queryByText(/0 línea/)).toBeNull();
    fireEvent.click(screen.getByRole("button", { name: "Reintentar Verificación" }));
    expect(await screen.findByText("Cierre verificado")).toBeTruthy();
});
it("impide doble reapertura y descarta su resultado al cambiar de cierre", async () => {
    let finish!: (result: object) => void;
    mocks.reopen.mockImplementationOnce(
        () =>
            new Promise((done) => {
                finish = done;
            }),
    );
    const view = render(<CierreDetailModal {...props} item={record()} />);
    await screen.findByText("Cierre verificado");
    fireEvent.change(screen.getByRole("textbox", { name: /Motivo de reapertura/ }), { target: { value: "Corregir cierre" } });
    const reopen = screen.getByRole("button", { name: "Reabrir período" });
    fireEvent.click(reopen);
    fireEvent.click(reopen);
    expect(mocks.reopen).toHaveBeenCalledExactlyOnceWith(1, "Corregir cierre");
    view.rerender(<CierreDetailModal {...props} item={record(2)} />);
    await screen.findByText("Cierre de Mes 2");
    await act(async () => {
        finish({});
    });
    expect(props.onChanged).not.toHaveBeenCalled();
    expect(alertSpy).not.toHaveBeenCalled();
    expect(screen.getByRole("textbox", { name: /Motivo de reapertura/ })).toHaveValue("");
});
