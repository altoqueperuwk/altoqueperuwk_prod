import { cleanup, screen } from "@testing-library/react";
import { afterEach, describe, expect, it } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { AsistenciaStatusBadge, asistenciaStatus } from "./asistencia-status-badge";

afterEach(cleanup);
describe("Estados visuales de asistencia", () => {
    it.each([
        ["A_TIEMPO", "A tiempo", "success"],
        ["TARDE", "Tarde", "error"],
        ["ANTICIPADA", "Salida anticipada", "error"],
        ["NO_APLICA", "No aplica", "gray"],
        ["DATOS_INCONSISTENTES", "En revisión", "warning"],
        ["AUSENTE", "Ausente", "error"],
        ["JUSTIFICADO", "Justificado", "gray"],
        ["DESCANSO", "Descanso", "gray"],
    ])("traduce %s sin alterar el estado recibido", (code, label, color) => {
        expect(asistenciaStatus(code)).toEqual({ label, color });
    });
    it("distingue el lado de una marcación ausente", () => {
        expect(asistenciaStatus("SIN_MARCACION", "entrada").label).toBe("Sin entrada");
        expect(asistenciaStatus("SIN_MARCACION", "salida").label).toBe("Sin salida");
    });
    it("usa el pendiente seguro aprobado cuando el contrato no trae un estado", () => {
        render(<AsistenciaStatusBadge />);
        expect(screen.getByText("Pendiente")).toBeTruthy();
    });
});
