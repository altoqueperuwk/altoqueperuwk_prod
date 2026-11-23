import type { ReactNode } from "react";
import { act, cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { LiquidacionesPage } from "./liquidaciones-page";

const mocks = vi.hoisted(() => ({ getPeriods: vi.fn(), getList: vi.fn(), openPeriod: vi.fn(), calculateBatch: vi.fn() }));
const profile = vi.hoisted(() => ({ isAdvisor: false, isAdministrator: true, userId: 24, isResolving: false }));
vi.mock("../shared/compensacion-perfil", () => ({ useCompensacionPerfil: () => profile }));
vi.mock("./liquidaciones.service", () => ({ liquidacionesService: mocks }));

vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: ReactNode }) => <div>{children}</div> }));
vi.mock("./liquidacion-detail-modal", () => ({ LiquidacionDetailModal: () => null }));
vi.mock("@/components/base/buttons/button", () => ({
    Button: ({ children, onClick, isDisabled, isLoading }: { children: ReactNode; onClick?: () => void; isDisabled?: boolean; isLoading?: boolean }) => (
        <button onClick={onClick} disabled={isDisabled || isLoading}>
            {children}
        </button>
    ),
}));
vi.mock("@/components/base/select/select", () => ({ Select: () => null }));
vi.mock("@/components/shared/data-table", () => ({
    DataTable: ({ isLoading, toolbar, data }: { isLoading: boolean; toolbar?: ReactNode; data: { colaboradorNombre?: string }[] }) => (
        <div data-testid="sueldos-table">
            {toolbar}
            {isLoading ? "Consultando sueldos" : "Consulta terminada"}
            {JSON.stringify(data)}
        </div>
    ),
}));
const period = { id: 9, periodo: "2026-11-01", nombre: "Noviembre", estado: "ABIERTO", totalPagar: 2000, totalPagado: 400, totalLiquidaciones: 1 };
beforeEach(() => {
    vi.resetAllMocks();
    profile.isAdvisor = false;
    profile.isAdministrator = true;
    profile.isResolving = false;
    mocks.getPeriods.mockResolvedValue([period]);
    mocks.getList.mockResolvedValue({ items: [], totalPages: 1 });
    mocks.openPeriod.mockResolvedValue({ creado: true });
});
afterEach(cleanup);
it.each([true, false])("entrar consulta los períodos del servidor sin abrir ni calcular desde el navegador (admin=%s)", async (admin) => {
    profile.isAdministrator = admin;
    mocks.getPeriods.mockResolvedValue([]);
    render(<LiquidacionesPage />);
    await screen.findByText(/No existe un período/);
    expect(mocks.openPeriod).not.toHaveBeenCalled();
    expect(mocks.calculateBatch).not.toHaveBeenCalled();
    if (!admin) {
        expect(screen.getByText("Consulta de solo lectura.")).toBeVisible();
        expect(screen.queryByRole("button", { name: "Abrir período" })).toBeNull();
    }
});
it("un administrador no necesita ni recibe apertura manual de períodos", async () => {
    render(<LiquidacionesPage />);
    await screen.findByText(/Consulta terminada/);
    expect(screen.queryByRole("button", { name: "Abrir período" })).toBeNull();
    expect(screen.queryByLabelText("Mes a Abrir")).toBeNull();
    expect(mocks.openPeriod).not.toHaveBeenCalled();
    expect(mocks.calculateBatch).not.toHaveBeenCalled();
});
it("el cálculo sigue siendo explícito y bloquea doble envío", async () => {
    let finish!: (value: unknown) => void;
    mocks.calculateBatch.mockReturnValue(
        new Promise((resolve) => {
            finish = resolve;
        }),
    );
    render(<LiquidacionesPage />);
    await screen.findByText(/Consulta terminada/);
    const button = screen.getByRole("button", { name: "Calcular sueldos" });
    fireEvent.click(button);
    fireEvent.click(button);
    expect(mocks.calculateBatch).toHaveBeenCalledExactlyOnceWith(period.id);
    expect(alertSpy).not.toHaveBeenCalled();
    await act(async () => finish({ errores: 0 }));
    expect(alertSpy).toHaveBeenCalledWith("success", "Cálculo del período completado.");
});
it("presenta error de listado persistente y no una tabla vacía válida", async () => {
    mocks.getList.mockRejectedValueOnce(new Error("No se pudieron verificar los sueldos"));
    render(<LiquidacionesPage />);
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("No se pudieron verificar los sueldos");
    expect(screen.queryByTestId("sueldos-table")).toBeNull();
    expect(screen.queryByText(/S\/.*2,000/)).toBeNull();
    expect(screen.getByRole("button", { name: "Calcular sueldos" })).toBeDisabled();
    fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
    await screen.findByText(/Consulta terminada/);
    expect(screen.queryByRole("alert", { hidden: true })).toBeNull();
});
it("error de meses permite reintentar sin abrir automáticamente", async () => {
    mocks.getPeriods.mockRejectedValueOnce(new Error("Consulta de meses denegada"));
    render(<LiquidacionesPage />);
    await screen.findByRole("alert", { hidden: true });
    expect(screen.queryByText(/No existe un período/)).toBeNull();
    expect(screen.getByRole("button", { name: "Calcular sueldos" })).toBeDisabled();
    fireEvent.click(screen.getByRole("button", { name: "Reintentar" }));
    await screen.findByText(/Consulta terminada/);
    expect(mocks.openPeriod).not.toHaveBeenCalled();
});
it("ignora el fallo tardío de un listado reemplazado", async () => {
    let fail!: (cause: unknown) => void;
    mocks.getList.mockReturnValueOnce(
        new Promise((_, reject) => {
            fail = reject;
        }),
    );
    render(<LiquidacionesPage />);
    await waitFor(() => expect(mocks.getList).toHaveBeenCalledTimes(1));
    fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
    await screen.findByText(/Consulta terminada/);
    await act(async () => fail(new Error("Error anterior")));
    expect(screen.queryByText("Error anterior")).toBeNull();
    expect(screen.queryByRole("alert", { hidden: true })).toBeNull();
});
it("un perfil de consulta no recibe controles de gestión con datos existentes", async () => {
    profile.isAdministrator = false;
    profile.isAdvisor = true;
    render(<LiquidacionesPage />);
    await screen.findByText(/Consulta terminada/);
    for (const name of ["Abrir período", "Calcular sueldos", "Reportes y descarga"]) expect(screen.queryByRole("button", { name })).toBeNull();
    expect(mocks.openPeriod).not.toHaveBeenCalled();
    expect(mocks.calculateBatch).not.toHaveBeenCalled();
});
