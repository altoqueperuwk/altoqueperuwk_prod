import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { ColaboradorFichaPopup } from "./colaborador-ficha-popup";
import type { Colaborador, ColaboradorAsignacion } from "./colaboradores.types";

const { assignments, accounts, money, profile } = vi.hoisted(() => ({
    assignments: vi.fn(),
    accounts: vi.fn(),
    money: vi.fn(),
    profile: { isAdvisor: false, isFacturacion: false, isStoreManager: false, isResolving: false },
}));
vi.mock("./colaboradores.service", () => ({ colaboradoresService: { getAssignments: assignments, getAccounts: accounts, getImportes: money } }));
vi.mock("../shared/compensacion-perfil", () => ({ useCompensacionPerfil: () => profile }));

vi.mock("../shared/compensacion-surface", () => ({
    CompensacionSurface: ({ children, title }: { children: ReactNode; title: string }) => (
        <div role="dialog" aria-label={title}>
            {children}
        </div>
    ),
}));
vi.mock("@/components/base/select/select", () => ({
    Select: ({ label, items, isDisabled }: { label: string; items: Array<{ id: string; label: string }>; isDisabled: boolean }) => (
        <label>
            {label}
            <select aria-label={label} disabled={isDisabled} value="actual" onChange={() => {}}>
                {items.map((item) => (
                    <option key={item.id} value={item.id}>
                        {item.label}
                    </option>
                ))}
            </select>
        </label>
    ),
}));

const assignment = (cargoNombre: string) =>
    ({
        id: 1,
        idCargo: 3,
        idSucursal: 4,
        idPlan: 2,
        cargoNombre,
        sucursalNombre: "Sede",
        jornadaNombre: "Jornada",
        fechaInicio: "2026-01-01",
        fechaFin: null,
        modalidad: "REMOTO",
    }) as ColaboradorAsignacion;
const person = (id = 1) =>
    ({
        id,
        nombreCompleto: "Persona " + id,
        usuarioNombre: "Usuario",
        tipoDocumento: "DNI",
        numeroDocumento: "12345678",
        fechaIngreso: "2026-01-01",
        fechaCese: null,
        motivoCese: "",
        estadoNombre: "Activo",
        asignacion: assignment("Cargo base"),
        ficha: {
            permisos: { puedeEditarFicha: true, puedeVerCompensacion: false },
            compensacion: { estado: "DATOS_RESTRINGIDOS" },
            cuentasDeposito: { total: 0, items: [], principal: null },
        },
    }) as unknown as Colaborador;
const props = { isOpen: true, onClose: vi.fn(), fechaReferencia: "2026-01-10" };
beforeEach(() => {
    vi.clearAllMocks();
    Object.assign(profile, { isAdvisor: false, isFacturacion: false, isStoreManager: false, isResolving: false });
    assignments.mockResolvedValue([]);
    accounts.mockResolvedValue([]);
    money.mockResolvedValue({ puede_personalizar: true, sueldo_mensual: 1250, penalidad_minuto: 0.5, bono_puntualidad: 150 });
});
afterEach(cleanup);
it("ignora respuestas de otra persona que llegan tarde", async () => {
    let resolve!: (rows: ColaboradorAsignacion[]) => void;
    assignments
        .mockImplementationOnce(
            () =>
                new Promise((done) => {
                    resolve = done;
                }),
        )
        .mockResolvedValueOnce([assignment("Cargo correcto")]);
    const view = render(<ColaboradorFichaPopup {...props} colaborador={person()} />);
    view.rerender(<ColaboradorFichaPopup {...props} colaborador={person(2)} />);
    await screen.findByText("Cargo correcto");
    resolve([assignment("Cargo obsoleto")]);
    await waitFor(() => expect(screen.queryByText("Cargo obsoleto")).toBeNull());
    expect(screen.getByText("Cargo correcto")).toBeTruthy();
});
it("distingue error de cuentas vacias y permite reintento", async () => {
    assignments.mockRejectedValueOnce(new Error("No disponible"));
    render(<ColaboradorFichaPopup {...props} colaborador={person()} />);
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("No disponible");
    expect(screen.queryByText("No existen cuentas de pago registradas.")).toBeNull();
    fireEvent.click(screen.getByRole("button", { name: "Reintentar" }));
    expect(await screen.findByText("No existen cuentas de pago registradas.")).toBeTruthy();
});
it.each(["isAdvisor", "isFacturacion", "isStoreManager"] as const)("%s consulta valores sin controles de formulario ni acciones de edicion", async (key) => {
    profile[key] = true;
    render(<ColaboradorFichaPopup {...props} colaborador={person()} />);
    await screen.findByText("No existen cuentas de pago registradas.");
    for (const role of ["textbox", "combobox", "spinbutton"]) expect(screen.queryAllByRole(role)).toHaveLength(0);
    for (const action of [/Guardar/, /Cambiar asignación/, /Nueva cuenta/, /Editar cuenta/]) expect(screen.queryByRole("button", { name: action })).toBeNull();
});
it("presenta los datos de la referencia y cierra desde el pie", async () => {
    render(<ColaboradorFichaPopup {...props} colaborador={person()} />);
    expect(screen.getByRole("dialog", { name: "Ficha del Colaborador" })).toBeTruthy();
    expect(screen.getByText("Persona 1")).toBeTruthy();
    await screen.findByText("No existen cuentas de pago registradas.");
    for (const name of [
        "Usuario del Sistema",
        "Nombre Completo",
        "Documento",
        "Estado",
        "Cargo",
        "Sede",
        "Horario",
        "Modalidad",
        "Fecha de Ingreso",
        "Sueldo Mensual",
        "Pen. por Min. Tarde",
        "Bono Puntualidad",
        "Cuenta Principal",
        "Fecha de Cese",
        "Motivo de Cese",
    ])
        expect(screen.getByText(name, { exact: true, selector: "dt" })).toBeTruthy();
    expect(screen.getByRole("heading", { name: "Cuentas para Depósito" })).toBeTruthy();
    fireEvent.click(screen.getByRole("button", { name: "Cerrar" }));
    expect(props.onClose).toHaveBeenCalledOnce();
});
it("no consulta importes restringidos y conserva las cuentas enmascaradas", async () => {
    const item = person();
    item.ficha!.compensacion.sueldoMensualReferencia = 98765;
    accounts.mockResolvedValue([
        {
            id: 4,
            bancoNombre: "Banco Prueba",
            tipoCuenta: "AHORROS",
            numeroCuenta: "****1234",
            titular: "Persona 1",
            moneda: "PEN",
            fechaInicio: "2026-01-01",
            fechaFin: null,
            esPrincipal: true,
            estadoNombre: "Activo",
        },
    ]);
    render(<ColaboradorFichaPopup {...props} colaborador={item} />);
    expect(await screen.findByText("****1234", { exact: true })).toBeTruthy();
    expect(money).not.toHaveBeenCalled();
    expect(screen.queryByText(/98,765|98765/)).toBeNull();
    expect(screen.queryByRole("button", { name: /Copiar cuenta/ })).toBeNull();
    expect(screen.queryByRole("button", { name: "Editar cuenta" })).toBeNull();
});
it("muestra los tres importes autorizados y la asignacion consultada", async () => {
    const item = person();
    item.ficha!.permisos.puedeVerCompensacion = true;
    assignments.mockResolvedValue([
        { ...assignment("Cargo consultado"), esVigente: false },
        { ...assignment("Cargo actual"), id: 2, modalidad: "PRESENCIAL", esVigente: true },
    ]);
    render(<ColaboradorFichaPopup {...props} colaborador={item} />);
    await screen.findByText(/1,250.00/);
    expect(money).toHaveBeenCalledExactlyOnceWith(3, 4, 2, "2026-01-10", 1);
    expect(screen.getByText(/S\/\s*1,250\.00/)).toBeTruthy();
    expect(screen.getByText(/S\/\s*0\.50/)).toBeTruthy();
    expect(screen.getByText(/S\/\s*150\.00/)).toBeTruthy();
    expect(screen.queryAllByRole("spinbutton")).toHaveLength(0);
    expect(screen.getByText("Cargo consultado")).toBeTruthy();
    expect(screen.getByText("Remoto")).toBeTruthy();
    expect(screen.queryByText("Cargo actual")).toBeNull();
});
it("copia un numero completo disponible y confirma mediante toast", async () => {
    const descriptor = Object.getOwnPropertyDescriptor(navigator, "clipboard");
    const writeText = vi.fn().mockResolvedValue(undefined);
    Object.defineProperty(navigator, "clipboard", { configurable: true, value: { writeText } });
    try {
        accounts.mockResolvedValue([
            { id: 4, bancoNombre: "Banco Prueba", tipoCuenta: "AHORROS", numeroCuenta: "12345678", numeroCci: "0012345678", esPrincipal: false },
        ]);
        render(<ColaboradorFichaPopup {...props} colaborador={person()} />);
        fireEvent.click(await screen.findByRole("button", { name: "Copiar cuenta Banco Prueba" }));
        await waitFor(() => expect(writeText).toHaveBeenCalledExactlyOnceWith("12345678"));
        expect(alertSpy).toHaveBeenCalledWith("success", "Número de cuenta copiado.");
    } finally {
        if (descriptor) Object.defineProperty(navigator, "clipboard", descriptor);
        else Reflect.deleteProperty(navigator, "clipboard");
    }
});
