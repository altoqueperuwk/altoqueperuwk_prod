import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor, within } from "@testing-library/react";
import { MemoryRouter } from "react-router";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { PuntualidadPage } from "./puntualidad-page";
import type { PuntualidadItem } from "./puntualidad.service";

const mocks = vi.hoisted(() => ({ getMonth: vi.fn(), rpc: vi.fn(), profile: { isAdvisor: false, isFacturacion: false } }));
vi.mock("@/lib/supabase", () => ({ supabase: { rpc: mocks.rpc } }));
vi.mock("@/components/application/date-picker/month-picker", () => ({
    MonthPicker: ({ value, onChange }: { value: string; onChange: (v: string) => void }) => (
        <input aria-label="Mes" value={value} onChange={(event) => onChange(event.target.value)} />
    ),
}));
vi.mock("../shared/compensacion-perfil", () => ({ useCompensacionPerfil: () => mocks.profile }));
vi.mock("./puntualidad.service", () => ({ puntualidadService: mocks }));
vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: ReactNode }) => <main>{children}</main> }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));

vi.mock("@/components/base/select/select", () => {
    const Select = ({
        label,
        items,
        selectedKey,
        onSelectionChange,
        isDisabled,
    }: {
        label?: string;
        items: Array<{ id: string | number; label: string }>;
        selectedKey: string | number;
        onSelectionChange: (key: string) => void;
        isDisabled?: boolean;
    }) => (
        <label>
            {label}
            <select
                aria-label={label ?? "Filas por página"}
                value={selectedKey}
                disabled={isDisabled}
                onChange={(event) => onSelectionChange(event.target.value)}
            >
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
const fixture = (state: PuntualidadItem["estado"], name: string): PuntualidadItem => ({
    id_colaborador: name === "QA Ana" ? 1 : 2,
    nombre: name,
    documento: "99990001",
    sede: "Sede QA",
    cargo: "Atención al Cliente",
    estado: state,
    motivo: state === "PERDIDO" ? "Una tardanza mayor a 5 minutos hace perder el bono de todo el mes" : "Sin tardanzas",
    jornadas: 1,
    tardanzas: state === "PERDIDO" ? 1 : 0,
    minutos_tarde: state === "PERDIDO" ? 6 : 0,
    salidas_anticipadas: 0,
    minutos_salida_anticipada: 0,
    descuento_tardanzas: state === "PERDIDO" ? 6 : 0,
    descuento_salidas_anticipadas: 0,
    descuentos_sin_tarifa: 0,
    horarios: [{ entrada: "09:00", salida: "18:00" }],
    bono_referencia: 50,
    importe: state === "CONSERVA" ? 50 : 0,
    provisional: true,
    detalle_tardanzas:
        state === "PERDIDO"
            ? [{ fecha: "2026-10-01", entrada_programada: "2026-10-01T09:00:00-05:00", entrada_real: "2026-10-01T09:06:00-05:00", minutos: 6 }]
            : [],
});
const open = () =>
    render(
        <MemoryRouter>
            <PuntualidadPage />
        </MemoryRouter>,
    );
afterEach(() => {
    cleanup();
    vi.resetAllMocks();
    mocks.profile.isAdvisor = false;
    mocks.profile.isFacturacion = false;
});
beforeEach(() => {
    mocks.rpc.mockResolvedValue({ data: { items: [], total: 0 }, error: null });
});
it("ATC ve su seguimiento sin contadores de equipo ni buscador de terceros", async () => {
    mocks.profile.isAdvisor = true;
    mocks.getMonth.mockResolvedValue([fixture("PERDIDO", "QA Ana")]);
    open();
    await screen.findByText("QA Ana");
    expect(screen.getByRole("heading", { name: "Bono Puntualidad y Disciplina" })).toBeVisible();
    expect(screen.getByRole("heading", { name: "Puntualidad", level: 2 })).toBeVisible();
    expect(screen.getByRole("heading", { name: "Indisciplina Recurrente Activa" })).toBeVisible();
    expect(screen.getByRole("heading", { name: "Falta de Uniforme Completo" })).toBeVisible();
    expect(screen.queryByLabelText(/Buscar colaborador/)).toBeNull();
    expect(screen.queryByRole("combobox", { name: "Sede" })).toBeNull();
    expect(screen.queryByRole("combobox", { name: "Colaborador" })).toBeNull();
    await waitFor(() => expect(screen.getByRole("combobox", { name: "Estado" })).toBeVisible());
    expect(screen.queryByText("Conservan el bono")).toBeNull();
    expect(screen.getByRole("link", { name: "Ver mi asistencia" })).toHaveAttribute("href", "/compensaciones/asistencia");
    await waitFor(() => expect(screen.getByText("6 min")).toBeVisible());
});
it("Facturación consulta uniforme e indisciplina propios con sus códigos FAC", async () => {
    mocks.profile.isFacturacion = true;
    mocks.getMonth.mockResolvedValue([fixture("CONSERVA", "QA Facturación")]);
    open();
    await waitFor(() => expect(mocks.rpc).toHaveBeenCalledTimes(2));
    expect(mocks.rpc.mock.calls.map((call) => call[1].p_concepto).sort()).toEqual(["FAC_INDISCIPLINA", "FAC_UNIFORME"]);
    expect(mocks.rpc.mock.calls.every((call) => call[0] === "f_get_compensacion_mis_bonos_descuentos_detalle")).toBe(true);
    expect(screen.queryByRole("combobox", { name: "Colaborador" })).toBeNull();
});
it("muestra resultados sin reglas redundantes ni formulario manual", async () => {
    mocks.getMonth.mockResolvedValue([fixture("CONSERVA", "QA Ana"), fixture("PERDIDO", "QA Luis")]);
    open();
    await waitFor(() => expect(screen.getByText("QA Ana")).toBeVisible());
    await waitFor(() => expect(screen.getByText("QA Luis")).toBeVisible());
    expect(screen.getByText(/S\/\s*50\.00/)).toBeVisible();
    expect(screen.getAllByText(/S\/\s*0\.00/).length).toBeGreaterThan(0);
    expect(screen.queryByText("5 minutos de tolerancia para todos")).toBeNull();
    expect(screen.queryByRole("heading", { name: "Reglas de puntualidad" })).toBeNull();
    expect(screen.queryByRole("heading", { name: "Seguimiento mensual" })).toBeNull();
    const detail = screen.getByRole("button", { name: "Ver detalle de puntualidad de QA Luis" });
    expect(detail).toBeVisible();
    expect(document.querySelector("details")).toBeNull();
    expect(screen.queryByRole("button", { name: /Guardar|Aprobar|Enviar/ })).toBeNull();
    expect(screen.queryByRole("heading", { name: "Indisciplina Recurrente Activa" })).toBeNull();
    expect(mocks.rpc).not.toHaveBeenCalled();
    expect(screen.getByRole("link", { name: "Ver o importar asistencia" })).toHaveAttribute("href", "/compensaciones/asistencia");
});

it("ATC comparte mes y actualización en las tres tablas sin consultar colaboradores ajenos", async () => {
    mocks.profile.isAdvisor = true;
    mocks.getMonth.mockResolvedValue([fixture("CONSERVA", "QA Ana")]);
    open();
    await waitFor(() => expect(mocks.rpc).toHaveBeenCalledTimes(2));
    expect(mocks.rpc.mock.calls.map((call) => call[1].p_codigo).sort()).toEqual(["ATC_INDISCIPLINA", "ATC_UNIFORME"]);
    expect(screen.getAllByLabelText("Mes")).toHaveLength(1);
    fireEvent.change(screen.getByLabelText("Mes"), { target: { value: "2026-09" } });
    await waitFor(() => expect(mocks.getMonth).toHaveBeenLastCalledWith("2026-09"));
    await waitFor(() => expect(mocks.rpc).toHaveBeenCalledTimes(4));
    for (const call of mocks.rpc.mock.calls.slice(-2)) {
        expect(call[0]).toBe("f_get_compensacion_atc_descuentos");
        expect(call[1]).toMatchObject({ p_mes: "2026-09-01", p_pagina: 1, p_tamano: 20 });
        expect(call[1]).not.toHaveProperty("p_id_colaborador");
    }
    await waitFor(() => expect(screen.getByRole("button", { name: "Actualizar" })).not.toBeDisabled());
    fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
    await waitFor(() => expect(mocks.rpc).toHaveBeenCalledTimes(6));
    expect(mocks.getMonth).toHaveBeenCalledTimes(3);
});

it("un error de indisciplina no oculta los resultados de puntualidad ni uniforme", async () => {
    mocks.profile.isAdvisor = true;
    mocks.getMonth.mockResolvedValue([fixture("CONSERVA", "QA Ana")]);
    mocks.rpc.mockImplementation((_name: string, args: { p_codigo: string }) =>
        Promise.resolve(
            args.p_codigo === "ATC_INDISCIPLINA"
                ? { data: null, error: { message: "Indisciplina no disponible" } }
                : {
                      data: { items: [{ id: 1, fecha: "2026-10-01T14:00:00Z", motivo: "Uniforme QA", estado: "APROBADO", importe: 10 }], total: 1 },
                      error: null,
                  },
        ),
    );
    open();
    await waitFor(() => expect(screen.getByText("QA Ana")).toBeVisible());
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Indisciplina no disponible");
    await waitFor(() => expect(screen.getByText("Uniforme QA")).toBeVisible());
    expect(screen.queryByRole("button", { name: /Guardar|Aprobar|Enviar/ })).toBeNull();
});

it("las tablas de indisciplina y uniforme tienen paginación independiente", async () => {
    mocks.profile.isAdvisor = true;
    mocks.getMonth.mockResolvedValue([fixture("CONSERVA", "QA Ana")]);
    mocks.rpc.mockResolvedValue({
        data: { items: [{ id: 1, fecha: "2026-10-01T14:00:00Z", motivo: "QA", estado: "PENDIENTE", importe: null }], total: 40 },
        error: null,
    });
    open();
    await waitFor(() => expect(mocks.rpc).toHaveBeenCalledTimes(2));
    const discipline = screen.getByRole("region", { name: "Indisciplina Recurrente Activa" });
    const uniform = screen.getByRole("region", { name: "Falta de Uniforme Completo" });
    await waitFor(() => expect(within(discipline).getByRole("button", { name: "Página siguiente" })).not.toBeDisabled());
    fireEvent.click(within(discipline).getByRole("button", { name: "Página siguiente" }));
    await waitFor(() =>
        expect(mocks.rpc).toHaveBeenLastCalledWith("f_get_compensacion_atc_descuentos", expect.objectContaining({ p_codigo: "ATC_INDISCIPLINA", p_pagina: 2 })),
    );
    expect(mocks.rpc.mock.calls.filter((call) => call[1].p_codigo === "ATC_UNIFORME")).toHaveLength(1);
    await waitFor(() => expect(within(uniform).getByText("Página 1 de 2")).toBeVisible());
});
it("combina sede, colaborador y estado sin consultar de nuevo y limpia colaborador al cambiar sede", async () => {
    mocks.getMonth.mockResolvedValue([
        fixture("CONSERVA", "QA Ana"),
        fixture("PERDIDO", "QA Luis"),
        { ...fixture("CONSERVA", "QA Sur"), id_colaborador: 3, sede: "Sede Sur" },
    ]);
    open();
    await screen.findByText("QA Ana");
    fireEvent.change(screen.getByRole("combobox", { name: "Sede" }), { target: { value: "Sede QA" } });
    expect(screen.queryByRole("option", { name: /QA Sur/ })).toBeNull();
    fireEvent.change(screen.getByRole("combobox", { name: "Colaborador" }), { target: { value: "2" } });
    fireEvent.change(screen.getByRole("combobox", { name: "Estado" }), { target: { value: "PERDIDO" } });
    await waitFor(() => expect(screen.queryByText("QA Ana")).toBeNull());
    expect(screen.getByText("QA Luis")).toBeVisible();
    fireEvent.change(screen.getByRole("combobox", { name: "Estado" }), { target: { value: "CONSERVA" } });
    await waitFor(() => expect(screen.getByText("No hay colaboradores para este mes")).toBeVisible());
    fireEvent.change(screen.getByRole("combobox", { name: "Sede" }), { target: { value: "Sede Sur" } });
    expect(screen.getByRole("combobox", { name: "Colaborador" })).toHaveValue("0");
    await waitFor(() => expect(screen.getByText("QA Sur")).toBeVisible());
    expect(mocks.getMonth).toHaveBeenCalledTimes(1);
});
it("no muestra dinero ganado si faltan asistencias", async () => {
    mocks.getMonth.mockResolvedValue([fixture("SIN_DATOS", "QA Ana")]);
    open();
    await waitFor(() => expect(within(screen.getByRole("table")).getByText("Pendiente")).toBeVisible());
    expect(screen.getByText("Por evaluar", { selector: "span" })).toBeVisible();
    expect(screen.queryByText(/^S\/\s*0\.00$/)).toBeNull();
});
it("resume dos tardanzas, minutos y salida anticipada en una sola fila", async () => {
    mocks.getMonth.mockResolvedValue([
        {
            ...fixture("PERDIDO", "QA Ana"),
            tardanzas: 2,
            minutos_tarde: 14,
            descuento_tardanzas: 14,
            salidas_anticipadas: 1,
            minutos_salida_anticipada: 1,
            descuento_salidas_anticipadas: 1,
        },
    ]);
    open();
    await waitFor(() => expect(screen.getByText("QA Ana")).toBeVisible());
    expect(screen.getAllByText("QA Ana")).toHaveLength(1);
    expect(screen.getByText("2 tardanzas")).toBeVisible();
    expect(screen.getByText("14 min")).toBeVisible();
    expect(screen.getByText(/−S\/\s*14\.00/)).toBeVisible();
    expect(screen.getByText("1 min · 1 salida")).toBeVisible();
    expect(screen.getByText(/−S\/\s*1\.00/)).toBeVisible();
    expect(screen.getByText("09:00–18:00")).toBeVisible();
    expect(screen.getByText("Monto")).toBeVisible();
});
it("advierte cuando hay minutos sin una tarifa configurada", async () => {
    mocks.getMonth.mockResolvedValue([{ ...fixture("PERDIDO", "QA Ana"), descuentos_sin_tarifa: 1 }]);
    open();
    await waitFor(() => expect(screen.getByText(/Descuento pendiente: falta configurar/)).toBeVisible());
});
it("muestra errores del servidor y permite reintentar", async () => {
    mocks.getMonth.mockRejectedValueOnce(new Error("Error QA de consulta")).mockResolvedValueOnce([fixture("CONSERVA", "QA Ana")]);
    open();
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Error QA de consulta");
    fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
    await waitFor(() => expect(screen.getByText("QA Ana")).toBeVisible());
    expect(screen.queryByRole("alert", { hidden: true })).toBeNull();
});

it("Limpiar restablece mes, sede, colaborador y estado sin cambiar la consulta autorizada", async () => {
    mocks.getMonth.mockResolvedValue([fixture("CONSERVA", "QA Ana"), fixture("PERDIDO", "QA Luis")]);
    open();
    await screen.findByText("QA Ana");
    const initialMonth = (screen.getByLabelText("Mes") as HTMLInputElement).value;
    fireEvent.change(screen.getByLabelText("Mes"), { target: { value: "2026-01" } });
    await waitFor(() => expect(mocks.getMonth).toHaveBeenLastCalledWith("2026-01"));
    await waitFor(() => expect(screen.getByRole("button", { name: "Limpiar" })).toBeEnabled());
    fireEvent.change(screen.getByRole("combobox", { name: "Sede" }), { target: { value: "Sede QA" } });
    fireEvent.change(screen.getByRole("combobox", { name: "Colaborador" }), { target: { value: "2" } });
    fireEvent.change(screen.getByRole("combobox", { name: "Estado" }), { target: { value: "PERDIDO" } });
    fireEvent.click(screen.getByRole("button", { name: "Limpiar" }));
    await waitFor(() => expect(mocks.getMonth).toHaveBeenLastCalledWith(initialMonth));
    expect(screen.getByLabelText("Mes")).toHaveValue(initialMonth);
    expect(screen.getByRole("combobox", { name: "Sede" })).toHaveValue("");
    expect(screen.getByRole("combobox", { name: "Colaborador" })).toHaveValue("0");
    expect(screen.getByRole("combobox", { name: "Estado" })).toHaveValue("");
    await waitFor(() => expect(screen.getByText("QA Ana")).toBeVisible());
    expect(mocks.rpc).not.toHaveBeenCalled();
});

it("normaliza el nombre de la fila conservando el original y el documento", async () => {
    mocks.getMonth.mockResolvedValue([fixture("CONSERVA", "EQUIPO DEMOSTRACIÓN")]);
    open();
    expect(await screen.findByText("Equipo Demostración")).toHaveAttribute("title", "EQUIPO DEMOSTRACIÓN");
    expect(screen.getByText("99990001")).toBeInTheDocument();
});
