import { webcrypto } from "node:crypto";
import { fireEvent, render, screen, within } from "@testing-library/react";
import { MemoryRouter } from "react-router";
import { expect, it, vi } from "vitest";
import { ConciliacionBancariaPage } from "./conciliacion-bancaria-page";

const { rpc, getBandeja } = vi.hoisted(() => ({ rpc: vi.fn(), getBandeja: vi.fn() }));
vi.mock("@/lib/supabase", () => ({ supabase: { rpc } }));
vi.mock("@/providers/auth-provider", () => ({
    isAdministrator: () => true,
    useAuth: () => ({ businessUser: { id_rol: 1 }, isBusinessUserLoading: false }),
}));
vi.mock("../services/reporte-cierre-caja.service", () => ({
    reporteCierreCajaService: {
        getFechas: async () => [{ fecha_cierre: "2026-11-19" }, { fecha_cierre: "2026-11-18" }],
        getBandeja,
    },
}));

it("mantiene la bandeja y la carga visibles antes de consultar y limpia el cierre al cambiar la fecha", async () => {
    getBandeja.mockImplementation(async (fecha: string) => fecha === "2026-11-19"
        ? [{ tiene_cierre: true, id_caja_cierre: 9, ruta: "safetypay", id_empresa: 1, nombre_empresa: "SafetyPay" }]
        : []);
    rpc.mockResolvedValue({ data: [{ id_operacion: 1, codigo_operacion: "280707", dni: "01234567",
        fecha_deposito: null, monto_bruto: "1500.00", comision: "30.00", transferencia: "1470.00" }], error: null });
    render(<MemoryRouter><ConciliacionBancariaPage /></MemoryRouter>);

    const fecha = screen.getByRole("combobox", { name: /Fecha de cierre/ });
    const bancos = within(screen.getByRole("group", { name: "Bancos" }));
    const empresas = within(screen.getByRole("group", { name: "Empresas" }));
    expect(bancos.getByRole("button", { name: "SafetyPay" })).toBeDisabled();
    expect(empresas.getByRole("button", { name: "Selecciona una empresa" })).toBeDisabled();
    expect(screen.getByRole("button", { name: "Cargar Excel" })).toBeDisabled();
    expect(screen.getByRole("tab", { name: "Operaciones no encontradas" })).toBeInTheDocument();
    expect(screen.getByRole("columnheader", { name: "Validación" })).toBeInTheDocument();
    expect(rpc).not.toHaveBeenCalled();

    await screen.findByRole("option", { name: "19/11/2026" });
    fireEvent.change(fecha, { target: { value: "2026-11-19" } });
    const empresa = await empresas.findByRole("button", { name: "SafetyPay" });
    expect(empresa).toBeDisabled();
    fireEvent.click(bancos.getByRole("button", { name: "SafetyPay" }));
    fireEvent.click(empresa);
    expect(await screen.findByText("280707")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Cargar Excel" })).toBeEnabled();
    expect(rpc).toHaveBeenCalledWith("f_get_tb_reporte_conciliacion_cierre", { p_id_caja_cierre: 9 });

    fireEvent.change(fecha, { target: { value: "2026-11-18" } });
    expect(screen.queryByText("280707")).not.toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Cargar Excel" })).toBeDisabled();
    expect(screen.getByRole("tab", { name: "Operaciones del cierre" })).toBeInTheDocument();
    expect(await screen.findByText("No hay cierres de SafetyPay para esta fecha.")).toBeInTheDocument();
});

it("guarda y recupera las marcas de revisión de ambas pestañas para el mismo Excel", async () => {
    vi.stubGlobal("crypto", webcrypto);
    try {
        getBandeja.mockResolvedValue([{ tiene_cierre: true, id_caja_cierre: 9, ruta: "safetypay", id_empresa: 1, nombre_empresa: "SafetyPay" }]);
        const guardadas = new Map<string, { clave_fila: string; fecha_revision: string }>();
        rpc.mockImplementation(async (fn, params) => {
            if (fn === "f_get_tb_reporte_conciliacion_cierre") return { data: [{
                id_operacion: 44, codigo_operacion: "280707", dni: "01234567",
                fecha_deposito: null, monto_bruto: "1500.00", comision: "30.00", transferencia: "1470.00",
            }], error: null };
            expect(params.p_huella_archivo).toMatch(/^[0-9a-f]{64}$/);
            if (params.p_clave_fila) {
                const revision = { clave_fila: params.p_clave_fila, fecha_revision: "2026-11-19T12:00:00Z" };
                guardadas.set(revision.clave_fila, revision);
                return { data: [revision], error: null };
            }
            return { data: [...guardadas.values()], error: null };
        });
        render(<MemoryRouter><ConciliacionBancariaPage /></MemoryRouter>);
        await screen.findByRole("option", { name: "19/11/2026" });
        fireEvent.change(screen.getByRole("combobox", { name: /Fecha de cierre/ }), { target: { value: "2026-11-19" } });
        const empresas = within(screen.getByRole("group", { name: "Empresas" }));
        const empresa = await empresas.findByRole("button", { name: "SafetyPay" });
        fireEvent.click(within(screen.getByRole("group", { name: "Bancos" })).getByRole("button", { name: "SafetyPay" }));
        fireEvent.click(empresa);
        await screen.findByText("280707");

        const excel = new File([], "safetypay.xls");
        Object.defineProperty(excel, "arrayBuffer", { value: async () => new TextEncoder().encode(
            "<table><tr><th>Referencia</th><th>DNI</th><th>Monto</th><th>Estado</th><th>Pagado</th></tr>"
            + "<tr><td>280707</td><td>01234567</td><td>1501</td><td>Pagado</td><td>18/11/26</td></tr>"
            + "<tr><td>nueva</td><td>01234567</td><td>200</td><td>Pagado</td><td>18/11/26</td></tr></table>",
        ).buffer });
        const cargar = () => fireEvent.change(screen.getByLabelText("Archivo SafetyPay"), { target: { files: [excel] } });
        cargar();
        await screen.findByText("Monto distinto.");
        await vi.waitFor(() => expect(screen.getByRole("button", { name: "Marcar revisada" })).toBeEnabled());
        fireEvent.click(screen.getByRole("button", { name: "Marcar revisada" }));
        await screen.findByText("Revisada");
        expect(screen.getByText("Requiere revisión")).toBeInTheDocument();
        fireEvent.click(screen.getByRole("tab", { name: /Operaciones no encontradas/ }));
        fireEvent.click(await screen.findByRole("button", { name: "Marcar revisada" }));
        await screen.findByText("Revisada");
        expect([...guardadas.keys()]).toEqual(["cierre:44", "archivo:3"]);

        cargar();
        await screen.findByText("Revisada");
        fireEvent.click(screen.getByRole("checkbox", { name: "Solo incidencias por revisar" }));
        expect(screen.getByText("Todas las filas sin candidato están revisadas.")).toBeInTheDocument();
    } finally {
        vi.unstubAllGlobals();
    }
});
