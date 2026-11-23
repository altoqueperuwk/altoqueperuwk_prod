import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { AsistenciaCorrectionModal } from "./asistencia-correction-modal";
import type { AsistenciaJornada } from "./asistencia.types";

const { createSolicitud } = vi.hoisted(() => ({ createSolicitud: vi.fn() }));
vi.mock("./asistencia.service", () => ({ asistenciaService: { createSolicitud } }));

vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div>{children}</div> }));
vi.mock("@/components/base/buttons/button", () => ({
    Button: ({ children, onClick, isDisabled }: { children: ReactNode; onClick?: () => void; isDisabled?: boolean }) => (
        <button onClick={onClick} disabled={isDisabled}>
            {children}
        </button>
    ),
}));
vi.mock("@/components/base/input/input", () => ({
    Input: ({
        label,
        value,
        type,
        isReadOnly,
        onChange,
    }: {
        label: string;
        value: string;
        type?: string;
        isReadOnly?: boolean;
        onChange?: (value: string) => void;
    }) => (
        <label>
            {label}
            <input type={type} value={value} readOnly={isReadOnly} onChange={(event) => onChange?.(event.target.value)} />
        </label>
    ),
}));
vi.mock("@/components/base/select/select", () => ({
    Select: Object.assign(
        ({
            label,
            selectedKey,
            onSelectionChange,
            items,
        }: {
            label: string;
            selectedKey: string;
            onSelectionChange: (key: string) => void;
            items: Array<{ id: string; label: string }>;
        }) => (
            <label>
                {label}
                <select value={selectedKey} onChange={(event) => onSelectionChange(event.target.value)}>
                    {items.map((item) => (
                        <option key={item.id} value={item.id}>
                            {item.label}
                        </option>
                    ))}
                </select>
            </label>
        ),
        { Item: () => null },
    ),
}));

const jornada = {
    id: 42,
    fecha: "2026-10-10",
    colaboradorNombre: "Persona QA",
    colaboradorDocumento: "12345678",
    cargoNombre: "Atención al cliente",
    entradaReal: "2026-10-10T09:00:00-05:00",
    salidaReal: "2026-10-10T18:00:00-05:00",
    estadoDia: "COMPLETO",
    observacion: "Conservar observación importada",
} as AsistenciaJornada;
afterEach(cleanup);
beforeEach(() => {
    vi.clearAllMocks();
    createSolicitud.mockResolvedValue({ id: 1 });
});
describe("Editar asistencia: formulario equivalente al legacy", () => {
    it("el asesor debe sustentar la solicitud y no modifica directamente la jornada", async () => {
        const onSave = vi.fn();
        render(<AsistenciaCorrectionModal personal isOpen jornada={jornada} onClose={vi.fn()} onSave={onSave} />);
        fireEvent.click(screen.getByRole("button", { name: "Enviar solicitud" }));
        expect(createSolicitud).not.toHaveBeenCalled();
        fireEvent.change(screen.getByRole("textbox", { name: /Motivo de la corrección/ }), { target: { value: "No quedó registrada mi salida" } });
        fireEvent.change(screen.getByLabelText("Salida"), { target: { value: "18:10" } });
        fireEvent.click(screen.getByRole("button", { name: "Enviar solicitud" }));
        await waitFor(() => expect(onSave).toHaveBeenCalledOnce());
        expect(createSolicitud).toHaveBeenCalledWith(
            42,
            expect.objectContaining({ salida_real: "2026-10-10T18:10:00-05:00" }),
            "No quedó registrada mi salida",
        );
    });
    it("solo muestra identidad, horas y tres justificaciones", () => {
        render(<AsistenciaCorrectionModal isOpen jornada={jornada} onClose={vi.fn()} onSave={vi.fn()} />);
        for (const label of ["Fecha", "DNI", "Entrada", "Salida", "Ingreso justificado", "Salida justificada", "Día justificado"])
            expect(screen.getByLabelText(label)).toBeTruthy();
        for (const text of ["Motivo", "Más opciones", "Estado del día", "Observación"]) expect(screen.queryByText(text)).toBeNull();
        expect((screen.getByLabelText("DNI") as HTMLInputElement).readOnly).toBe(true);
    });
    it("guarda sin exigir un motivo manual y conserva la observación existente", async () => {
        const onSave = vi.fn();
        render(<AsistenciaCorrectionModal isOpen jornada={jornada} onClose={vi.fn()} onSave={onSave} />);
        fireEvent.change(screen.getByLabelText("Salida"), { target: { value: "17:00" } });
        fireEvent.change(screen.getByLabelText("Salida justificada"), { target: { value: "si" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() => expect(onSave).toHaveBeenCalledOnce());
        expect(createSolicitud).toHaveBeenCalledWith(
            42,
            expect.objectContaining({ salida_real: "2026-10-10T17:00:00-05:00", salida_justificada: true }),
            "Edición de horas y justificaciones solicitada desde Asistencia.",
        );
        expect(createSolicitud.mock.calls[0][1]).not.toHaveProperty("observacion");
    });
    it("mantiene el modal abierto y comunica un fallo del servidor", async () => {
        createSolicitud.mockRejectedValue(new Error("Ya existe una solicitud pendiente"));
        const onSave = vi.fn();
        render(<AsistenciaCorrectionModal isOpen jornada={jornada} onClose={vi.fn()} onSave={onSave} />);
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("error", "Ya existe una solicitud pendiente"));
        expect(onSave).not.toHaveBeenCalled();
    });
});
