import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { CalidadDiariaPanel } from "./calidad-diaria-panel";

const mocks = vi.hoisted(() => ({ daily: vi.fn(), save: vi.fn() }));
vi.mock("../shared/seguimiento-jefatura.service", () => ({ seguimientoJefaturaService: { calidad: mocks.daily, saveCalidad: mocks.save } }));

vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));
vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div>{children}</div> }));
vi.mock("../shared/compensacion-date-picker", () => ({
    CompensacionDatePicker: ({ value, onChange }: { value: string; onChange: (value: string) => void }) => (
        <input aria-label="Fecha" type="date" value={value} onChange={(event) => onChange(event.target.value)} />
    ),
}));
vi.mock("@/components/base/select/select", () => {
    const Select = Object.assign(
        ({
            label,
            selectedKey,
            items,
            onSelectionChange,
        }: {
            label: string;
            selectedKey: string;
            items: Array<{ id: string; label: string }>;
            onSelectionChange: (value: string) => void;
        }) => (
            <label>
                {label}
                <select value={selectedKey ?? ""} onChange={(event) => onSelectionChange(event.target.value)}>
                    <option value="">Seleccionar</option>
                    {items.map((item) => (
                        <option key={item.id} value={item.id}>
                            {item.label}
                        </option>
                    ))}
                </select>
            </label>
        ),
        { Item: () => null },
    );
    return { Select };
});
beforeEach(() => {
    vi.resetAllMocks();
    mocks.daily.mockResolvedValue({
        miembros: [{ id: 15, nombre: "Ivonne", sede: "Lince", meta_mensajes: 300, meta_respuestas: 150 }],
        items: [],
        fuente: "CAPTURA_MANUAL_AUDITADA",
    });
    mocks.save.mockResolvedValue({});
});
afterEach(cleanup);
it("un miembro sin captura aparece pendiente y no se considera conforme", async () => {
    render(<CalidadDiariaPanel />);
    expect(await screen.findByTitle("Sin control")).toHaveTextContent("Pendiente");
    expect(screen.getAllByText("Pendiente")).toHaveLength(2);
    expect(screen.queryByText("Cumple")).toBeNull();
    expect(screen.getByRole("button", { name: "Guardar" }).hasAttribute("disabled")).toBe(true);
});
it("al editar el control conserva la version y requiere conteos validos", async () => {
    mocks.daily.mockResolvedValue({
        miembros: [{ id: 15, nombre: "Ivonne", sede: "Lince" }],
        items: [
            {
                id: 7,
                id_colaborador: 15,
                nombre: "Ivonne",
                sede: "Lince",
                mensajes: 300,
                respuestas: 150,
                calidad_conforme: true,
                cumple: true,
                notas: "Conteo revisado",
                version: 4,
            },
        ],
    });
    render(<CalidadDiariaPanel />);
    expect(await screen.findAllByText("Cumple")).toHaveLength(2);
    fireEvent.change(screen.getByLabelText("Colaborador"), { target: { value: "15" } });
    await waitFor(() => expect((screen.getByLabelText(/Mensajes/) as HTMLInputElement).value).toBe("300"));
    fireEvent.change(screen.getByLabelText(/Mensajes/), { target: { value: "-1" } });
    expect(screen.getByRole("button", { name: "Guardar" }).hasAttribute("disabled")).toBe(true);
    fireEvent.change(screen.getByLabelText(/Mensajes/), { target: { value: "310" } });
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    await waitFor(() =>
        expect(mocks.save).toHaveBeenCalledWith(
            expect.objectContaining({ colaborador: 15, mensajes: 310, respuestas: 150, calidad: true, notas: "Conteo revisado", version: 4 }),
        ),
    );
});
