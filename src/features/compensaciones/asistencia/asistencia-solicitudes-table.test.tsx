import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { AsistenciaSolicitudesTable } from "./asistencia-solicitudes-table";
import type { AsistenciaSolicitud } from "./asistencia.types";

const { resolveSolicitud } = vi.hoisted(() => ({ resolveSolicitud: vi.fn() }));
vi.mock("./asistencia.service", () => ({ asistenciaService: { resolveSolicitud } }));
vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div role="dialog">{children}</div> }));
vi.mock("@/components/base/buttons/button", () => ({
    Button: ({ children, onClick, isDisabled, isLoading }: { children: ReactNode; onClick?: () => void; isDisabled?: boolean; isLoading?: boolean }) => (
        <button onClick={onClick} disabled={isDisabled || isLoading}>
            {children}
        </button>
    ),
}));
vi.mock("@/components/base/checkbox/checkbox", () => ({
    Checkbox: ({
        "aria-label": label,
        isSelected,
        isDisabled,
        onChange,
    }: {
        "aria-label": string;
        isSelected: boolean;
        isDisabled: boolean;
        onChange: (value: boolean) => void;
    }) => <input aria-label={label} type="checkbox" checked={isSelected} disabled={isDisabled} onChange={(event) => onChange(event.target.checked)} />,
}));
vi.mock("@/components/base/textarea/textarea", () => ({
    TextArea: ({ label, value, onChange }: { label: string; value: string; onChange: (value: string) => void }) => (
        <label>
            {label}
            <textarea value={value} onChange={(event) => onChange(event.target.value)} />
        </label>
    ),
}));
vi.mock("@/components/shared/data-table", () => ({
    DataTable: ({
        columns,
        data,
        renderActions,
        onPageChange,
    }: {
        columns: Array<{ key: string; header: ReactNode; render?: (value: unknown, row: Record<string, unknown>) => ReactNode }>;
        data: Record<string, unknown>[];
        renderActions?: (row: Record<string, unknown>) => ReactNode;
        onPageChange: (page: number) => void;
    }) => (
        <>
            <table>
                <thead>
                    <tr>
                        {columns.map((col) => (
                            <th key={col.key}>{col.header}</th>
                        ))}
                    </tr>
                </thead>
                <tbody>
                    {data.map((row) => (
                        <tr key={String(row.id)}>
                            {columns.map((col) => (
                                <td key={col.key}>{col.render ? col.render(row[col.key], row) : String(row[col.key])}</td>
                            ))}
                            <td>{renderActions?.(row)}</td>
                        </tr>
                    ))}
                </tbody>
            </table>
            <button onClick={() => onPageChange(2)}>Siguiente página</button>
        </>
    ),
}));

const request = (id: number, puedeResolver = true) =>
    ({
        id,
        puedeResolver,
        estadoSolicitud: "PENDIENTE",
        colaboradorNombre: `Persona ${id}`,
        colaboradorDocumento: "12345678",
        fecha: "2026-10-10",
        entradaReal: null,
        salidaReal: null,
        valoresSolicitados: {},
        usuarioSolicitaNombre: "Jefatura",
        motivo: "QA",
    }) as AsistenciaSolicitud;
const props = () => ({
    requests: [request(1), request(2), request(3, false)],
    page: 1,
    totalPages: 2,
    total: 3,
    onPageChange: vi.fn(),
    onResolve: vi.fn(),
    onReviewed: vi.fn(),
});
afterEach(cleanup);
beforeEach(() => {
    vi.clearAllMocks();
    resolveSolicitud.mockResolvedValue({});
});
describe("Bandeja: selección masiva", () => {
    it("la consulta personal muestra decisiones sin permitir autoaprobación", () => {
        const value = props();
        value.requests = [
            { ...request(1), estadoSolicitud: "APROBADA", motivoResolucion: "Horario corregido" },
            { ...request(2), estadoSolicitud: "RECHAZADA", motivoResolucion: null },
            request(3),
        ];
        render(<AsistenciaSolicitudesTable {...value} readOnly />);
        expect(screen.getByText("Aprobado")).toBeInTheDocument();
        expect(screen.getByText("Rechazado")).toBeInTheDocument();
        expect(screen.getByText("Pendiente")).toBeInTheDocument();
        expect(screen.getByText("Horario corregido")).toBeInTheDocument();
        expect(screen.getByText("Sin observación de resolución")).toBeInTheDocument();
        expect(screen.getByText("Pendiente de revisión")).toBeInTheDocument();
        expect(screen.queryByRole("checkbox")).not.toBeInTheDocument();
        expect(screen.queryByRole("button", { name: /Aprobar|Rechazar/ })).not.toBeInTheDocument();
        expect(resolveSolicitud).not.toHaveBeenCalled();
    });
    it("deshabilita la revisión propia aun con permiso contradictorio", () => {
        const value = props();
        value.requests = [{ ...request(1), esSolicitudPropia: true }];
        render(<AsistenciaSolicitudesTable {...value} />);
        expect(screen.getByRole("checkbox", { name: /Persona 1/ })).toBeDisabled();
        expect(screen.getByRole("button", { name: "Aprobar" })).toBeDisabled();
        expect(screen.getByRole("button", { name: "Rechazar" })).toBeDisabled();
    });
    it("bloquea acciones de las filas conservadas durante una recarga", () => {
        render(<AsistenciaSolicitudesTable {...props()} isLoading />);
        expect(screen.getByRole("checkbox", { name: /Seleccionar todas/ })).toBeDisabled();
        expect(screen.getByRole("button", { name: "Aprobar seleccionadas 0" })).toBeDisabled();
        expect(screen.getAllByRole("button", { name: "Aprobar" }).every((button) => button.hasAttribute("disabled"))).toBe(true);
    });
    it("selecciona solo aprobables y permite deseleccionar sin escribir", () => {
        render(<AsistenciaSolicitudesTable {...props()} />);
        fireEvent.click(screen.getByRole("checkbox", { name: /Seleccionar todas/ }));
        expect(screen.getByRole("button", { name: "Aprobar seleccionadas 2" })).toBeTruthy();
        expect((screen.getByRole("checkbox", { name: /Persona 3/ }) as HTMLInputElement).disabled).toBe(true);
        fireEvent.click(screen.getByRole("button", { name: "Deseleccionar 2" }));
        expect((screen.getByRole("button", { name: "Aprobar seleccionadas 0" }) as HTMLButtonElement).disabled).toBe(true);
        expect(resolveSolicitud).not.toHaveBeenCalled();
    });
    it("exige confirmación y motivo antes de aprobar", async () => {
        const value = props();
        render(<AsistenciaSolicitudesTable {...value} />);
        fireEvent.click(screen.getByRole("checkbox", { name: /Seleccionar todas/ }));
        fireEvent.click(screen.getByRole("button", { name: "Aprobar seleccionadas 2" }));
        expect(resolveSolicitud).not.toHaveBeenCalled();
        expect((screen.getByRole("button", { name: "Confirmar aprobación" }) as HTMLButtonElement).disabled).toBe(true);
        fireEvent.change(screen.getByLabelText("Motivo de resolución"), { target: { value: "QA revisión" } });
        fireEvent.click(screen.getByRole("button", { name: "Confirmar aprobación" }));
        await waitFor(() => expect(value.onReviewed).toHaveBeenCalledOnce());
        expect(resolveSolicitud).toHaveBeenCalledTimes(2);
        expect(screen.getByRole("status").textContent).toContain("2 aprobada(s), 0 sin aprobar");
    });
    it("limpia la selección al paginar", () => {
        const value = props();
        render(<AsistenciaSolicitudesTable {...value} />);
        fireEvent.click(screen.getByRole("checkbox", { name: /Seleccionar todas/ }));
        fireEvent.click(screen.getByRole("button", { name: "Siguiente página" }));
        expect(value.onPageChange).toHaveBeenCalledWith(2);
        expect(screen.getByRole("button", { name: "Aprobar seleccionadas 0" })).toBeTruthy();
    });
    it("conserva seleccionada solo la fallida y muestra su error", async () => {
        resolveSolicitud.mockResolvedValueOnce({}).mockRejectedValueOnce(new Error("Período cerrado"));
        render(<AsistenciaSolicitudesTable {...props()} />);
        fireEvent.click(screen.getByRole("checkbox", { name: /Seleccionar todas/ }));
        fireEvent.click(screen.getByRole("button", { name: "Aprobar seleccionadas 2" }));
        fireEvent.change(screen.getByLabelText("Motivo de resolución"), { target: { value: "QA" } });
        fireEvent.click(screen.getByRole("button", { name: "Confirmar aprobación" }));
        expect((await screen.findByRole("alert", { hidden: true })).textContent).toContain("Persona 2: Período cerrado");
        expect(screen.getByRole("status").textContent).toContain("1 aprobada(s), 1 sin aprobar");
        expect((screen.getByRole("checkbox", { name: /Persona 1/ }) as HTMLInputElement).checked).toBe(false);
        expect((screen.getByRole("checkbox", { name: /Persona 2/ }) as HTMLInputElement).checked).toBe(true);
    });
});
