import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { ColaboradorPopup } from "./colaborador-popup";
import type { Colaborador } from "./colaboradores.types";

const mocks = vi.hoisted(() => ({ create: vi.fn(), update: vi.fn(), users: vi.fn(), money: vi.fn(), accounts: vi.fn(), assignments: vi.fn() }));
vi.mock("./colaboradores.service", () => ({
    colaboradoresService: {
        create: mocks.create,
        update: mocks.update,
        getEligibleUsers: mocks.users,
        getImportes: mocks.money,
        getAccounts: mocks.accounts,
        getAssignments: mocks.assignments,
    },
}));

vi.mock("@/providers/session-cache-provider", () => ({
    useSessionCache: () => ({
        bancos: [{ id: 1, nombre: "BCP" }],
        estados: [
            { id: 1, nombre: "Activo" },
            { id: 2, nombre: "Inactivo" },
        ],
    }),
}));
vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div role="dialog">{children}</div> }));
vi.mock("@/components/base/select/select", () => {
    const Select = Object.assign(
        ({
            label,
            items,
            selectedKey,
            onSelectionChange,
            isDisabled,
            "aria-label": ariaLabel,
        }: {
            label?: string;
            "aria-label"?: string;
            items: Array<{ id: string | number; label: string }>;
            selectedKey: string | number;
            onSelectionChange: (key: string) => void;
            isDisabled: boolean;
        }) => (
            <label>
                {label}
                <select aria-label={ariaLabel ?? label} value={selectedKey ?? ""} onChange={(e) => onSelectionChange(e.target.value)} disabled={isDisabled}>
                    <option value="">Selecciona</option>
                    {items.map((i) => (
                        <option key={i.id} value={i.id}>
                            {i.label}
                        </option>
                    ))}
                </select>
            </label>
        ),
        { Item: () => null },
    );
    return { Select };
});

const catalog = [{ id: 1, nombre: "General", codigo: "PLAN_COMPENSACIONES_GENERAL" }];
const props = { isOpen: true, onClose: vi.fn(), onSave: vi.fn(), item: null, cargos: catalog, jornadas: catalog, planes: catalog, sucursales: catalog };
const edited = {
    id: 7,
    idUsuario: 9,
    nombreCompleto: "María Del Carmen Rojas",
    nombres: "María Del Carmen",
    apellidoPaterno: "Rojas",
    apellidoMaterno: "",
    numeroDocumento: "12345678",
    tipoDocumento: "DNI",
    fechaIngreso: "2026-10-01",
    motivoCese: "",
    idEstado: 1,
} as Colaborador;
beforeEach(() => {
    vi.clearAllMocks();
    mocks.money.mockResolvedValue({ puede_personalizar: false });
    mocks.users.mockResolvedValue([{ id: 9, nombre: "María Del Carmen Rojas", username: "maria", email: "correo-invalido", idSucursal: 1 }]);
    mocks.create.mockResolvedValue({ id: 7 });
    mocks.update.mockResolvedValue({ id: 7 });
    mocks.accounts.mockResolvedValue([]);
    mocks.assignments.mockResolvedValue([]);
});
afterEach(cleanup);
describe("Ficha simple del colaborador", () => {
    it("no descarta una cuenta nueva escrita sin agregarla a los registros", async () => {
        render(<ColaboradorPopup {...props} item={edited} />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Agregar Cuenta Depósito" }).hasAttribute("disabled")).toBe(false));
        fireEvent.click(screen.getByRole("button", { name: "Agregar Cuenta Depósito" }));
        fireEvent.change(screen.getByLabelText("Banco"), { target: { value: "1" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar Cuentas" }));
        expect(alertSpy).toHaveBeenCalledWith("validation", "Agrega la nueva cuenta o guarda la fila en edición antes de confirmar.");
        expect(screen.getByLabelText("Banco")).toBeTruthy();
        expect(mocks.update).not.toHaveBeenCalled();
    });
    it("permite cancelar la edicion de una fila sin cambiar la cuenta guardada", async () => {
        mocks.accounts.mockResolvedValue([{ id: 11, idBanco: 1, tipoCuenta: "AHORROS", numeroCuenta: "****1234", esPrincipal: true }]);
        render(<ColaboradorPopup {...props} item={edited} />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Agregar Cuenta Depósito" }).hasAttribute("disabled")).toBe(false));
        fireEvent.click(screen.getByRole("button", { name: "Agregar Cuenta Depósito" }));
        fireEvent.click(screen.getByRole("button", { name: "Editar Cuenta 1" }));
        fireEvent.change(screen.getByRole("textbox", { name: /Nro. de Cuenta 1/ }), { target: { value: "987654321" } });
        fireEvent.click(screen.getByRole("button", { name: "Cancelar Edición de Cuenta 1" }));
        expect(screen.getByText("****1234")).toBeTruthy();
        fireEvent.click(screen.getByRole("button", { name: "Guardar Cuentas" }));
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() => expect(mocks.update).toHaveBeenCalledWith(7, expect.objectContaining({ cuentas: [] })));
    });
    it("bloquea el cambio de usuario al editar y conserva el vinculo original", async () => {
        mocks.users.mockResolvedValue([
            { id: 9, nombre: "Original" },
            { id: 10, nombre: "Otro" },
        ]);
        render(<ColaboradorPopup {...props} item={edited} />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Guardar" }).hasAttribute("disabled")).toBe(false));
        const user = screen.getByLabelText("Usuario del Sistema") as HTMLSelectElement;
        expect(user.disabled).toBe(true);
        fireEvent.change(user, { target: { value: "10" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() => expect(mocks.update).toHaveBeenCalledWith(7, expect.objectContaining({ idUsuario: 9 })));
    });
    it("retira cuentas existentes con confirmacion sin persistir antes de guardar la ficha", async () => {
        mocks.accounts.mockResolvedValue([{ id: 11, idBanco: 1, tipoCuenta: "AHORROS", numeroCuenta: "****1234", esPrincipal: true }]);
        render(<ColaboradorPopup {...props} item={edited} />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Agregar Cuenta Depósito" }).hasAttribute("disabled")).toBe(false));
        const principal = screen.getByRole("textbox", { name: /^Cuenta Principal/ }) as HTMLInputElement;
        expect(principal.value).toBe("****1234");
        expect(principal.readOnly).toBe(true);
        fireEvent.click(screen.getByRole("button", { name: "Agregar Cuenta Depósito" }));
        fireEvent.click(screen.getByRole("button", { name: "Quitar Cuenta 1" }));
        expect(screen.getByLabelText("Confirmar quitar cuenta")).toBeTruthy();
        fireEvent.click(screen.getByRole("button", { name: "Confirmar Quitar Cuenta" }));
        fireEvent.click(screen.getByRole("button", { name: "Guardar Cuentas" }));
        expect(principal.value).toBe("");
        expect(mocks.update).not.toHaveBeenCalled();
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() =>
            expect(mocks.update).toHaveBeenCalledWith(
                7,
                expect.objectContaining({ cuentas: [expect.objectContaining({ id: 11, eliminar: true, esPrincipal: false })] }),
            ),
        );
    });
    it("edita horario y cuentas desde la misma ficha y confirma una sola vez", async () => {
        mocks.assignments.mockResolvedValue([{ esVigente: true, idCargo: 1, idSucursal: 1, idJornada: 1, idPlan: 1, modalidad: "REMOTO" }]);
        render(<ColaboradorPopup {...props} item={edited} />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Guardar" }).hasAttribute("disabled")).toBe(false));
        expect((screen.getByLabelText("Modalidad") as HTMLSelectElement).value).toBe("REMOTO");
        fireEvent.click(screen.getByRole("button", { name: "Agregar Cuenta Depósito" }));
        fireEvent.change(screen.getByLabelText("Banco"), { target: { value: "1" } });
        fireEvent.change(screen.getByRole("textbox", { name: /^Nro. de Cuenta/ }), { target: { value: "00123456789" } });
        fireEvent.click(screen.getByRole("button", { name: "Agregar" }));
        expect(mocks.update).not.toHaveBeenCalled();
        fireEvent.click(screen.getByRole("button", { name: "Guardar Cuentas" }));
        expect(mocks.update).not.toHaveBeenCalled();
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() =>
            expect(mocks.update).toHaveBeenCalledExactlyOnceWith(
                7,
                expect.objectContaining({
                    modalidad: "REMOTO",
                    idJornada: 1,
                    cuentas: [expect.objectContaining({ idBanco: 1, numeroCuenta: "00123456789", esPrincipal: true })],
                }),
            ),
        );
    });
    it("cancelar no persiste cuentas nuevas", async () => {
        render(<ColaboradorPopup {...props} item={edited} />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Agregar Cuenta Depósito" }).hasAttribute("disabled")).toBe(false));
        fireEvent.click(screen.getByRole("button", { name: "Agregar Cuenta Depósito" }));
        fireEvent.change(screen.getByLabelText("Banco"), { target: { value: "1" } });
        fireEvent.change(screen.getByRole("textbox", { name: /^Nro. de Cuenta/ }), { target: { value: "00123456789" } });
        fireEvent.click(screen.getByRole("button", { name: "Agregar" }));
        fireEvent.click(screen.getByRole("button", { name: "Cancelar Cuentas" }));
        fireEvent.click(screen.getByRole("button", { name: "Cancelar" }));
        expect(mocks.update).not.toHaveBeenCalled();
        expect(mocks.create).not.toHaveBeenCalled();
    });
    it("bloquea el guardado si falla la precarga de cuentas", async () => {
        mocks.accounts.mockRejectedValue(new Error("Fallo"));
        render(<ColaboradorPopup {...props} item={edited} />);
        expect(await screen.findByRole("alert", { hidden: true })).toBeTruthy();
        expect(screen.getByRole("button", { name: "Guardar" }).hasAttribute("disabled")).toBe(true);
        expect(mocks.update).not.toHaveBeenCalled();
    });
    it("unifica nombres y oculta campos ajenos al flujo legacy", () => {
        render(<ColaboradorPopup {...props} />);
        expect(screen.getByRole("textbox", { name: /Nombre Completo/ })).toBeTruthy();
        for (const label of [/Código de huellero/, /Apellido paterno/, /Apellido materno/, /^Nombres/, /Correo/, /Celular/])
            expect(screen.queryByLabelText(label)).toBeNull();
    });
    it("precarga el nombre completo al editar, sin duplicar apellidos", async () => {
        render(<ColaboradorPopup {...props} item={edited} />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Guardar" }).hasAttribute("disabled")).toBe(false));
        expect((screen.getByRole("textbox", { name: /Nombre Completo/ }) as HTMLInputElement).value).toBe(edited.nombreCompleto);
        fireEvent.change(screen.getByRole("textbox", { name: /Nombre Completo/ }), { target: { value: "María Rojas Torres" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() =>
            expect(mocks.update).toHaveBeenCalledWith(7, expect.objectContaining({ nombreCompleto: "María Rojas Torres", numeroDocumento: "12345678" })),
        );
    });
    it("registra inline con los tres importes precargados y permite ajustarlos", async () => {
        mocks.money.mockResolvedValue({ puede_personalizar: true, sueldo_mensual: 1250, penalidad_minuto: 0.5, bono_puntualidad: 50 });
        render(<ColaboradorPopup {...props} inline />);
        await waitFor(() => expect((screen.getByLabelText("Usuario del Sistema") as HTMLSelectElement).disabled).toBe(false));
        fireEvent.change(screen.getByLabelText("Usuario del Sistema"), { target: { value: "9" } });
        fireEvent.change(screen.getByRole("textbox", { name: /Nro. Documento/ }), { target: { value: "12345678" } });
        expect((screen.getByLabelText("Sede") as HTMLSelectElement).value).toBe("");
        for (const label of ["Cargo", "Sede", "Horario"]) fireEvent.change(screen.getByLabelText(label), { target: { value: "1" } });
        await waitFor(() => expect((screen.getByRole("button", { name: "Guardar" }) as HTMLButtonElement).disabled).toBe(false));
        expect(screen.getByRole("spinbutton", { name: /Sueldo Mensual/ })).toHaveValue(1250);
        expect(screen.getByRole("spinbutton", { name: /Pen\. por Min\. Tarde/ })).toHaveValue(0.5);
        fireEvent.change(screen.getByRole("spinbutton", { name: /Bono Puntualidad/ }), { target: { value: "150" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() => expect(mocks.create).toHaveBeenCalledOnce());
        expect(mocks.create.mock.calls[0][0]).toMatchObject({ nombreCompleto: "María Del Carmen Rojas", idUsuario: 9, idSucursal: 1, tipoDocumento: "DNI" });
        expect(mocks.create.mock.calls[0][0]).not.toHaveProperty("email");
        expect(mocks.create.mock.calls[0][0]).toMatchObject({
            importes: { sueldoMensual: "1250", penalidadMinuto: "0.5", bonoPuntualidad: "150" },
            fechaIngreso: expect.stringMatching(/^\d{4}-\d{2}-\d{2}$/),
        });
        expect(screen.getByRole("spinbutton", { name: /Bono Puntualidad/ })).toHaveValue(150);
        expect(screen.getByRole("group", { name: /Fecha de Ingreso/ })).toBeTruthy();
        expect(screen.queryByLabelText("Tipo Doc.")).toBeNull();
    });
    it("valida DNI y nombre antes de guardar", async () => {
        render(<ColaboradorPopup {...props} item={edited} />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Guardar" }).hasAttribute("disabled")).toBe(false));
        fireEvent.change(screen.getByRole("textbox", { name: /Nro. Documento/ }), { target: { value: "123" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(alertSpy).toHaveBeenCalledWith("validation", "El DNI debe tener 8 dígitos.");
        fireEvent.change(screen.getByRole("textbox", { name: /Nro. Documento/ }), { target: { value: "12345678" } });
        fireEvent.change(screen.getByRole("textbox", { name: /Nombre Completo/ }), { target: { value: "  " } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        expect(alertSpy).toHaveBeenCalledWith("validation", "El nombre completo es obligatorio.");
        expect(mocks.update).not.toHaveBeenCalled();
    });
    it("conserva el formulario ante un error del servidor", async () => {
        mocks.update.mockRejectedValueOnce(new Error("Sin acceso"));
        render(<ColaboradorPopup {...props} item={edited} />);
        await waitFor(() => expect(screen.getByRole("button", { name: "Guardar" }).hasAttribute("disabled")).toBe(false));
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() => expect(alertSpy).toHaveBeenCalledWith("error", "Sin acceso"));
        expect(props.onSave).not.toHaveBeenCalled();
        expect((screen.getByRole("textbox", { name: /Nombre Completo/ }) as HTMLInputElement).value).toBe(edited.nombreCompleto);
    });
    const assigned = { ...edited, asignacion: { idCargo: 1, idSucursal: 1, idPlan: 1, idJornada: 1 } } as Colaborador;
    it("precarga y permite cambiar los tres importes en la misma ficha", async () => {
        mocks.money.mockResolvedValue({ puede_personalizar: true, sueldo_mensual: 2000, penalidad_minuto: 1, bono_puntualidad: 75 });
        render(<ColaboradorPopup {...props} item={assigned} />);
        await screen.findByRole("spinbutton", { name: /Sueldo Mensual/ });
        expect((screen.getByRole("spinbutton", { name: /Sueldo Mensual/ }) as HTMLInputElement).value).toBe("2000");
        fireEvent.change(screen.getByRole("spinbutton", { name: /Bono Puntualidad/ }), { target: { value: "100" } });
        fireEvent.click(screen.getByRole("button", { name: "Guardar" }));
        await waitFor(() =>
            expect(mocks.update).toHaveBeenCalledWith(
                7,
                expect.objectContaining({ importes: { sueldoMensual: "2000", penalidadMinuto: "1", bonoPuntualidad: "100" } }),
            ),
        );
    });
    it("no guarda silenciosamente cuando falla la precarga", async () => {
        mocks.money.mockRejectedValue(new Error("Sin conexión"));
        render(<ColaboradorPopup {...props} item={assigned} />);
        await screen.findByRole("alert", { hidden: true });
        expect((screen.getByRole("button", { name: "Guardar" }) as HTMLButtonElement).disabled).toBe(true);
        expect(mocks.update).not.toHaveBeenCalled();
    });
    it("cero es un importe propio, no ausencia de dato", async () => {
        mocks.money.mockResolvedValue({ puede_personalizar: true, sueldo_mensual: 0, penalidad_minuto: 0, bono_puntualidad: 0 });
        render(<ColaboradorPopup {...props} item={assigned} />);
        await screen.findByRole("spinbutton", { name: /Sueldo Mensual/ });
        expect((screen.getByRole("spinbutton", { name: /Bono Puntualidad/ }) as HTMLInputElement).value).toBe("0");
    });
});
