import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { EquiposPanel, teamDateError } from "./equipos-panel";

const { getTeams, saveTeam } = vi.hoisted(() => ({ getTeams: vi.fn(), saveTeam: vi.fn() }));
vi.mock("./colaboradores.service", () => ({ colaboradoresService: { getTeams, saveTeam } }));

vi.mock("@/components/base/buttons/button", () => ({
    Button: ({ children, onClick, isDisabled }: { children: ReactNode; onClick: () => void; isDisabled?: boolean }) => (
        <button disabled={isDisabled} onClick={onClick}>
            {children}
        </button>
    ),
}));
vi.mock("../shared/compensacion-date-picker", () => ({
    CompensacionDatePicker: ({ label, value, onChange }: { label: string; value: string; onChange: (value: string) => void }) => (
        <input aria-label={label} value={value} onChange={(event) => onChange(event.target.value)} />
    ),
}));
vi.mock("@/components/base/select/select", () => ({
    Select: Object.assign(
        ({
            label,
            items,
            selectedKey,
            onSelectionChange,
            isDisabled,
        }: {
            label: string;
            items: Array<{ id: number; label: string }>;
            selectedKey: number;
            onSelectionChange: (key: string) => void;
            isDisabled?: boolean;
        }) => (
            <select aria-label={label} value={selectedKey ?? ""} disabled={isDisabled} onChange={(event) => onSelectionChange(event.target.value)}>
                <option value="">Selecciona</option>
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
    DataTable: ({
        data,
        toolbar,
        onPageChange,
        onPageSizeChange,
        renderActions,
    }: {
        renderActions: (row: Record<string, unknown>) => ReactNode;
        data: Array<{ jefeNombre: string }>;
        toolbar: ReactNode;
        onPageChange: (page: number) => void;
        onPageSizeChange: (size: number) => void;
    }) => (
        <div>
            {toolbar}
            {data.map((row, index) => (
                <div key={index}>
                    {row.jefeNombre}
                    {renderActions(row)}
                </div>
            ))}
            <button onClick={() => onPageChange(2)}>Página 2</button>
            <button onClick={() => onPageSizeChange(50)}>50 filas</button>
        </div>
    ),
}));

const response = () => ({
    items: [{ id: 5, idJefe: 1, jefeNombre: "Jefe vigente", idSubordinado: 2, subordinadoNombre: "Luis", fechaDesde: "2025-03-01", fechaHasta: "2026-12-31" }],
    total: 21,
    totalPages: 2,
    jefes: [{ id: 1, nombre: "Jefa Ana" }],
    colaboradores: [
        { id: 2, nombre: "Luis" },
        { id: 1, nombre: "Jefa Ana" },
    ],
});
beforeEach(() => {
    vi.clearAllMocks();
    getTeams.mockResolvedValue(response());
    saveTeam.mockResolvedValue({ id: 5 });
});
afterEach(cleanup);
const fill = async () => {
    await screen.findByText("Jefe vigente");
    fireEvent.change(screen.getByLabelText("Jefe Responsable"), { target: { value: "1" } });
    fireEvent.change(screen.getAllByLabelText("Colaborador")[0], { target: { value: "2" } });
    fireEvent.change(screen.getByLabelText("Desde"), { target: { value: "2026-11-01" } });
};
describe("Equipos explícitos", () => {
    it("edita la vigencia desde la fila sin adivinar el inicio; permite terminarla y cancelar", async () => {
        render(<EquiposPanel />);
        await screen.findByText("Jefe vigente");
        fireEvent.click(screen.getByRole("button", { name: "Editar Vigencia" }));
        expect(screen.getByLabelText("Jefe Responsable")).toHaveValue("1");
        expect(screen.getAllByLabelText("Colaborador")[0]).toHaveValue("2");
        expect(screen.getByLabelText("Desde")).toHaveValue("2025-03-01");
        expect(screen.getByLabelText("Hasta")).toHaveValue("2026-12-31");
        fireEvent.change(screen.getByLabelText("Hasta"), { target: { value: "2026-11-30" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() => expect(saveTeam).toHaveBeenCalledExactlyOnceWith({ idJefe: 1, idSubordinado: 2, desde: "2025-03-01", hasta: "2026-11-30" }));
        await waitFor(() => expect(screen.getByRole("button", { name: "Cancelar" })).not.toBeDisabled());
        fireEvent.click(screen.getByRole("button", { name: "Editar Vigencia" }));
        fireEvent.click(screen.getByRole("button", { name: "Cancelar" }));
        expect(screen.getByLabelText("Jefe Responsable")).toHaveValue("");
        expect(saveTeam).toHaveBeenCalledTimes(1);
    });
    it("valida meses completos, fin abierto y febrero bisiesto", () => {
        expect(teamDateError("2026-11-01", "")).toBe("");
        expect(teamDateError("2024-02-01", "2024-02-29")).toBe("");
        for (const [desde, hasta] of [
            ["2026-11-02", ""],
            ["2026-02-01", "2026-02-29"],
            ["2026-11-01", "2026-11-29"],
            ["2026-11-01", "2026-10-31"],
        ])
            expect(teamDateError(desde, hasta)).not.toBe("");
    });
    it("no guarda sin selección ni infiere relaciones; guarda una vez con fin abierto", async () => {
        render(<EquiposPanel />);
        await screen.findByText("Jefe vigente");
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Selecciona jefe y colaborador");
        expect(saveTeam).not.toHaveBeenCalled();
        await fill();
        let resolve!: () => void;
        saveTeam.mockImplementationOnce(
            () =>
                new Promise<void>((done) => {
                    resolve = done;
                }),
        );
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(saveTeam).toHaveBeenCalledExactlyOnceWith({ idJefe: 1, idSubordinado: 2, desde: "2026-11-01", hasta: "" });
        resolve();
        await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("success", "Equipo registrado."));
    });
    it("rechaza relación consigo mismo y conserva campos ante rechazo del servidor", async () => {
        render(<EquiposPanel />);
        await fill();
        fireEvent.change(screen.getAllByLabelText("Colaborador")[0], { target: { value: "1" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("su propio colaborador");
        expect(saveTeam).not.toHaveBeenCalled();
        fireEvent.change(screen.getAllByLabelText("Colaborador")[0], { target: { value: "2" } });
        saveTeam.mockRejectedValueOnce({ message: "Vigencia solapada" });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(await screen.findByText("Vigencia solapada")).toBeTruthy();
        expect(screen.getByLabelText("Desde")).toHaveValue("2026-11-01");
        expect(alertSpy).not.toHaveBeenCalledWith("success", expect.anything());
    });
    it("consulta fecha histórica y paginación en servidor; ignora respuestas anteriores", async () => {
        let old!: (data: ReturnType<typeof response>) => void;
        getTeams.mockImplementationOnce(
            () =>
                new Promise((done) => {
                    old = done;
                }),
        );
        render(<EquiposPanel />);
        fireEvent.change(screen.getByLabelText("Vigente al"), { target: { value: "2024-02-29" } });

        await screen.findByText("Jefe vigente");
        old({ ...response(), items: [{ ...response().items[0], id: 99, jefeNombre: "Obsoleto" }] });
        await waitFor(() => expect(screen.queryByText("Obsoleto")).toBeNull());
        fireEvent.click(screen.getByText("Página 2"));
        await waitFor(() => expect(getTeams).toHaveBeenLastCalledWith(expect.objectContaining({ fecha: "2024-02-29", page: 2, pageSize: 20 })));
        fireEvent.click(screen.getByText("50 filas"));
        await waitFor(() => expect(getTeams).toHaveBeenLastCalledWith(expect.objectContaining({ fecha: "2024-02-29", page: 1, pageSize: 50 })));
    });
    it("distingue fallo de cero equipos y permite reintentar SQL95", async () => {
        getTeams.mockRejectedValueOnce(new Error("SQL95 pendiente"));
        render(<EquiposPanel />);
        expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("SQL95 pendiente");
        expect(screen.getByRole("button", { name: "Guardar" })).toBeDisabled();
        expect(screen.queryByText(/0 relaciones/)).toBeNull();
        fireEvent.click(screen.getByRole("button", { name: "Limpiar" }));
        expect(await screen.findByText("Jefe vigente")).toBeTruthy();
    });
});
