import type { ReactNode } from "react";
import { act, cleanup, fireEvent, screen, waitFor, within } from "@testing-library/react";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { SafetyPayMetaPage } from "./safetypay-meta-page";
import type { SafetyPayPanel } from "./safetypay-panel.service";

const mocks = vi.hoisted(() => ({ panel: vi.fn(), saved: vi.fn(), remove: vi.fn() }));
const profile = vi.hoisted(() => ({ isStoreManager: false, isAdvisor: true, userId: 24, isResolving: false }));
vi.mock("../shared/compensacion-perfil", () => ({ useCompensacionPerfil: () => profile }));
vi.mock("../shared/compensacion-date-picker", () => ({
    CompensacionDatePicker: ({ label, value, onChange }: { label: string; value: string; onChange: (value: string) => void }) => (
        <label>
            {label}
            <input type="date" value={value} onChange={(event) => onChange(event.target.value)} />
        </label>
    ),
}));
vi.mock("./safetypay-registro.service", () => ({ safetypayRegistroService: { remove: mocks.remove } }));
vi.mock("./safetypay-panel.service", () => ({ getSafetyPayPanel: mocks.panel }));
vi.mock("./calidad-diaria-panel", () => ({ CalidadDiariaPanel: () => <div>Calidad y Cuota Diaria</div> }));
vi.mock("./meta-sede-revision-modal", () => ({
    MetaSedeRevisionModal: ({ mode }: { mode: string }) => (
        <div role="dialog">{mode === "request" ? "Formulario de Revisión" : "Resultado de la Revisión"}</div>
    ),
}));
vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: ReactNode }) => <main>{children}</main> }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));

vi.mock("./safetypay-registro", () => ({
    SafetyPayRegistroForm: ({ onSaved, full, initial }: { onSaved: (date: string) => void; full: boolean; initial?: unknown }) => (
        <button onClick={() => onSaved("2026-10-25")}>{initial ? "Guardar" : `Registrar ${full ? "código" : "operación"}`}</button>
    ),
}));
const result: SafetyPayPanel = {
    sede: "Sede Lince",
    mes: "2026-10-01",
    estado: "OK",
    meta: { objetivo: 1000, acumulado: 500, porcentaje: 50, operaciones: 1, heredada: false, periodo_origen: "2026-10-01" },
    resumen: { codigos: 2, monto_registrado: 1500, duplicados: 0, sin_codigo_cliente: 1 },
    bancos: [{ nombre: "CMR", monto: 1500, cantidad: 2 }],
    codigos: [{ nombre: "ATK1", monto: 1500, cantidad: 2 }],
    ranking: [{ nombre: "Asesora Lince", monto: 1500, cantidad: 2 }],
    items: [
        {
            id: 1,
            cliente: "Cliente QA",
            documento: "99990001",
            codigo_cliente: null,
            tarjeta: "1234",
            banco: "CMR",
            codigo: "ATK1",
            monto: 500,
            operacion: "OP-QA",
            colaborador: "Asesora Lince",
            fecha: "2026-10-25T14:00:00Z",
            estado: "Pendiente",
            duplicado: false,
        },
    ],
    total: 2,
    pagina: 1,
    tamano: 20,
};
beforeEach(() => {
    profile.isStoreManager = false;
    profile.userId = 24;
    profile.isResolving = false;
    vi.resetAllMocks();
    mocks.panel.mockResolvedValue(result);
});
afterEach(cleanup);
it("no consulta ni muestra el formulario mientras se resuelve la identidad", () => {
    profile.isResolving = true;
    render(<SafetyPayMetaPage />);
    expect(mocks.panel).not.toHaveBeenCalled();
    expect(screen.getByRole("status")).toHaveTextContent("Verificando acceso");
    expect(screen.queryByRole("button", { name: "Registrar código" })).toBeNull();
});
it("explica el bono del Jefe con el monto y las condiciones documentadas", async () => {
    profile.isStoreManager = true;
    render(<SafetyPayMetaPage />);
    await screen.findByText("Meta Sede Lince");
    fireEvent.click(screen.getByRole("button", { name: "Ver información de SafetyPay" }));
    const dialog = await screen.findByRole("dialog", { name: "Información de SafetyPay" });
    expect(within(dialog).getByText("S/ 200.00")).toBeVisible();
    expect(within(dialog).getByText(/100% de la meta mensual/)).toBeVisible();
    expect(within(dialog).getByText(/Un reporte pendiente queda en revisión/)).toBeVisible();
    fireEvent.click(within(dialog).getByRole("button", { name: "Cerrar" }));
    await waitFor(() => expect(screen.queryByRole("dialog", { name: "Información de SafetyPay" })).toBeNull());
});
it("descarta filas, editor y respuestas anteriores al cambiar de usuario", async () => {
    mocks.panel.mockResolvedValueOnce({ ...result, items: [{ ...result.items[0], puede_modificar: true }] });
    const view = render(<SafetyPayMetaPage />);
    fireEvent.click(await screen.findByRole("button", { name: "Editar código pendiente" }));
    expect(screen.getByRole("dialog")).toBeInTheDocument();
    let finish!: (value: SafetyPayPanel) => void;
    mocks.panel.mockImplementationOnce(
        () =>
            new Promise((resolve) => {
                finish = resolve;
            }),
    );
    profile.userId = 30;
    view.rerender(<SafetyPayMetaPage />);
    expect(screen.queryByRole("dialog")).toBeNull();
    await waitFor(() => expect(screen.queryByText("OP-QA")).toBeNull());
    await act(async () => finish({ ...result, items: [] }));
    expect(screen.queryByText("OP-QA")).toBeNull();
});
it.each([
    [90, "Pendiente"],
    [100, "Umbral alcanzado"],
])("jefatura usa el umbral de 100%% y conserva revisión de calidad (%s%%)", async (percentage, label) => {
    profile.isStoreManager = true;
    mocks.panel.mockResolvedValue({ ...result, meta: { ...result.meta, porcentaje: Number(percentage) } });
    render(<SafetyPayMetaPage />);
    const heading = await screen.findByRole("heading", { name: "Bono Jefe 100%" });
    await waitFor(() => expect(within(heading.closest("section")!).getByText(String(label))).toBeTruthy());
    expect(screen.queryByRole("heading", { name: "Bono Sede 80%" })).toBeNull();
    expect(screen.getByText("Meta mensual al 100% y ausencia de descuido de chats confirmada.")).toBeTruthy();
    const request = screen.getByRole("button", { name: "Solicitar Revisión" });
    const panel = screen.getByRole("heading", { name: "Meta Sede Lince" }).closest("section")!;
    expect(panel).toContainElement(request);
    expect(within(panel).getByRole("button", { name: "Resultado de Revisión" })).toBeTruthy();
    fireEvent.click(request);
    expect(screen.getByRole("dialog")).toHaveTextContent("Formulario de Revisión");
});
it.each([
    ["EN_REVISION", "Pendiente", "Hay reportes de chats pendientes de revisión. El bono no está anulado."],
    ["NO_APLICA", "No aplica", "Descuido de chats confirmado en la sede este mes."],
    ["PENDIENTE_REVISION_CHATS", "Pendiente", "Meta mensual al 100% y ausencia de descuido de chats confirmada."],
    ["HABILITADO", "Cumple", "Meta mensual al 100% y ausencia de descuido de chats confirmada."],
] as const)("muestra el resultado del servidor %s sin confundir pendiente con anulado", async (estado, label, message) => {
    profile.isStoreManager = true;
    mocks.panel.mockResolvedValue({
        ...result,
        meta: { ...result.meta, porcentaje: 100 },
        bono_jefatura: {
            estado,
            pendientes: estado === "EN_REVISION" ? 1 : 0,
            confirmados: estado === "NO_APLICA" ? 1 : 0,
            revision_confirmada: estado === "HABILITADO",
        },
    });
    render(<SafetyPayMetaPage />);
    const heading = await screen.findByRole("heading", { name: "Bono Jefe 100%" });
    await waitFor(() => expect(within(heading.closest("section")!).getByText(label)).toBeTruthy());
    expect(screen.getByText(message)).toBeTruthy();
});
it("consulta por rango y al limpiar restaura el mes seleccionado", async () => {
    render(<SafetyPayMetaPage />);
    await screen.findByText("Meta Sede Lince");
    const initialRange = { desde: mocks.panel.mock.calls[0][0].desde, hasta: mocks.panel.mock.calls[0][0].hasta };
    expect(initialRange.desde).toMatch(/-01$/);
    fireEvent.change(screen.getByLabelText("Desde"), { target: { value: "2026-10-10" } });
    fireEvent.change(screen.getByLabelText("Hasta"), { target: { value: "2026-10-25" } });
    await waitFor(() => expect(mocks.panel).toHaveBeenLastCalledWith(expect.objectContaining({ desde: "2026-10-10", hasta: "2026-10-25", pagina: 1 })));
    fireEvent.click(screen.getByRole("button", { name: "Limpiar" }));
    await waitFor(() => expect(mocks.panel).toHaveBeenLastCalledWith(expect.objectContaining({ ...initialRange, pagina: 1 })));
    expect(screen.getByLabelText("Desde")).toHaveValue(initialRange.desde);
    expect(screen.getByLabelText("Hasta")).toHaveValue(initialRange.hasta);
});
it("muestra solo la sede autenticada y los bloques del legacy con una tabla operativa", async () => {
    render(<SafetyPayMetaPage />);
    const goal = screen.getByRole("region", { name: "Meta de mi sede" });
    await within(goal).findByText("Meta Sede Lince");
    expect(within(goal).getByText(/50.0%/)).toBeTruthy();
    for (const title of ["Bancos por Monto", "Códigos por Monto", "Ranking por Cantidad", "Duplicados de Riesgo"])
        expect(screen.getByRole("heading", { name: title })).toBeTruthy();
    for (const name of ["Cliente", "Código cliente", "Tarjeta", "Banco", "Código", "Monto efectivizado", "Operación", "Colaborador", "Fecha", "Estado", "Acciones"])
        expect(screen.getByRole("columnheader", { name })).toBeTruthy();
    expect(
        screen
            .getAllByRole("columnheader")
            .slice(0, 2)
            .map((header) => header.textContent),
    ).toEqual(["DNI", "Cliente"]);
    expect(screen.queryByText(/Total SafetyPay.*todas las sedes/i)).toBeNull();
    expect(screen.queryByRole("button", { name: /Ajustes|Subir Excel|Eliminar|Editar/ })).toBeNull();
    expect(screen.getByText(/registro\(s\) anterior\(es\)/)).toBeTruthy();
    expect(mocks.panel.mock.calls[0][0]).not.toHaveProperty("idSucursal");
});
it("separa pagado de registrado y muestra estado, código y monto en la fila sin botón de detalle", async () => {
    mocks.panel.mockResolvedValue({
        ...result,
        items: [
            { ...result.items[0], duplicado: true },
            { ...result.items[0], id: 2, operacion: "OP-PAGADA", estado: "PAGADO" },
        ],
    });
    render(<SafetyPayMetaPage />);
    const goal = screen.getByRole("region", { name: "Meta de mi sede" });
    await within(goal).findByText("Meta Sede Lince");
    expect(within(goal).getByText(/500.00/)).toBeTruthy();
    expect(within(goal).queryByText(/1,500.00/)).toBeNull();
    const row = screen.getByText("OP-QA").closest("tr")!;
    expect(within(row).getByTitle("PENDIENTE").querySelector(".bg-utility-yellow-50")).toBeInTheDocument();
    const paidRow = screen.getByText("OP-PAGADA").closest("tr")!;
    expect(within(paidRow).getByText("Pagado").parentElement).toHaveClass("bg-utility-green-50");
    expect(within(row).getByText("ATK1")).toHaveClass("text-primary");
    expect(within(row).getByText(/500.00/)).toHaveClass("text-secondary");
    expect(within(row).getByTitle("Duplicado de riesgo")).toBeTruthy();
    expect(screen.queryByRole("button", { name: "Ver detalle del código" })).toBeNull();
    expect(screen.queryByRole("dialog")).toBeNull();
});
it("mantiene el formulario y refresca el mismo mes después del registro", async () => {
    render(<SafetyPayMetaPage />);
    await screen.findByText("Meta Sede Lince");
    const calls = mocks.panel.mock.calls.length;
    fireEvent.click(screen.getByRole("button", { name: "Registrar código" }));
    expect(alertSpy).toHaveBeenCalledWith("success", "Código registrado como operación pendiente en Interbank → SafetyPay.");
    await waitFor(() => expect(mocks.panel.mock.calls.length).toBeGreaterThan(calls));
    expect(mocks.panel).toHaveBeenLastCalledWith(expect.objectContaining({ mes: "2026-10", pagina: 1 }));
});
it("no presenta un fallo de acceso como cero códigos", async () => {
    mocks.panel.mockRejectedValue(new Error("Sin acceso ATC"));
    render(<SafetyPayMetaPage />);
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("Sin acceso ATC");
    expect(screen.getByRole("button", { name: "Descargar Excel" })).toBeDisabled();
});
it("muestra los tres gráficos circulares con leyenda accesible", async () => {
    render(<SafetyPayMetaPage />);
    for (const title of ["Bancos por Monto", "Códigos por Monto", "Ranking por Cantidad"]) {
        const section = screen.getByRole("region", { name: title });
        expect(await within(section).findByRole("img", { name: new RegExp(title) })).toBeTruthy();
        expect(section.querySelector(".recharts-pie")).toBeTruthy();
        expect(section.querySelector("ul")).toBeTruthy();
    }
});
it("ofrece editar/eliminar solo cuando servidor y estado autorizan la operación", async () => {
    mocks.panel.mockResolvedValue({
        ...result,
        items: [
            { ...result.items[0], puede_modificar: true },
            { ...result.items[0], id: 2, operacion: "PAGADA", estado: "Pagado", puede_modificar: true },
            { ...result.items[0], id: 3, operacion: "AJENA", puede_modificar: false },
        ],
    });
    render(<SafetyPayMetaPage />);
    expect(await screen.findAllByRole("button", { name: "Editar código pendiente" })).toHaveLength(1);
    expect(screen.getAllByRole("button", { name: "Eliminar código pendiente" })).toHaveLength(1);
    fireEvent.click(screen.getByRole("button", { name: "Editar código pendiente" }));
    const dialog = await screen.findByRole("dialog", { name: "Editar código SafetyPay" });
    fireEvent.click(within(dialog).getByRole("button", { name: "Guardar" }));
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
    expect(alertSpy).toHaveBeenCalledWith("success", expect.stringContaining("Código actualizado en la misma operación pendiente"));
});
it("confirma eliminación y conserva el diálogo si la operación dejó de estar pendiente", async () => {
    mocks.panel.mockResolvedValue({ ...result, items: [{ ...result.items[0], puede_modificar: true }] });
    mocks.remove.mockRejectedValueOnce(new Error("La operación ya no está PENDIENTE")).mockResolvedValueOnce({ id: 1 });
    render(<SafetyPayMetaPage />);
    fireEvent.click(await screen.findByRole("button", { name: "Eliminar código pendiente" }));
    const dialog = await screen.findByRole("dialog", { name: "Eliminar código SafetyPay" });
    expect(mocks.remove).not.toHaveBeenCalled();
    fireEvent.click(within(dialog).getByRole("button", { name: "Eliminar operación" }));
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("PENDIENTE");
    fireEvent.click(within(dialog).getByRole("button", { name: "Eliminar operación" }));
    await waitFor(() => expect(screen.queryByRole("dialog")).toBeNull());
    expect(mocks.remove).toHaveBeenLastCalledWith(1);
});

it("descarta una respuesta anterior cuando cambia el filtro", async () => {
    let finish!: (value: SafetyPayPanel) => void;
    mocks.panel
        .mockImplementationOnce(
            () =>
                new Promise<SafetyPayPanel>((resolve) => {
                    finish = resolve;
                }),
        )
        .mockResolvedValue({ ...result, items: [{ ...result.items[0], operacion: "ACTUAL" }] });
    render(<SafetyPayMetaPage />);
    fireEvent.change(screen.getByRole("textbox", { name: "Filtrar por cliente" }), { target: { value: "Cliente" } });
    await screen.findByText("ACTUAL");
    await act(async () => {
        finish({ ...result, items: [{ ...result.items[0], operacion: "ANTERIOR" }] });
    });
    expect(screen.queryByText("ANTERIOR")).toBeNull();
    await waitFor(() => expect(screen.getByText("ACTUAL")).toBeVisible());
});
