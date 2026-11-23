import { beforeEach, describe, expect, it, vi } from "vitest";
import { liquidacionesService } from "./liquidaciones.service";

const { rpcMock } = vi.hoisted(() => ({ rpcMock: vi.fn() }));
vi.mock("@/lib/supabase", () => ({ supabase: { rpc: rpcMock } }));

describe("liquidaciones: movimientos y reversas", () => {
    beforeEach(() => rpcMock.mockReset());

    it("conserva el vínculo de una reversa con su pago original", async () => {
        rpcMock.mockResolvedValue({
            data: {
                resumen: {
                    objetivo_total: 100,
                    objetivo_sueldo: 80,
                    objetivo_comisiones: 20,
                    pagado_acumulado: 0,
                    saldo_total: 100,
                    saldo_sueldo: 80,
                    saldo_comisiones: 20,
                },
                movimientos: [
                    { id: 21, tipo_movimiento: "PAGO", componente: "TOTAL", monto: 100, referencia: "PAGO-QA" },
                    { id: 22, tipo_movimiento: "REVERSA", componente: "TOTAL", monto: 100, referencia: "REV-QA", id_pago_origen: 21 },
                ],
            },
            error: null,
        });

        const result = await liquidacionesService.getPayments(5);

        expect(result.movimientos.map(({ id, idPagoOrigen }) => ({ id, idPagoOrigen }))).toEqual([
            { id: 21, idPagoOrigen: null },
            { id: 22, idPagoOrigen: 21 },
        ]);
        expect(rpcMock).toHaveBeenCalledWith("f_get_tb_compensacion_pago", { p_id_liquidacion: 5 });
    });

    it("envía la referencia y el motivo a la RPC autorizada de reversa", async () => {
        rpcMock.mockResolvedValue({ data: { id_reversa: 22 }, error: null });

        await liquidacionesService.reversePayment({ paymentId: 21, reference: " REV-QA ", reason: " Reversa sintética " });

        expect(rpcMock).toHaveBeenCalledExactlyOnceWith("f_post_tb_compensacion_pago_reversar", {
            p_id_pago: 21,
            p_motivo: "Reversa sintética",
            p_referencia: "REV-QA",
        });
    });
});
