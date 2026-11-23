import type { ReactNode } from "react";
import { act, cleanup, fireEvent, screen, waitFor, within } from "@testing-library/react";
import { MemoryRouter } from "react-router";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { alertSpy, renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { LiquidacionDetailModal } from "./liquidacion-detail-modal";
import type { Liquidacion, LiquidacionRevision, PagoInfo } from "./liquidaciones.types";

const mocks = vi.hoisted(() => ({
    getReview: vi.fn(),
    reviewDecision: vi.fn(),
    getPayments: vi.fn(),
    getApprovals: vi.fn(),
    simulate: vi.fn(),
    calculate: vi.fn(),
    pay: vi.fn(),
    reversePayment: vi.fn(),
    changed: vi.fn(),
    close: vi.fn(),
}));
const profile = vi.hoisted(() => ({ isAdministrator: true, isResolving: false, userId: 1 }));
vi.mock("./liquidaciones.service", () => ({ liquidacionesService: mocks }));
vi.mock("../shared/compensacion-perfil", () => ({ useCompensacionPerfil: () => profile }));

vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div>{children}</div> }));
vi.mock("./comprobante-sueldo", () => ({ descargarComprobante: vi.fn() }));
const item: Liquidacion = {
    id: 51,
    idPeriodo: 9,
    idColaborador: 3,
    numeroCalculo: 1,
    estado: "CALCULADA",
    colaboradorNombre: "Persona Ficticia",
    colaboradorDocumento: "99990001",
    periodoNombre: "Noviembre",
    totalSueldo: 1000,
    totalBonos: 50,
    totalComisiones: 100,
    totalDescuentos: 0,
    totalPagar: 1150,
    totalPagado: 0,
    observacion: null,
    fechaCalculo: "2026-11-03",
    detalles: [
        {
            id: 1,
            tipoOrigen: "ASISTENCIA",
            conceptoNombre: "Sueldo guardado",
            categoria: "SUELDO",
            naturaleza: "INGRESO",
            formula: null,
            baseCalculo: 1000,
            cantidad: 1,
            tarifa: 1000,
            importe: 1000,
        },
    ],
};
const context = (extra: Partial<LiquidacionRevision> = {}): LiquidacionRevision => ({
    id: 51,
    version: "context-v1",
    estado: "CALCULADA",
    motivo: "Fuentes comprobadas",
    fuente_vigente: true,
    puede_aprobar: true,
    puede_observar: true,
    puede_rechazar: true,
    puede_reabrir: false,
    puede_pagar: false,
    ...extra,
});
const payments = (): PagoInfo => ({
    resumen: {
        objetivoTotal: 1150,
        objetivoSueldo: 1000,
        objetivoComisiones: 150,
        pagadoAcumulado: 100,
        saldoTotal: 1050,
        saldoSueldo: 900,
        saldoComisiones: 150,
        modalidad: "TOTAL",
    },
    movimientos: [],
});
const view = (entry = item, readOnly = false) => (
    <MemoryRouter>
        <LiquidacionDetailModal item={entry} readOnly={readOnly} onClose={mocks.close} onChanged={mocks.changed} />
    </MemoryRouter>
);
const open = async (extra: Partial<LiquidacionRevision> = {}) => {
    mocks.getReview.mockResolvedValue(context(extra));
    render(view());
    await screen.findByText("Fuentes al Día");
};
const fillReason = () =>
    fireEvent.change(screen.getByRole("textbox", { name: /^Comentario u Observación/ }), { target: { value: "Fuentes y documentos comprobados" } });
beforeEach(() => {
    vi.resetAllMocks();
    profile.isAdministrator = true;
    mocks.getReview.mockResolvedValue(context());
    mocks.getPayments.mockResolvedValue(payments());
    mocks.getApprovals.mockResolvedValue([]);
    mocks.simulate.mockResolvedValue({
        puedeCalcular: true,
        bloqueos: [],
        totalPagar: 1300,
        detalles: [{ ...item.detalles[0], conceptoNombre: "Estimación actual", importe: 1300 }],
    });
    mocks.reviewDecision.mockResolvedValue({ id: 51 });
    mocks.pay.mockResolvedValue({ id: 90 });
    mocks.reversePayment.mockResolvedValue({ id: 91 });
});
afterEach(cleanup);
it.each(["APROBAR", "OBSERVAR", "RECHAZAR", "REABRIR"] as const)("%s usa el contexto y la nueva decisión versionada, una vez", async (action) => {
    const labels = { APROBAR: "Aprobar", OBSERVAR: "Observar", RECHAZAR: "Rechazar", REABRIR: "Reabrir revisión" };
    let finish!: (result: unknown) => void;
    mocks.reviewDecision.mockReturnValue(
        new Promise((resolve) => {
            finish = resolve;
        }),
    );
    await open({ puede_reabrir: true });
    expect(screen.getByRole("button", { name: labels[action] })).toBeDisabled();
    fillReason();
    const button = screen.getByRole("button", { name: labels[action] });
    fireEvent.click(button);
    fireEvent.click(button);
    expect(mocks.reviewDecision).toHaveBeenCalledExactlyOnceWith(51, "context-v1", action, "Fuentes y documentos comprobados");
    expect(alertSpy).not.toHaveBeenCalled();
    expect(screen.getByRole("textbox", { name: /^Comentario u Observación/ })).toBeDisabled();
    await act(async () => finish({ id: 51 }));
    await waitFor(() => expect(mocks.changed).toHaveBeenCalledOnce());
});
it("otros roles son readonly aunque no se pase readOnly", async () => {
    profile.isAdministrator = false;
    render(view());
    await waitFor(() => expect(mocks.getPayments).toHaveBeenCalled());
    expect(screen.getByText("Consulta de solo lectura.")).toBeVisible();
    for (const name of ["Aprobar", "Observar", "Rechazar", "Reabrir revisión", "Recalcular", "Confirmar Pago", "Reversar pago"])
        expect(screen.queryByRole("button", { name })).toBeNull();
    expect(mocks.getReview).not.toHaveBeenCalled();
    expect(mocks.simulate).not.toHaveBeenCalled();
});
it("fuentes cambiadas bloquean aprobación sin reemplazar el cálculo guardado", async () => {
    mocks.getReview.mockResolvedValue(context({ fuente_vigente: false, puede_pagar: false, motivo: "Cambió la asistencia del mes" }));
    render(view());
    await screen.findByText("Hay Cambios por Revisar");
    expect(screen.getByText("Cambió la asistencia del mes")).toBeVisible();
    expect(screen.getByText("Sueldo guardado")).toBeVisible();
    expect(screen.getByText(/Estimación con datos actuales/)).toBeVisible();
    expect(screen.queryByRole("button", { name: "Aprobar" })).toBeNull();
    expect(screen.queryByRole("button", { name: "Confirmar Pago" })).toBeNull();
});
it.each([false, true])("un cálculo aprobado permite el pago autorizado con fuentes cambiadas (simulación falla=%s)", async (fails) => {
    mocks.getReview.mockResolvedValue(context({ estado: "APROBADA", fuente_vigente: false, puede_aprobar: false, puede_pagar: true }));
    if (fails) mocks.simulate.mockRejectedValue(new Error("Las fuentes actuales no se pueden recalcular"));
    render(view());
    await screen.findByText("Hay Cambios por Revisar");
    expect(screen.getByText(/El desembolso autorizado conserva/)).toBeVisible();
    fireEvent.change(screen.getByRole("textbox", { name: /^Referencia/ }), { target: { value: "PAGO-APROBADO-FICTICIO" } });
    const button = screen.getByRole("button", { name: "Confirmar Pago" });
    expect(button).toBeDisabled();
    fireEvent.click(screen.getByRole("checkbox", { name: /Confirmo el pago/ }));
    expect(button).toBeEnabled();
    fireEvent.click(button);
    await waitFor(() => expect(mocks.pay).toHaveBeenCalledExactlyOnceWith(expect.objectContaining({ liquidationId: 51, amount: 1050 })));
    expect(mocks.calculate).not.toHaveBeenCalled();
    expect(mocks.reviewDecision).not.toHaveBeenCalled();
});
it("un fallo de simulación bloquea aprobar y recalcular sin reutilizar una estimación anterior", async () => {
    await open();
    mocks.simulate.mockRejectedValue(new Error("Fuentes actuales no disponibles"));
    fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
    await screen.findByRole("alert", { hidden: true });
    expect(screen.queryByRole("button", { name: "Aprobar" })).toBeNull();
    expect(screen.queryByRole("button", { name: "Recalcular" })).toBeNull();
});
it("reload fallido elimina el contexto anterior y no muestra saldo derivado ni habilita decisiones", async () => {
    await open({ puede_pagar: true });
    mocks.getReview.mockRejectedValue(new Error("Consulta de revisión denegada"));
    mocks.getPayments.mockRejectedValue(new Error("Saldo no disponible"));
    fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
    await screen.findByRole("alert", { hidden: true });
    expect(screen.queryByRole("button", { name: "Aprobar" })).toBeNull();
    expect(screen.queryByRole("button", { name: "Confirmar Pago" })).toBeNull();
    const panel = screen.getByRole("heading", { name: "Pagos y Saldos Consultados" }).closest("section")!;
    expect(within(panel).getAllByText("—")).toHaveLength(4);
    expect(within(panel).queryByText(/1,150/)).toBeNull();
});
it("un error de decisión persiste y exige volver a consultar antes de reintentar", async () => {
    mocks.reviewDecision.mockRejectedValueOnce(new Error("El expediente cambió"));
    await open();
    fillReason();
    fireEvent.click(screen.getByRole("button", { name: "Aprobar" }));
    expect(await screen.findByRole("alert", { hidden: true })).toHaveTextContent("El expediente cambió");
    expect(screen.queryByRole("button", { name: "Aprobar" })).toBeNull();
    expect(alertSpy).not.toHaveBeenCalledWith("success", expect.anything());
    mocks.getReview.mockResolvedValue(context({ version: "context-v2" }));
    fireEvent.click(screen.getByRole("button", { name: "Actualizar" }));
    await screen.findByText("Fuentes al Día");
    fireEvent.click(screen.getByRole("button", { name: "Aprobar" }));
    await waitFor(() => expect(mocks.reviewDecision).toHaveBeenLastCalledWith(51, "context-v2", "APROBAR", "Fuentes y documentos comprobados"));
});
it("el pago exige confirmación explícita, la invalida al editar y bloquea doble clic e inputs", async () => {
    let finish!: (result: unknown) => void;
    mocks.pay.mockReturnValue(
        new Promise((resolve) => {
            finish = resolve;
        }),
    );
    await open({ estado: "APROBADA", puede_pagar: true });
    expect(screen.getByLabelText(/^Monto/)).toHaveValue(1050);
    expect(screen.getByLabelText(/^Fecha\/hora \(Lima\)/)).toBeInTheDocument();
    fireEvent.change(screen.getByRole("textbox", { name: /^Referencia/ }), { target: { value: "PAGO-FICTICIO" } });
    const button = screen.getByRole("button", { name: "Confirmar Pago" });
    expect(button).toBeDisabled();
    fireEvent.click(screen.getByRole("checkbox", { name: /Confirmo el pago/ }));
    fireEvent.change(screen.getByLabelText(/^Monto/), { target: { value: "500" } });
    expect(button).toBeDisabled();
    fireEvent.click(screen.getByRole("checkbox", { name: /Confirmo el pago/ }));
    fireEvent.click(button);
    fireEvent.click(button);
    expect(mocks.pay).toHaveBeenCalledExactlyOnceWith(
        expect.objectContaining({ liquidationId: 51, amount: 500, reference: "PAGO-FICTICIO", component: "TOTAL" }),
    );
    expect(screen.getByLabelText(/^Monto/)).toBeDisabled();
    expect(screen.getByRole("textbox", { name: /^Referencia/ })).toBeDisabled();
    await act(async () => finish({ id: 90 }));
});
it("no permite pagar más que el saldo consultado", async () => {
    await open({ puede_pagar: true });
    fireEvent.change(screen.getByRole("textbox", { name: /^Referencia/ }), { target: { value: "FICTICIO" } });
    fireEvent.change(screen.getByLabelText(/^Monto/), { target: { value: "1051" } });
    expect(screen.getByRole("checkbox", { name: /Confirmo el pago/ })).toBeDisabled();
    expect(mocks.pay).not.toHaveBeenCalled();
});
it("cambiar de expediente descarta la consulta anterior y no conserva sus pagos ni versión", async () => {
    let finish!: (result: unknown) => void;
    mocks.getReview
        .mockReturnValueOnce(
            new Promise((resolve) => {
                finish = resolve;
            }),
        )
        .mockResolvedValue(context({ id: 52, version: "new-context" }));
    const rendered = render(view());
    await waitFor(() => expect(mocks.getReview).toHaveBeenCalledWith(51));
    rendered.rerender(view({ ...item, id: 52, colaboradorNombre: "Otra Persona" }));
    await screen.findByText("Fuentes al Día");
    await act(async () => finish(context({ puede_aprobar: false, motivo: "Consulta vieja" })));
    expect(screen.queryByText("Consulta vieja")).toBeNull();
    fillReason();
    fireEvent.click(screen.getByRole("button", { name: "Aprobar" }));
    await waitFor(() => expect(mocks.reviewDecision).toHaveBeenCalledWith(52, "new-context", "APROBAR", expect.any(String)));
});
it("una escritura del expediente anterior no notifica ni recarga el nuevo", async () => {
    let finish!: (result: unknown) => void;
    mocks.reviewDecision.mockReturnValue(
        new Promise((resolve) => {
            finish = resolve;
        }),
    );
    const rendered = render(view());
    await screen.findByText("Fuentes al Día");
    fillReason();
    fireEvent.click(screen.getByRole("button", { name: "Aprobar" }));
    mocks.getReview.mockResolvedValue(context({ id: 52 }));
    rendered.rerender(view({ ...item, id: 52 }));
    await screen.findByText("Fuentes al Día");
    await act(async () => finish({ id: 51 }));
    expect(mocks.changed).not.toHaveBeenCalled();
    expect(alertSpy).not.toHaveBeenCalled();
});
it("contexto de otro expediente bloquea todas las acciones", async () => {
    mocks.getReview.mockResolvedValue(context({ id: 999, puede_pagar: true }));
    render(view());
    await screen.findByRole("alert", { hidden: true });
    expect(screen.queryByRole("button", { name: "Aprobar" })).toBeNull();
    expect(screen.queryByRole("button", { name: "Confirmar Pago" })).toBeNull();
});
it("la reversa usa el movimiento del expediente y se envía una sola vez", async () => {
    const paid = payments();
    paid.movimientos = [
        {
            id: 90,
            idPagoOrigen: null,
            tipoMovimiento: "PAGO",
            componente: "TOTAL",
            monto: 100,
            referencia: "PAGO-FICTICIO",
            fechaPago: "2026-11-04T10:00:00-05:00",
            medioPago: "TRANSFERENCIA",
            observacion: null,
            usuario: "Prueba",
        },
    ];
    mocks.getPayments.mockResolvedValue(paid);
    let finish!: (result: unknown) => void;
    mocks.reversePayment.mockReturnValue(
        new Promise((resolve) => {
            finish = resolve;
        }),
    );
    await open();
    fireEvent.click(screen.getByRole("button", { name: "Reversar pago" }));
    fireEvent.change(screen.getByRole("textbox", { name: /^Referencia de Reversa/ }), { target: { value: "REV-FICTICIA" } });
    fireEvent.change(screen.getByRole("textbox", { name: /^Motivo de Reversa/ }), { target: { value: "Corto" } });
    expect(screen.getByRole("button", { name: "Confirmar reversa" })).toBeDisabled();
    expect(mocks.reversePayment).not.toHaveBeenCalled();
    fireEvent.change(screen.getByRole("textbox", { name: /^Motivo de Reversa/ }), { target: { value: "Corrección de prueba" } });
    const confirm = screen.getByRole("button", { name: "Confirmar reversa" });
    fireEvent.click(confirm);
    fireEvent.click(confirm);
    expect(mocks.reversePayment).toHaveBeenCalledExactlyOnceWith({ paymentId: 90, reference: "REV-FICTICIA", reason: "Corrección de prueba" });
    expect(screen.getByRole("textbox", { name: /^Motivo de Reversa/ })).toBeDisabled();
    await act(async () => finish({ id: 91 }));
});
