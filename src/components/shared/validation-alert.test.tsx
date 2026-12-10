import { fireEvent, render, screen } from "@testing-library/react";
import { expect, it, vi } from "vitest";
import { ValidationAlert } from "./validation-alert";

it("muestra título y mensaje por separado, arriba a la derecha", () => {
    const onClose = vi.fn();
    render(<ValidationAlert tone="success" items={["Tarjeta guardada."]} onClose={onClose} />);
    const alert = screen.getByRole("status");
    expect(screen.getByText("Listo")).toBeInTheDocument();
    expect(screen.getByText("Tarjeta guardada.")).toBeInTheDocument();
    expect(alert.parentElement?.className).toContain("top-4");
    expect(alert.parentElement?.className).toContain("right-4");
    fireEvent.click(screen.getByRole("button", { name: "Cerrar aviso" }));
    expect(onClose).toHaveBeenCalledOnce();
});

it("usa el encabezado de validación y une varios problemas", () => {
    render(<ValidationAlert items={["DNI de 8 dígitos", "Monto mayor a 0."]} onClose={() => {}} />);
    expect(screen.getByRole("alert")).toHaveTextContent("Revisa los datos");
    expect(screen.getByText("DNI de 8 dígitos, Monto mayor a 0.")).toBeInTheDocument();
});
