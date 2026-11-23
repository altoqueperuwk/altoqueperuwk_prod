import { act, cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { type ConfigField, ConfiguracionPopup } from "./configuracion-popup";

beforeEach(() => vi.clearAllMocks());
afterEach(cleanup);
const fields: ConfigField[] = [
    { key: "nombre", label: "Nombre", required: true },
    { key: "nota", label: "Nota", type: "textarea" },
];
const props = {
    inline: true,
    isOpen: true,
    title: "Nueva Meta Mensual",
    description: "Datos de la meta",
    fields,
    initialValues: { nombre: "Inicial", nota: "" },
    onClose: vi.fn(),
    onSave: vi.fn(),
};

describe("Formulario de configuración", () => {
    it("conserva lo escrito al renderizar un padre con valores iniciales equivalentes", () => {
        const view = render(<ConfiguracionPopup {...props} />);
        fireEvent.change(screen.getByRole("textbox", { name: /^Nombre/ }), { target: { value: "Pendiente" } });
        view.rerender(<ConfiguracionPopup {...props} initialValues={{ ...props.initialValues }} />);
        expect(screen.getByRole("textbox", { name: /^Nombre/ })).toHaveValue("Pendiente");
        view.rerender(<ConfiguracionPopup {...props} isOpen={false} />);
        view.rerender(<ConfiguracionPopup {...props} />);
        expect(screen.getByRole("textbox", { name: /^Nombre/ })).toHaveValue("Inicial");
    });

    it("bloquea campos durante el guardado y mantiene lo escrito ante un error", async () => {
        let reject!: (reason: Error) => void;
        const save = vi.fn(
            () =>
                new Promise<void>((_, no) => {
                    reject = no;
                }),
        );
        render(<ConfiguracionPopup {...props} onSave={save} />);
        fireEvent.change(screen.getByRole("textbox", { name: /^Nombre/ }), { target: { value: "Pendiente" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        fireEvent.click(screen.getByRole("button", { name: /Guardar/ }));
        expect(save).toHaveBeenCalledTimes(1);
        expect(screen.getByRole("textbox", { name: /^Nombre/ })).toBeDisabled();
        expect(screen.getByRole("textbox", { name: /^Nota/ })).toBeDisabled();
        await act(async () => reject(new Error("No se pudo guardar")));
        expect(alertSpy).toHaveBeenCalledWith("error", "No se pudo guardar");
        expect(screen.getByRole("textbox", { name: /^Nombre/ })).toHaveValue("Pendiente");
        expect(screen.getByRole("textbox", { name: /^Nombre/ })).toBeEnabled();
    });

    it("ignora el error tardío de un formulario cerrado y reabierto", async () => {
        let reject!: (reason: Error) => void;
        const save = vi.fn(
            () =>
                new Promise<void>((_, no) => {
                    reject = no;
                }),
        );
        const view = render(<ConfiguracionPopup {...props} onSave={save} />);
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        view.rerender(<ConfiguracionPopup {...props} isOpen={false} />);
        view.rerender(<ConfiguracionPopup {...props} initialValues={{ nombre: "Otro", nota: "" }} />);
        await act(async () => reject(new Error("Error antiguo")));
        expect(alertSpy).not.toHaveBeenCalled();
        expect(screen.getByRole("textbox", { name: /^Nombre/ })).toHaveValue("Otro");
        expect(screen.getByRole("button", { name: "Guardar" })).toBeEnabled();
    });

    it("valida obligatorios en blanco y una sede sin seleccionar sin enviar", async () => {
        const save = vi.fn();
        const view = render(<ConfiguracionPopup {...props} initialValues={{ nombre: "   ", nota: "" }} onSave={save} />);
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(alertSpy).toHaveBeenCalledWith("error", "Nombre es obligatorio");
        view.rerender(
            <ConfiguracionPopup
                {...props}
                fields={[{ key: "sede", label: "Sede", type: "select", required: true }]}
                initialValues={{ sede: "0" }}
                onSave={save}
            />,
        );
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(alertSpy).toHaveBeenCalledWith("error", "Sede es obligatorio");
        expect(save).not.toHaveBeenCalled();
    });

    it("no envía mientras los parámetros pendientes requieren guardarse", async () => {
        const save = vi.fn();
        render(<ConfiguracionPopup {...props} isDisabled onSave={save} />);
        expect(screen.getByRole("textbox", { name: /^Nombre/ })).toBeDisabled();
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() => expect(save).not.toHaveBeenCalled());
    });
});
