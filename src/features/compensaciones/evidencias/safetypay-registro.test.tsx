import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { SafetyPayRegistro, SafetyPayRegistroForm } from "./safetypay-registro";

const mocks = vi.hoisted(() => ({ context: vi.fn(), register: vi.fn(), list: vi.fn(), update: vi.fn() }));
vi.mock("../shared/compensacion-date-picker", () => ({
    CompensacionDatePicker: ({
        label,
        value,
        onChange,
        isDisabled,
    }: {
        label: string;
        value: string;
        onChange: (value: string) => void;
        isDisabled?: boolean;
    }) => <input aria-label={label} type="date" value={value} disabled={isDisabled} onChange={(event) => onChange(event.target.value)} />,
}));
vi.mock("./safetypay-registro.service", () => ({ safetypayRegistroService: mocks }));
vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <section>{children}</section> }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));

afterEach(() => {
    cleanup();
    vi.resetAllMocks();
});
const setup = async () => {
    mocks.context.mockResolvedValue({ comunidades: [{ id: 1, nombre: "ATK1" }] });
    mocks.list.mockResolvedValue({ items: [], total: 0 });
    const saved = vi.fn();
    render(<SafetyPayRegistro month="2026-10" refresh={0} onSaved={saved} />);
    expect(screen.queryByRole("button", { name: "Registrar SafetyPay" })).toBeNull();
    expect(screen.queryByRole("dialog")).toBeNull();
    await waitFor(() => expect(screen.queryByText("Cargando comunidades…")).toBeNull());
    return saved;
};
it("registra desde el formulario visible de Meta SafetyPay y lo reinicia sin cerrarlo", async () => {
    const saved = await setup();
    mocks.register.mockResolvedValue({ id: 97 });
    fireEvent.change(screen.getByRole("textbox", { name: /Operación/ }), { target: { value: "00555701" } });
    fireEvent.change(screen.getByPlaceholderText("DNI 8 dígitos"), { target: { value: "75530746" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Monto/ }), { target: { value: "250,50" } });
    fireEvent.change(screen.getByLabelText(/Fecha de depósito/), { target: { value: "2026-10-18" } });
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    await waitFor(() =>
        expect(mocks.register).toHaveBeenCalledWith({
            codigo: "00555701",
            documento: "75530746",
            tipoDocumento: 1,
            monto: 250.5,
            comunidad: 1,
            fechaDeposito: "2026-10-18",
        }),
    );
    expect(saved).toHaveBeenCalledWith("2026-10-18");
    await waitFor(() => expect(screen.getByText(/SafetyPay registrada. Pendiente/)).toBeVisible());
    expect(screen.getByRole("textbox", { name: /Operación/ })).toHaveValue("");
    expect(screen.queryByLabelText(/Código cliente/)).toBeNull();
});
it("conserva el formulario y sus datos ante una operación duplicada", async () => {
    await setup();
    mocks.register.mockRejectedValue(new Error("Operacion duplicada"));
    fireEvent.change(screen.getByRole("textbox", { name: /Operación/ }), { target: { value: "00555701" } });
    fireEvent.change(screen.getByPlaceholderText("DNI 8 dígitos"), { target: { value: "75530746" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Monto/ }), { target: { value: "100" } });
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Operacion duplicada");
    expect(screen.getByRole("textbox", { name: /Operación/ })).toHaveValue("00555701");
});
it("valida los campos antes de registrar", async () => {
    await setup();
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Ingresa el código");
    expect(mocks.register).not.toHaveBeenCalled();
});
it("conserva codigo cliente, tarjeta y banco al registrar en el mismo flujo operativo", async () => {
    mocks.context.mockResolvedValue({ comunidades: [{ id: 1, nombre: "ATK1" }] });
    mocks.register.mockResolvedValue({ id: 97 });
    const saved = vi.fn();
    render(<SafetyPayRegistroForm full onSaved={saved} />);
    await waitFor(() => expect(screen.queryByText("Cargando comunidades…")).toBeNull());
    fireEvent.change(screen.getByRole("textbox", { name: /Operación/ }), { target: { value: "OP-SAFETY-1" } });
    fireEvent.change(screen.getByPlaceholderText("DNI 8 dígitos"), { target: { value: "99995301" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Código cliente/ }), { target: { value: "001234" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Tarjeta/ }), { target: { value: "0001" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Monto/ }), { target: { value: "500" } });
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    await waitFor(() => expect(saved).toHaveBeenCalled());
    expect(mocks.register).toHaveBeenCalledWith(
        expect.objectContaining({ codigo: "OP-SAFETY-1", codigoCliente: "001234", tarjeta: "0001", banco: "CMR", monto: 500 }),
    );
});
it.each(["100000", "100000.01", "0"])("rechaza el monto fuera del rango: %s", async (amount) => {
    await setup();
    fireEvent.change(screen.getByRole("textbox", { name: /Operación/ }), { target: { value: "0126296481558758" } });
    fireEvent.change(screen.getByPlaceholderText("DNI 8 dígitos"), { target: { value: "70176064" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Monto/ }), { target: { value: amount } });
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("menor a S/ 100,000.00");
    expect(mocks.register).not.toHaveBeenCalled();
});
it("precarga todos los campos y edita el mismo id sin registrar otra operación", async () => {
    mocks.context.mockResolvedValue({
        comunidades: [
            { id: 1, nombre: "ATK1" },
            { id: 2, nombre: "ATK2" },
        ],
    });
    mocks.update.mockResolvedValue({ id: 7 });
    const saved = vi.fn();
    render(
        <SafetyPayRegistroForm
            full
            initial={{
                id: 7,
                operacion: "0126296481558758",
                documento: "70176064",
                codigo_cliente: "481558",
                tarjeta: "4521",
                banco: "IO",
                codigo: "ATK1",
                monto: 500,
                fecha: "2026-10-25T15:30:00Z",
                estado: "Pendiente",
                cliente: "QA",
                colaborador: "QA",
                duplicado: false,
                id_comunidad: 1,
                tipo_documento: 1,
            }}
            onSaved={saved}
        />,
    );
    await waitFor(() => expect(screen.queryByText("Cargando comunidades…")).toBeNull());
    expect(screen.getByRole("textbox", { name: /Operación/ })).toHaveValue("0126296481558758");
    expect(screen.getByPlaceholderText("DNI 8 dígitos")).toHaveValue("70176064");
    expect(screen.getByRole("textbox", { name: /Código cliente/ })).toHaveValue("481558");
    expect(screen.getByRole("textbox", { name: /Tarjeta/ })).toHaveValue("4521");
    fireEvent.change(screen.getByRole("textbox", { name: /Operación/ }), { target: { value: "0126296481558759" } });
    fireEvent.change(screen.getByPlaceholderText("DNI 8 dígitos"), { target: { value: "70176065" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Código cliente/ }), { target: { value: "000001" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Tarjeta/ }), { target: { value: "0002" } });
    fireEvent.change(screen.getByRole("textbox", { name: /Monto/ }), { target: { value: "99999.99" } });
    fireEvent.change(screen.getByLabelText(/Fecha de depósito/), { target: { value: "2026-10-26" } });
    fireEvent.click(screen.getByRole("button", { name: /Banco/ }));
    fireEvent.click(await screen.findByRole("option", { name: "IBK" }));
    fireEvent.click(screen.getByRole("button", { name: /Comunidad/ }));
    fireEvent.click(await screen.findByRole("option", { name: "ATK2" }));
    fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
    await waitFor(() => expect(saved).toHaveBeenCalledWith("2026-10-26"));
    expect(mocks.update).toHaveBeenCalledWith(
        7,
        expect.objectContaining({
            codigo: "0126296481558759",
            documento: "70176065",
            codigoCliente: "000001",
            tarjeta: "0002",
            banco: "IBK",
            monto: 99999.99,
            comunidad: 2,
            fechaDeposito: "2026-10-26",
        }),
    );
    expect(mocks.register).not.toHaveBeenCalled();
});

it("permite reintentar la configuración sin perder lo escrito ni registrar", async () => {
    mocks.context.mockRejectedValueOnce(new Error("Sin acceso a configuración")).mockResolvedValueOnce({ comunidades: [{ id: 1, nombre: "ATK1" }] });
    render(<SafetyPayRegistroForm full onSaved={vi.fn()} />);
    fireEvent.change(screen.getByRole("textbox", { name: /Operación/ }), { target: { value: "00001234" } });
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Sin acceso a configuración");
    expect(screen.getByRole("button", { name: "Guardar" })).toBeDisabled();
    fireEvent.click(screen.getByRole("button", { name: "Reintentar" }));
    await waitFor(() => expect(screen.getByRole("button", { name: "Guardar" })).not.toBeDisabled());
    expect(screen.getByRole("textbox", { name: /Operación/ })).toHaveValue("00001234");
    expect(screen.queryByRole("alert", { hidden: true })).toBeNull();
    expect(mocks.register).not.toHaveBeenCalled();
});
