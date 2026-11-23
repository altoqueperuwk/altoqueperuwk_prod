import type { ReactNode } from "react";
import { cleanup, fireEvent, screen, waitFor } from "@testing-library/react";
import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { DataTable } from "@/components/shared/data-table";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { reporteColumns } from "../reportes/reporte-columns";
import { liquidationColumns, liquidationRows } from "./liquidacion-columns";
import { LiquidacionDetailModal } from "./liquidacion-detail-modal";
import type { Liquidacion } from "./liquidaciones.types";

const mocks = vi.hoisted(() => ({ simulate: vi.fn(), getReview: vi.fn(), getApprovals: vi.fn(), getPayments: vi.fn(), reversePayment: vi.fn() }));
vi.mock("./liquidaciones.service", () => ({ liquidacionesService: mocks }));
vi.mock("../shared/compensacion-perfil", () => ({ useCompensacionPerfil: () => ({ isAdministrator: true, isAdvisor: false, isResolving: false }) }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ estados: [] }) }));

vi.mock("../shared/compensacion-surface", () => ({ CompensacionSurface: ({ children }: { children: ReactNode }) => <div>{children}</div> }));
afterEach(() => {
    cleanup();
    vi.clearAllMocks();
});
beforeEach(() => {
    mocks.getReview.mockResolvedValue({
        id: 99101,
        version: "current-review",
        estado: "APROBADA",
        motivo: "Fuentes comprobadas",
        fuente_vigente: true,
        puede_aprobar: false,
        puede_observar: false,
        puede_rechazar: false,
        puede_reabrir: false,
        puede_pagar: true,
    });
    mocks.simulate.mockResolvedValue({ puedeCalcular: true, bloqueos: [], totalPagar: 1060, detalles: [] });
});

const item: Liquidacion = {
    id: 99101,
    idPeriodo: 1,
    idColaborador: 1,
    periodoNombre: "Septiembre",
    colaboradorNombre: "Colaborador ficticio",
    colaboradorDocumento: "99980001",
    numeroCalculo: 1,
    estado: "CALCULADA",
    totalSueldo: 1000,
    totalBonos: 50,
    totalComisiones: 20,
    totalDescuentos: 10,
    totalPagar: 1060,
    totalPagado: 300,
    observacion: null,
    fechaCalculo: "2026-09-30",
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
const tableProps = { isLoading: false, page: 1, totalPages: 1, pageSize: 20, onPageChange: vi.fn(), onPageSizeChange: vi.fn() };
describe("Presentación financiera poblada", () => {
    it("el detalle ATC separa fecha y hora del pago y conserva identidad e importes", async () => {
        mocks.getApprovals.mockResolvedValue([]);
        mocks.getPayments.mockResolvedValue({
            resumen: { saldoTotal: 760, modalidad: "TOTAL" },
            movimientos: [
                {
                    id: 81,
                    idPagoOrigen: null,
                    tipoMovimiento: "PAGO",
                    componente: "TOTAL",
                    monto: 300,
                    fechaPago: "2026-09-30T12:34:00-05:00",
                    referencia: "PAGO-ATC",
                    usuario: "Operador",
                },
            ],
        });
        render(<LiquidacionDetailModal readOnly item={item} onClose={vi.fn()} onChanged={vi.fn()} />);
        await waitFor(() => expect(screen.getByText("30/09/2026")).toBeVisible());
        expect(screen.getByText(/12:34/)).toBeVisible();
        expect(screen.getByText("99980001")).toBeVisible();
        expect(screen.getByText("Sueldo guardado")).toBeVisible();
        expect(screen.queryByText(/Recalcular puede/)).toBeNull();
        expect(screen.queryByRole("button", { name: "Reversar pago" })).toBeNull();
        expect(mocks.simulate).not.toHaveBeenCalled();
    });
    it("el detalle personal conserva el desglose sin simular ni ofrecer revisión o pagos", async () => {
        mocks.getApprovals.mockResolvedValue([]);
        mocks.getPayments.mockResolvedValue({
            resumen: { saldoTotal: 760, modalidad: "TOTAL" },
            movimientos: [
                {
                    id: 81,
                    idPagoOrigen: null,
                    tipoMovimiento: "PAGO",
                    componente: "TOTAL",
                    monto: 300,
                    fechaPago: "2026-09-30T12:00:00-05:00",
                    referencia: "PAGO-QA",
                    usuario: "QA",
                },
            ],
        });
        render(<LiquidacionDetailModal readOnly item={item} onClose={vi.fn()} onChanged={vi.fn()} />);
        await screen.findByText("Sueldo guardado");
        expect(mocks.simulate).not.toHaveBeenCalled();
        for (const name of ["Aprobar", "Rechazar", "Observar", "Recalcular", "Registrar pago", "Reabrir revisión"])
            expect(screen.queryByRole("button", { name })).toBeNull();
        expect(screen.queryByRole("button", { name: "Reversar pago" })).toBeNull();
        expect(screen.queryByLabelText("Comentario u observación")).toBeNull();
    });
    it("Sueldos/Cierres presentan identidad, saldo y pago parcial sin PK", () => {
        render(<DataTable {...tableProps} columns={liquidationColumns} data={liquidationRows([item])} />);
        expect(screen.getByText("99980001")).toBeTruthy();
        expect(screen.getByText(/760\.00/)).toBeTruthy();
        expect(screen.getByText("Pago parcial")).toBeTruthy();
        expect(screen.getByText("Pendiente")).toBeTruthy();
        expect(screen.queryByText("99101")).toBeNull();
    });
    it("una fila anulada no aparenta pendiente de pago", () => {
        render(<DataTable {...tableProps} columns={liquidationColumns} data={liquidationRows([{ ...item, estado: "ANULADA" }])} />);
        expect(screen.getByText("No pagable")).toBeTruthy();
        expect(screen.queryByText("Pago pendiente")).toBeNull();
    });
    it("Reportes agrupa DNI debajo del nombre y conserva cero y nulo", () => {
        render(
            <DataTable
                {...tableProps}
                columns={reporteColumns([
                    { key: "colaborador_nombre", label: "Colaborador" },
                    { key: "colaborador_documento", label: "Documento" },
                    { key: "total_pagar", label: "Total", kind: "money" },
                    { key: "total_pendiente", label: "Saldo", kind: "money" },
                ])}
                data={[{ id: 1, colaborador_nombre: "Ficticio", colaborador_documento: "99980001", total_pagar: 0, total_pendiente: null }]}
            />,
        );
        expect(screen.queryByRole("columnheader", { name: "Documento" })).toBeNull();
        expect(screen.getByText("99980001")).toBeTruthy();
        expect(screen.getByText(/0\.00/)).toBeTruthy();
        expect(screen.getByText("—")).toBeTruthy();
    });
    it("el desglose guardado no se reemplaza por una simulación nueva", async () => {
        mocks.simulate.mockResolvedValue({
            puedeCalcular: true,
            bloqueos: [],
            totalPagar: 9999,
            detalles: [{ ...item.detalles[0], conceptoNombre: "Nuevo cálculo estimado", importe: 9999 }],
        });
        mocks.getApprovals.mockResolvedValue([]);
        mocks.getPayments.mockResolvedValue({ resumen: { saldoTotal: 760, modalidad: "TOTAL" }, movimientos: [] });
        render(<LiquidacionDetailModal item={item} onClose={vi.fn()} onChanged={vi.fn()} />);
        await screen.findByText(/Nuevo cálculo estimado/);
        expect(screen.getByText("Sueldo guardado")).toBeTruthy();
        expect(screen.getByText(/Estimación con datos actuales/)).toBeTruthy();
    });
    it("no habilita registro de pago si falla la consulta del saldo", async () => {
        mocks.simulate.mockResolvedValue(null);
        mocks.getApprovals.mockResolvedValue([]);
        mocks.getPayments.mockRejectedValue(new Error("Sin acceso"));
        render(<LiquidacionDetailModal item={{ ...item, estado: "APROBADA" }} onClose={vi.fn()} onChanged={vi.fn()} />);
        await screen.findAllByRole("alert", { hidden: true });
        expect(screen.queryByRole("button", { name: "Registrar pago" })).toBeNull();
    });
    it("presenta tarifa redondeada como referencia y descuentos cero sin signo negativo", async () => {
        mocks.simulate.mockResolvedValue(null);
        mocks.getApprovals.mockResolvedValue([]);
        mocks.getPayments.mockResolvedValue({ resumen: { saldoTotal: 1250, modalidad: "TOTAL" }, movimientos: [] });
        render(
            <LiquidacionDetailModal
                item={{ ...item, totalDescuentos: 0, detalles: [{ ...item.detalles[0], cantidad: 27, tarifa: 46.296296, importe: 1250 }] }}
                onClose={vi.fn()}
                onChanged={vi.fn()}
            />,
        );
        await screen.findByText(/Cantidad: 27 · Tarifa:/);
        expect(screen.queryByText(/×/)).toBeNull();
        expect(screen.queryByText(/-S\/.*0\.00/)).toBeNull();
        expect(screen.queryByRole("button", { name: "Registrar pago" })).toBeNull();
    });
    it("el formulario de pago se completa con el saldo consultado, sin enviar un pago", async () => {
        mocks.getApprovals.mockResolvedValue([]);
        mocks.getPayments.mockResolvedValue({ resumen: { saldoTotal: 760, modalidad: "TOTAL" }, movimientos: [] });
        render(<LiquidacionDetailModal item={{ ...item, estado: "APROBADA" }} onClose={vi.fn()} onChanged={vi.fn()} />);
        await screen.findByRole("button", { name: "Confirmar Pago" });
        expect(screen.getByLabelText(/^Monto/)).toHaveProperty("value", "760");
        expect(screen.getByRole("button", { name: /Qué se Paga/ })).toBeTruthy();
        expect(screen.getByRole("textbox", { name: /^Referencia/ })).toHaveProperty("value", "");
    });
    it("permite confirmar reversa con referencia y motivo y llama al backend para el pago original", async () => {
        const onChanged = vi.fn();
        mocks.getApprovals.mockResolvedValue([]);
        mocks.getPayments.mockResolvedValue({
            resumen: { saldoTotal: 0, modalidad: "TOTAL" },
            movimientos: [
                {
                    id: 81,
                    idPagoOrigen: null,
                    tipoMovimiento: "PAGO",
                    componente: "TOTAL",
                    monto: 1060,
                    fechaPago: "2026-10-01T12:00:00-05:00",
                    referencia: "PAGO-QA",
                    usuario: "QA",
                },
            ],
        });
        mocks.reversePayment.mockResolvedValue({});
        render(<LiquidacionDetailModal item={{ ...item, estado: "PAGADA" }} onClose={vi.fn()} onChanged={onChanged} />);
        fireEvent.click(await screen.findByRole("button", { name: "Reversar pago" }));
        fireEvent.change(await screen.findByRole("textbox", { name: /Referencia de Reversa/ }), { target: { value: "REV-QA-01" } });
        fireEvent.change(await screen.findByRole("textbox", { name: /Motivo de Reversa/ }), { target: { value: "Prueba sintética" } });
        fireEvent.click(screen.getByRole("button", { name: "Confirmar reversa" }));
        await waitFor(() => expect(mocks.reversePayment).toHaveBeenCalledWith({ paymentId: 81, reference: "REV-QA-01", reason: "Prueba sintética" }));
        await waitFor(() => expect(onChanged).toHaveBeenCalledOnce());
    });
    it("no permite iniciar otra reversa si el movimiento ya tiene una asociada", async () => {
        mocks.getApprovals.mockResolvedValue([]);
        mocks.getPayments.mockResolvedValue({
            resumen: { saldoTotal: 1060, modalidad: "TOTAL" },
            movimientos: [
                {
                    id: 81,
                    idPagoOrigen: null,
                    tipoMovimiento: "PAGO",
                    componente: "TOTAL",
                    monto: 1060,
                    fechaPago: "2026-10-01T12:00:00-05:00",
                    referencia: "PAGO-QA",
                    usuario: "QA",
                },
                {
                    id: 82,
                    idPagoOrigen: 81,
                    tipoMovimiento: "REVERSA",
                    componente: "TOTAL",
                    monto: 1060,
                    fechaPago: "2026-10-02T12:00:00-05:00",
                    referencia: "REV-QA-01",
                    usuario: "QA",
                },
            ],
        });
        render(<LiquidacionDetailModal item={{ ...item, estado: "PAGADA" }} onClose={vi.fn()} onChanged={vi.fn()} />);
        await screen.findByText(/PAGO-QA/);
        expect(screen.queryByRole("button", { name: "Reversar pago" })).toBeNull();
    });
});
