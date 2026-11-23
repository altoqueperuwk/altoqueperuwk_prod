import type { ReactNode } from "react";
import { act, cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { CierresPage } from "./cierres-page";

const mocks = vi.hoisted(() => ({ getPeriods: vi.fn(), prevalidate: vi.fn(), getClosures: vi.fn(), getAdjustments: vi.fn(), close: vi.fn() }));
vi.mock("./cierres.service", () => ({ cierresService: mocks }));

vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: ReactNode }) => <div>{children}</div> }));
vi.mock("@/components/base/buttons/button", () => ({
    Button: ({ children, onClick, isDisabled, isLoading }: { children: ReactNode; onClick?: () => void; isDisabled?: boolean; isLoading?: boolean }) => (
        <button onClick={onClick} disabled={isDisabled || isLoading}>
            {children}
        </button>
    ),
}));
vi.mock("@/components/base/select/select", () => ({
    Select: Object.assign(
        ({
            "aria-label": label,
            selectedKey,
            items,
            onSelectionChange,
            isDisabled,
        }: {
            "aria-label": string;
            selectedKey: string | number;
            items: Array<{ id: string | number; label: string }>;
            onSelectionChange: (key: string) => void;
            isDisabled?: boolean;
        }) => (
            <select aria-label={label} disabled={isDisabled} value={selectedKey ?? ""} onChange={(event) => onSelectionChange(event.target.value)}>
                {items.map((item) => (
                    <option key={item.id} value={item.id}>
                        {item.label}
                    </option>
                ))}
            </select>
        ),
        { Item: () => null },
    ),
}));
vi.mock("@/components/shared/data-table", () => ({
    DataTable: ({ data, emptyMessage }: { data: unknown; emptyMessage: string }) => (
        <div>
            <pre>{JSON.stringify(data)}</pre>
            {emptyMessage}
        </div>
    ),
}));
vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div role="dialog">{children}</div> }));
vi.mock("./cierre-mes-detalle", () => ({ CierreMesDetalle: () => <div>Detalle del mes</div> }));
vi.mock("./cierre-detail-modal", () => ({ CierreDetailModal: () => null }));
vi.mock("./ajuste-popup", () => ({ AjustePopup: () => null, AjusteActionModal: () => null }));

const validation = (periodId = 1, full = true) => ({
    idPeriodo: periodId,
    politicaPago: full ? "EXIGIR_PAGO_TOTAL" : "PERMITIR_CUENTAS_POR_PAGAR",
    version: `v-${periodId}-${full}`,
    periodo: "2026-09-01",
    estadoPeriodo: "ABIERTO",
    puedeCerrar: true,
    bloqueos: [],
    advertencias: [],
    totales: {
        totalColaboradores: 2,
        totalSueldo: 1000,
        totalBonos: 50,
        totalComisiones: 20,
        totalDescuentos: 10,
        totalPagar: 1060,
        totalPagado: 1060,
        totalPendiente: 0,
    },
});

describe("Cierre mensual: controles de seguridad", () => {
    beforeEach(() => {
        vi.clearAllMocks();
        mocks.getPeriods.mockResolvedValue([{ id: 1, nombre: "Septiembre 2026", estado: "ABIERTO" }]);
        mocks.getClosures.mockResolvedValue([]);
        mocks.getAdjustments.mockResolvedValue([]);
        mocks.prevalidate.mockImplementation(async (id: number, full: boolean) => validation(id, full));
        mocks.close.mockResolvedValue({ mensaje: "Período cerrado correctamente" });
    });
    afterEach(cleanup);
    it("mantiene el cierre bloqueado y muestra el motivo del backend", async () => {
        mocks.prevalidate.mockResolvedValue({
            idPeriodo: 1,
            politicaPago: "EXIGIR_PAGO_TOTAL",
            puedeCerrar: false,
            bloqueos: [{ codigo: "PAGOS", mensaje: "Hay pagos pendientes", cantidad: 2 }],
            advertencias: [],
            totales: {
                totalColaboradores: 2,
                totalSueldo: 1000,
                totalBonos: 50,
                totalComisiones: 20,
                totalDescuentos: 10,
                totalPagar: 1060,
                totalPagado: 0,
                totalPendiente: 1060,
            },
        });
        render(<CierresPage />);
        await screen.findByText("Hay pagos pendientes");
        expect((screen.getByRole("button", { name: "Cerrar mes" }) as HTMLButtonElement).disabled).toBe(true);
        expect(mocks.close).not.toHaveBeenCalled();
    });
    it("no habilita cerrar cuando falla la prevalidación", async () => {
        mocks.prevalidate.mockRejectedValue(new Error("Sin acceso"));
        render(<CierresPage />);
        await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("error", "Sin acceso"));
        expect((screen.getByRole("button", { name: "Cerrar mes" }) as HTMLButtonElement).disabled).toBe(true);
        expect(mocks.close).not.toHaveBeenCalled();
    });
    it("sin meses no realiza prevalidaciones ni presenta totales ficticios", async () => {
        mocks.getPeriods.mockResolvedValue([]);
        render(<CierresPage />);
        await screen.findByText("Mes a cerrar: Sin mes disponible");
        expect(mocks.prevalidate).not.toHaveBeenCalled();
        expect(screen.queryByText(/S\/\s*0[.,]00/)).toBeNull();
    });
    it("conserva consulta antigua sin versión pero impide cerrar", async () => {
        mocks.prevalidate.mockResolvedValue({ ...validation(), version: undefined });
        render(<CierresPage />);
        expect(await screen.findByText(/requiere una versión/)).toHaveTextContent("requiere una versión");
        expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeDisabled();
        expect(mocks.close).not.toHaveBeenCalled();
    });
    it("confirma una sola vez con la versión del mismo período y política", async () => {
        let finish!: (value: { mensaje: string }) => void;
        mocks.close.mockImplementationOnce(
            () =>
                new Promise((done) => {
                    finish = done;
                }),
        );
        render(<CierresPage />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeEnabled());
        fireEvent.click(screen.getByRole("button", { name: "Cerrar mes" }));
        const confirm = screen.getByRole("button", { name: "Confirmar cierre" });
        fireEvent.click(confirm);
        fireEvent.click(confirm);
        expect(mocks.close).toHaveBeenCalledExactlyOnceWith(1, true, "v-1-true");
        expect(screen.getByRole("button", { name: "Cancelar" })).toBeDisabled();
        await act(async () => {
            finish({ mensaje: "Mes confirmado" });
        });
        expect(alertSpy).toHaveBeenCalledWith("success", "Mes confirmado");
    });
    it("cambiar período invalida confirmación y descarta prevalidación anterior tardía", async () => {
        mocks.getPeriods.mockResolvedValue([
            { id: 1, nombre: "Septiembre", estado: "ABIERTO" },
            { id: 2, nombre: "Octubre", estado: "ABIERTO" },
        ]);
        render(<CierresPage />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeEnabled());
        fireEvent.click(screen.getByRole("button", { name: "Cerrar mes" }));
        fireEvent.change(screen.getByLabelText("Periodo"), { target: { value: "2" } });
        await waitFor(() => expect(screen.queryByRole("button", { name: "Confirmar cierre" })).toBeNull());
        expect(mocks.close).not.toHaveBeenCalled();
        let old!: (value: ReturnType<typeof validation>) => void;
        mocks.prevalidate.mockImplementationOnce(
            () =>
                new Promise((done) => {
                    old = done;
                }),
        );
        fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
        fireEvent.change(screen.getByLabelText("Periodo"), { target: { value: "1" } });
        await waitFor(() => expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeEnabled());
        await act(async () => {
            old({ ...validation(2), version: "obsoleta" });
        });
        fireEvent.click(screen.getByRole("button", { name: "Cerrar mes" }));
        fireEvent.click(screen.getByRole("button", { name: "Confirmar cierre" }));
        await waitFor(() => expect(mocks.close).toHaveBeenCalledWith(1, true, "v-1-true"));
    });
    it("cambiar política invalida confirmación y usa una nueva versión", async () => {
        render(<CierresPage />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeEnabled());
        fireEvent.click(screen.getByRole("button", { name: "Cerrar mes" }));
        fireEvent.change(screen.getByLabelText("Política de pago"), { target: { value: "PENDIENTE" } });
        await waitFor(() => expect(screen.queryByRole("button", { name: "Confirmar cierre" })).toBeNull());
        expect(mocks.close).not.toHaveBeenCalled();
        await waitFor(() => expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeEnabled());
        fireEvent.click(screen.getByRole("button", { name: "Cerrar mes" }));
        fireEvent.click(screen.getByRole("button", { name: "Confirmar cierre" }));
        await waitFor(() => expect(mocks.close).toHaveBeenCalledWith(1, false, "v-1-false"));
    });
    it("no acepta prevalidación de otra política", async () => {
        mocks.prevalidate.mockResolvedValue(validation(1, false));
        render(<CierresPage />);
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("no corresponde al período y la política");
        expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeDisabled();
        expect(screen.queryByText(/S\/\s*0[.,]00/)).toBeNull();
    });
    it("un conflicto invalida versión y confirmación; Actualizar permite revalidar", async () => {
        mocks.close.mockRejectedValueOnce(new Error("La versión cambió"));
        render(<CierresPage />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeEnabled());
        fireEvent.click(screen.getByRole("button", { name: "Cerrar mes" }));
        fireEvent.click(screen.getByRole("button", { name: "Confirmar cierre" }));
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("La versión cambió");
        expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeDisabled();
        expect(screen.queryByRole("dialog")).toBeNull();
        mocks.prevalidate.mockResolvedValue({ ...validation(), version: "renovada" });
        fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
        await waitFor(() => expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeEnabled());
        fireEvent.click(screen.getByRole("button", { name: "Cerrar mes" }));
        fireEvent.click(screen.getByRole("button", { name: "Confirmar cierre" }));
        await waitFor(() => expect(mocks.close).toHaveBeenLastCalledWith(1, true, "renovada"));
    });
    it("muestra los errores de listas y períodos sin fingir falta de permisos o resultados vacíos", async () => {
        mocks.getClosures.mockRejectedValueOnce(new Error("Historial desconectado"));
        mocks.getAdjustments.mockRejectedValueOnce(new Error("Ajustes desconectados"));
        render(<CierresPage />);
        const expectedMessages = ["Historial desconectado", "Ajustes desconectados"];
        const observedMessages = new Set<string>();
        for (let index = 0; index < expectedMessages.length; index++) {
            const alert = await screen.findByRole("alert", { hidden: true });
            const message = expectedMessages.find((text) => alert.textContent?.includes(text));
            expect(message).toBeDefined();
            observedMessages.add(message!);
            fireEvent.click(screen.getByRole("button", { name: "Cerrar aviso", hidden: true }));
        }
        expect(observedMessages).toEqual(new Set(expectedMessages));
        expect(screen.queryByText("No cuentas con acceso a los ajustes de liquidación.")).toBeNull();
        fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
        await waitFor(() => expect(screen.queryByText("Historial desconectado")).toBeNull());
    });
    it("recupera un error de períodos sin consultar ni mostrar totales falsos", async () => {
        mocks.getPeriods.mockRejectedValueOnce(new Error("Períodos desconectados"));
        render(<CierresPage />);
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Períodos desconectados");
        expect(mocks.prevalidate).not.toHaveBeenCalled();
        expect(screen.queryByText(/S\/\s*0[.,]00/)).toBeNull();
        fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
        await waitFor(() => expect(screen.getByRole("button", { name: "Cerrar mes" })).toBeEnabled());
    });
});
