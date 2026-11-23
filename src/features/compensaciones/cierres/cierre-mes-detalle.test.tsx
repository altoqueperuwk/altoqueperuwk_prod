import { act, cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import type { Liquidacion } from "../liquidaciones/liquidaciones.types";
import { CierreMesDetalle } from "./cierre-mes-detalle";

const { getList } = vi.hoisted(() => ({ getList: vi.fn() }));
vi.mock("../liquidaciones/liquidaciones.service", () => ({ liquidacionesService: { getList } }));
vi.mock("@/components/shared/data-table", () => ({
    DataTable: ({
        data,
        columns,
        onPageChange,
        emptyMessage,
    }: {
        data: unknown;
        columns: Array<{ header: string }>;
        onPageChange: (page: number) => void;
        emptyMessage: string;
    }) => (
        <div>
            {columns.map((column) => (
                <span key={column.header}>{column.header}</span>
            ))}
            <pre>{JSON.stringify(data)}</pre>
            <p>{emptyMessage}</p>
            <button onClick={() => onPageChange(2)}>Siguiente</button>
        </div>
    ),
}));

const row = (name: string): Liquidacion => ({
    id: 1,
    idPeriodo: 1,
    idColaborador: 1,
    periodoNombre: "Septiembre",
    colaboradorNombre: name,
    colaboradorDocumento: "12345678",
    numeroCalculo: 1,
    estado: "CALCULADA",
    totalSueldo: 1000,
    totalBonos: 50,
    totalComisiones: 20,
    totalDescuentos: 10,
    totalPagar: 1060,
    totalPagado: 0,
    observacion: null,
    fechaCalculo: "2026-09-30",
    detalles: [],
});

describe("Detalle del mes: consulta de solo lectura", () => {
    beforeEach(() => {
        vi.clearAllMocks();
        getList.mockResolvedValue({ items: [row("Persona vigente")], totalPages: 2 });
    });
    afterEach(cleanup);
    it("consulta el período y separa los componentes sin inventar cargos", async () => {
        render(<CierreMesDetalle periodId={1} refreshKey={0} />);
        await screen.findByText(/Persona vigente/);
        expect(getList).toHaveBeenCalledWith({ periodId: 1, search: "", status: "", page: 1, pageSize: 20 });
        for (const label of ["Sueldo", "Bonos", "Bonos por Comisión", "Penalidades", "Pagado"]) expect(screen.getByText(label)).toBeTruthy();
        expect(screen.queryByText("Cargo")).toBeNull();
    });
    it("no consulta sin un período disponible", () => {
        render(<CierreMesDetalle periodId={0} refreshKey={0} />);
        expect(getList).not.toHaveBeenCalled();
        expect(screen.getByText("Selecciona un mes para consultar el detalle")).toBeTruthy();
    });
    it("muestra un error de permisos y retira los datos anteriores", async () => {
        const view = render(<CierreMesDetalle periodId={1} refreshKey={0} />);
        await screen.findByText(/Persona vigente/);
        getList.mockRejectedValue(new Error("Sin acceso a liquidaciones"));
        view.rerender(<CierreMesDetalle periodId={1} refreshKey={1} />);
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Sin acceso a liquidaciones");
        expect(screen.queryByText(/Persona vigente/)).toBeNull();
    });
    it("ignora respuestas obsoletas al paginar", async () => {
        let resolveOld!: (result: { items: Liquidacion[]; totalPages: number }) => void;
        getList.mockImplementationOnce(
            () =>
                new Promise((resolve) => {
                    resolveOld = resolve;
                }),
        );
        render(<CierreMesDetalle periodId={1} refreshKey={0} />);
        await waitFor(() => expect(getList).toHaveBeenCalledTimes(1));
        fireEvent.click(screen.getByText("Siguiente"));
        await screen.findByText(/Persona vigente/);
        await act(async () => {
            resolveOld({ items: [row("Persona obsoleta")], totalPages: 1 });
        });
        expect(screen.queryByText(/Persona obsoleta/)).toBeNull();
        expect(getList.mock.calls[1][0].page).toBe(2);
    });
});
