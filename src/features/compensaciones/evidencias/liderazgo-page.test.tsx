import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor, within } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { LiderazgoPage } from "./liderazgo-page";
import type { LiderazgoResult } from "./liderazgo.service";

const mocks = vi.hoisted(() => ({ getMonth: vi.fn(), saveTeam: vi.fn(), role: 1 }));
vi.mock("./liderazgo.service", () => ({ liderazgoService: mocks }));
vi.mock("./tarjeta-tercero-form", () => ({ fechaLima: () => "2026-10-23" }));
vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: ReactNode }) => <main>{children}</main> }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));

vi.mock("@/providers/auth-provider", () => ({
    useOptionalAuth: () => ({ businessUser: { id: "7", id_rol: mocks.role } }),
    isAdministrator: (user: { id_rol?: number } | undefined) => user?.id_rol === 1,
}));
vi.mock("@/components/base/select/select", () => {
    const Select = ({
        label,
        items,
        selectedKey,
        onSelectionChange,
    }: {
        label?: string;
        items: Array<{ id: number | string; label: string }>;
        selectedKey: number | string;
        onSelectionChange: (key: string) => void;
    }) => (
        <label>
            {label}
            <select aria-label={label ?? "Filas"} value={selectedKey ?? ""} onChange={(event) => onSelectionChange(event.target.value)}>
                {items.map((item) => (
                    <option key={item.id} value={item.id}>
                        {item.label}
                    </option>
                ))}
            </select>
        </label>
    );
    Select.Item = () => null;
    return { Select };
});
const fixture = (): LiderazgoResult => ({
    estado: "CALCULADO",
    mes: "2026-10-01",
    mes_fuente: "2026-09-01",
    id_jefe: 7,
    tarifa: 30,
    importe: 60,
    total_equipo: 3,
    elegibles: 2,
    miembros: [
        {
            id: 1,
            nombre: "Asesora QA",
            documento: "12345678",
            estado: "ELEGIBLE",
            motivo: "Puntualidad confirmada",
            bono_puntualidad: 50,
            id_liquidacion_fuente: 1,
            fecha_desde: "2026-09-01",
            fecha_hasta: null,
        },
    ],
    bloqueos: [],
    jefes: [{ id: 7, nombre: "Jefe QA", documento: "11112222" }],
    personas: [{ id: 1, nombre: "Asesora QA", documento: "12345678" }],
    puede_configurar: true,
});
beforeEach(() => {
    vi.clearAllMocks();
    mocks.role = 1;
    mocks.getMonth.mockResolvedValue(fixture());
    mocks.saveTeam.mockResolvedValue({});
});
afterEach(cleanup);
it("consulta el mes anterior y muestra el importe sin registro ni validacion manual", async () => {
    render(<LiderazgoPage />);
    await waitFor(() => expect(screen.getByText("Asesora QA")).toBeVisible());
    expect(screen.getByText(/setiembre de 2026|septiembre de 2026/)).toBeVisible();
    expect(screen.getByText(/S\/\s*60\.00/)).toBeVisible();
    expect(screen.queryByRole("button", { name: /Guardar borrador|Guardar y enviar|Validar|Aprobar/ })).toBeNull();
    expect(mocks.saveTeam).not.toHaveBeenCalled();
    expect(mocks.getMonth).toHaveBeenCalledWith("2026-10", 0);
});
it("no comunica cero ganado cuando falta confirmar la fuente", async () => {
    const value = fixture();
    value.importe = null;
    value.estado = "PENDIENTE";
    value.bloqueos = [{ codigo: "FUENTE", mensaje: "Falta confirmar el sueldo anterior" }];
    mocks.getMonth.mockResolvedValue(value);
    render(<LiderazgoPage />);
    await waitFor(() => expect(screen.getByText("Falta confirmar el sueldo anterior.")).toBeVisible());
    expect(screen.getByText("Por confirmar")).toBeVisible();
});
it("muestra seguimiento del mes, colaborador y fecha que hicieron perder su aporte", async () => {
    const value = fixture();
    value.seguimiento = {
        ...value,
        mes_fuente: "2026-10-01",
        estado: "PROVISIONAL",
        importe: 30,
        elegibles: 1,
        perdidos: 1,
        pendientes: 0,
        fecha_corte: "2026-10-23",
        actualizado_en: "2026-10-23T12:00:00Z",
        provisional: true,
        miembros: [
            {
                ...value.miembros[0],
                estado: "NO_ELEGIBLE",
                motivo: "Pierde su aporte por incumplimiento",
                causas: [{ tipo: "TARDANZA", fecha: "2026-10-15", detalle: "Tardanza mayor a la tolerancia", minutos: 8 }],
            },
        ],
    };
    mocks.getMonth.mockResolvedValue(value);
    render(<LiderazgoPage />);
    await waitFor(() => expect(screen.getByText("Asesora QA")).toBeVisible());
    expect(screen.getByRole("heading", { name: "Bono Provisional" })).toBeVisible();
    expect(screen.getByText(/15\/10\/2026.*Tardanza mayor/)).toBeVisible();
    expect(within(screen.getByRole("table")).getByText("No cumple")).toBeVisible();
    fireEvent.change(screen.getByRole("combobox", { name: "Vista" }), { target: { value: "confirmado" } });
    expect(screen.getByRole("heading", { name: "Bono Liderazgo" })).toBeVisible();
    expect(screen.getByText(/setiembre de 2026|septiembre de 2026/)).toBeVisible();
    expect(screen.queryByText(/15\/10\/2026.*Tardanza mayor/)).toBeNull();
});
it("vuelve a consultar automáticamente al regresar a la página", async () => {
    render(<LiderazgoPage />);
    await screen.findByText("Asesora QA");
    const previous = mocks.getMonth.mock.calls.length;
    fireEvent(window, new Event("focus"));
    await waitFor(() => expect(mocks.getMonth).toHaveBeenCalledTimes(previous + 1));
});
it("el jefe consulta su equipo sin controles de configuracion ni otros jefes", async () => {
    mocks.role = 3;
    const value = fixture();
    value.puede_configurar = false;
    value.personas = [];
    mocks.getMonth.mockResolvedValue(value);
    render(<LiderazgoPage />);
    await screen.findByText("Asesora QA");
    expect(screen.queryByRole("combobox", { name: "Jefe de Sede" })).toBeNull();
    expect(screen.queryByRole("button", { name: "Configurar equipo" })).toBeNull();
});
it("administración selecciona al jefe sin configurar manualmente el equipo automático", async () => {
    mocks.getMonth.mockResolvedValue({ ...fixture(), equipo_automatico: true, puede_configurar: false, personas: [] });
    render(<LiderazgoPage />);
    await screen.findByText("Asesora QA");
    expect(screen.getByRole("combobox", { name: "Jefe de Sede" })).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: "Configurar equipo" })).toBeNull();
    expect(mocks.saveTeam).not.toHaveBeenCalled();
});
it("configurar equipo es explicito y no guarda al abrir o cancelar", async () => {
    render(<LiderazgoPage />);
    fireEvent.click(await screen.findByRole("button", { name: "Configurar equipo" }));
    expect(screen.getByText(/No registra un bono manual/)).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Cancelar" }));
    expect(mocks.saveTeam).not.toHaveBeenCalled();
});
it("guarda relacion con vigencia de fuente y una sola solicitud", async () => {
    render(<LiderazgoPage />);
    fireEvent.click(await screen.findByRole("button", { name: "Configurar equipo" }));
    fireEvent.change(screen.getByRole("combobox", { name: "Colaborador del equipo" }), { target: { value: "1" } });
    fireEvent.click(screen.getByRole("button", { name: "Guardar equipo" }));
    await waitFor(() => expect(mocks.saveTeam).toHaveBeenCalledWith(7, 1, "2026-09", ""));
    await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("success", "Asignación del equipo guardada."));
});
it("rol 3 no configura aunque la respuesta incluya puede_configurar", async () => {
    mocks.role = 3;
    render(<LiderazgoPage />);
    await screen.findByText("Asesora QA");
    expect(screen.getByRole("heading", { level: 1, name: "Liderazgo" })).toBeVisible();
    expect(screen.getByRole("heading", { name: "Bono Liderazgo" })).toBeVisible();
    await waitFor(() => expect(screen.getByText("Puntualidad confirmada")).toBeVisible());
    expect(screen.queryByRole("combobox", { name: "Jefe de Sede" })).toBeNull();
    expect(screen.queryByRole("button", { name: "Configurar equipo" })).toBeNull();
    expect(mocks.saveTeam).not.toHaveBeenCalled();
});
it("limpia el filtro de estado y conserva los importes de la consulta", async () => {
    render(<LiderazgoPage />);
    await screen.findByText("Asesora QA");
    fireEvent.change(screen.getByRole("combobox", { name: "Estado" }), { target: { value: "PENDIENTE" } });
    await waitFor(() => expect(screen.queryByText("Asesora QA")).toBeNull());
    fireEvent.click(screen.getByRole("button", { name: "Limpiar" }));
    await waitFor(() => expect(screen.getByText("Asesora QA")).toBeVisible());
    expect(screen.getByText(/S\/\s*60\.00/)).toBeVisible();
});
it("permite reintentar una consulta fallida sin presentar cero como resultado", async () => {
    mocks.getMonth.mockRejectedValueOnce({ message: "Sin acceso" });
    render(<LiderazgoPage />);
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Sin acceso");
    expect(screen.queryByText(/S\/\s*0\.00/)).toBeNull();
    fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
    await waitFor(() => expect(screen.getByText("Asesora QA")).toBeVisible());
    expect(screen.queryByRole("alert", { hidden: true })).toBeNull();
});
it("un fallo al guardar mantiene la asignación abierta y permite reintentar", async () => {
    mocks.saveTeam.mockRejectedValueOnce({ message: "Vigencia en conflicto" });
    render(<LiderazgoPage />);
    fireEvent.click(await screen.findByRole("button", { name: "Configurar equipo" }));
    fireEvent.change(screen.getByRole("combobox", { name: "Colaborador del equipo" }), { target: { value: "1" } });
    fireEvent.click(screen.getByRole("button", { name: "Guardar equipo" }));
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Vigencia en conflicto");
    expect(alertSpy).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", { name: "Guardar equipo" }));
    await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("success", "Asignación del equipo guardada."));
});
it("un error de permisos no muestra un bono ni un guardado exitoso", async () => {
    mocks.getMonth.mockRejectedValueOnce({ message: "Sin acceso" });
    render(<LiderazgoPage />);
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Sin acceso");
    expect(screen.queryByRole("button", { name: "Configurar equipo" })).toBeNull();
});
