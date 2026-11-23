import type { ReactNode } from "react";
import { act, cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { AjusteActionModal, AjustePopup } from "./ajuste-popup";
import type { AjusteCompensacion } from "./cierres.types";

const mocks = vi.hoisted(() => ({ getAdjustmentCatalog: vi.fn(), createAdjustment: vi.fn(), decideAdjustment: vi.fn(), annulAdjustment: vi.fn() }));
vi.mock("./cierres.service", () => ({ cierresService: mocks }));

vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div>{children}</div> }));
vi.mock("@/components/base/select/select", () => ({
    Select: Object.assign(
        ({
            label,
            selectedKey,
            items,
            onSelectionChange,
            isDisabled,
        }: {
            label: string;
            selectedKey: string | number;
            items: Array<{ id: number; label: string }>;
            onSelectionChange: (key: string) => void;
            isDisabled: boolean;
        }) => (
            <select aria-label={label} value={selectedKey ?? ""} disabled={isDisabled} onChange={(event) => onSelectionChange(event.target.value)}>
                <option value="0">Selecciona</option>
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

const props = { periodId: 1, isOpen: true, inline: true, onClose: vi.fn(), onSaved: vi.fn() };
const catalog = {
    colaboradores: [{ id: 2, nombre: "Ana", documento: "12345678", sucursal: "Centro" }],
    conceptos: [{ id: 3, nombre: "Ajuste", naturaleza: "INGRESO" }],
};
const fill = async () => {
    await waitFor(() => expect(screen.getByRole("button", { name: "Guardar" })).toBeEnabled());
    fireEvent.change(screen.getByLabelText("Colaborador"), { target: { value: "2" } });
    fireEvent.change(screen.getByLabelText("Concepto"), { target: { value: "3" } });
    fireEvent.change(screen.getByRole("spinbutton", { name: /Monto/ }), { target: { value: "25" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Motivo/ }), { target: { value: "Ajuste comprobado" } });
};
beforeEach(() => {
    vi.clearAllMocks();
    mocks.getAdjustmentCatalog.mockResolvedValue(catalog);
    mocks.createAdjustment.mockResolvedValue({ id: 1 });
    mocks.decideAdjustment.mockResolvedValue({ id: 1 });
});
afterEach(cleanup);
it("crear requiere motivo de diez caracteres después de recortar espacios", async () => {
    render(<AjustePopup {...props} />);
    await fill();
    fireEvent.change(screen.getByRole("textbox", { name: /Motivo/ }), { target: { value: "   corto   " } });
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    expect(mocks.createAdjustment).not.toHaveBeenCalled();
    expect(alertSpy).toHaveBeenCalledWith("validation", "El motivo debe tener al menos 10 caracteres.");
});
it.each(["APROBAR", "RECHAZAR", "ANULAR"] as const)("%s exige un motivo de diez caracteres", (action) => {
    const item = { id: 4, colaboradorNombre: "Ana", conceptoNombre: "Ajuste" } as AjusteCompensacion;
    render(<AjusteActionModal item={item} action={action} onClose={props.onClose} onSaved={props.onSaved} />);
    fireEvent.change(screen.getByRole("textbox", { name: /Motivo/ }), { target: { value: "   corto   " } });
    fireEvent.click(screen.getByRole("button", { name: action === "APROBAR" ? "Aprobar" : action === "RECHAZAR" ? "Rechazar" : "Anular" }));
    expect(mocks.decideAdjustment).not.toHaveBeenCalled();
    expect(mocks.annulAdjustment).not.toHaveBeenCalled();
    expect(alertSpy).toHaveBeenCalledWith("validation", "El motivo debe tener al menos 10 caracteres.");
});
it("conserva UUID y contenido tras error, evita doble clic y renueva para una nueva intención", async () => {
    mocks.createAdjustment.mockRejectedValueOnce(new Error("Respuesta no disponible"));
    render(<AjustePopup {...props} />);
    await fill();
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("error", "Respuesta no disponible"));
    const first = mocks.createAdjustment.mock.calls[0][0];
    expect(first.requestKey).toMatch(/^[0-9a-f-]{36}$/i);
    expect(props.onSaved).not.toHaveBeenCalled();
    let finish!: (value: { id: number }) => void;
    mocks.createAdjustment.mockImplementationOnce(
        () =>
            new Promise((done) => {
                finish = done;
            }),
    );
    const save = screen.getByRole("button", { name: "Guardar" });
    fireEvent.click(save);
    fireEvent.click(save);
    expect(mocks.createAdjustment).toHaveBeenCalledTimes(2);
    expect(mocks.createAdjustment.mock.calls[1][0]).toEqual(first);
    await act(async () => {
        finish({ id: 1 });
    });
    await fill();
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    await waitFor(() => expect(mocks.createAdjustment).toHaveBeenCalledTimes(3));
    expect(mocks.createAdjustment.mock.calls[2][0].requestKey).not.toBe(first.requestKey);
});
it("Cancelar inline empieza otra intención sin persistir ni usar caché global", async () => {
    mocks.createAdjustment.mockRejectedValueOnce(new Error("Error"));
    render(<AjustePopup {...props} />);
    await fill();
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("error", "Error"));
    const key = mocks.createAdjustment.mock.calls[0][0].requestKey;
    fireEvent.click(screen.getByRole("button", { name: "Cancelar" }));
    expect(mocks.createAdjustment).toHaveBeenCalledOnce();
    await fill();
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    await waitFor(() => expect(mocks.createAdjustment).toHaveBeenCalledTimes(2));
    expect(mocks.createAdjustment.mock.calls[1][0].requestKey).not.toBe(key);
});
it("error de catálogo bloquea guardado y se puede reintentar", async () => {
    mocks.getAdjustmentCatalog.mockRejectedValueOnce(new Error("Catálogo no disponible"));
    render(<AjustePopup {...props} />);
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Catálogo no disponible");
    expect(screen.getByRole("button", { name: "Guardar" })).toBeDisabled();
    fireEvent.click(screen.getByRole("button", { name: "Reintentar Catálogo" }));
    await fill();
    expect(mocks.createAdjustment).not.toHaveBeenCalled();
});
it("ignora catálogo y guardado tardíos al cambiar período y renueva la intención", async () => {
    let finish!: (value: { id: number }) => void;
    mocks.createAdjustment.mockImplementationOnce(
        () =>
            new Promise((done) => {
                finish = done;
            }),
    );
    const view = render(<AjustePopup {...props} />);
    await fill();
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    const first = mocks.createAdjustment.mock.calls[0][0].requestKey;
    view.rerender(<AjustePopup {...props} periodId={2} />);
    await fill();
    await act(async () => {
        finish({ id: 1 });
    });
    expect(props.onSaved).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    await waitFor(() => expect(mocks.createAdjustment).toHaveBeenCalledTimes(2));
    expect(mocks.createAdjustment.mock.calls[1][0]).toMatchObject({ periodId: 2 });
    expect(mocks.createAdjustment.mock.calls[1][0].requestKey).not.toBe(first);
});
it("la revisión independiente conserva la API y bloquea doble clic", async () => {
    let finish!: (value: { id: number }) => void;
    mocks.decideAdjustment.mockImplementationOnce(
        () =>
            new Promise((done) => {
                finish = done;
            }),
    );
    const item = { id: 4, colaboradorNombre: "Ana", conceptoNombre: "Ajuste" } as AjusteCompensacion;
    render(<AjusteActionModal item={item} action="APROBAR" onClose={props.onClose} onSaved={props.onSaved} />);
    fireEvent.change(screen.getByRole("textbox", { name: /Motivo/ }), { target: { value: "Revisión independiente" } });
    const approve = screen.getByRole("button", { name: "Aprobar" });
    fireEvent.click(approve);
    fireEvent.click(approve);
    expect(mocks.decideAdjustment).toHaveBeenCalledExactlyOnceWith(4, "APROBADO", "Revisión independiente");
    await act(async () => {
        finish({ id: 4 });
    });
    expect(props.onSaved).toHaveBeenCalledOnce();
});
