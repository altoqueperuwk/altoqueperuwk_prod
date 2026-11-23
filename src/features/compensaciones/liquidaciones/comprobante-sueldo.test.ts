import { describe, expect, it } from "vitest";
import { comprobanteHtml, conciliarComprobante } from "./comprobante-sueldo";
import type { Liquidacion, PagoInfo } from "./liquidaciones.types";

const item = () =>
    ({
        estado: "PAGO_PARCIAL",
        colaboradorNombre: "ATC <script>alert(1)</script>",
        colaboradorDocumento: "99990001",
        periodoNombre: "Octubre 2026",
        numeroCalculo: 1,
        totalSueldo: 1250,
        totalBonos: 50,
        totalComisiones: 20,
        totalDescuentos: 10,
        totalPagar: 1310,
        totalPagado: 100,
        detalles: [
            { conceptoNombre: "Sueldo", naturaleza: "INGRESO", importe: 1250 },
            { conceptoNombre: "Bono", naturaleza: "INGRESO", importe: 50 },
            { conceptoNombre: "Comisión", naturaleza: "INGRESO", importe: 20 },
            { conceptoNombre: "Tardanza", naturaleza: "DESCUENTO", importe: 10 },
        ],
    }) as Liquidacion;
const payments = () =>
    ({
        resumen: { objetivoTotal: 1310, pagadoAcumulado: 100, saldoTotal: 1210 },
        movimientos: [
            { tipoMovimiento: "PAGO", monto: 150, fechaPago: "2026-10-18T09:00:00-05:00", referencia: "QA" },
            { tipoMovimiento: "REVERSA", monto: 50, fechaPago: "2026-10-18T10:00:00-05:00", referencia: "QA reversa" },
        ],
    }) as PagoInfo;
describe("Comprobante personal conciliado", () => {
    it("concilia sueldo, bonos, comisiones, descuentos y reversas sin asumir pago completo", () => {
        expect(conciliarComprobante(item(), payments())).toEqual({ total: 1310, pagado: 100, pendiente: 1210 });
        expect(comprobanteHtml(item(), payments())).toContain("PAGO_PARCIAL");
    });
    it("escapa contenido del usuario y aclara el alcance informativo", () => {
        const html = comprobanteHtml(item(), payments());
        expect(html).not.toContain("<script>");
        expect(html).toContain("&lt;script&gt;");
        expect(html).toContain("No sustituye una boleta legal");
    });
    it("rechaza diferencias en conceptos, pagos o saldo", () => {
        const a = item();
        a.detalles[0].importe++;
        expect(() => conciliarComprobante(a, payments())).toThrow(/conceptos/);
        const p = payments();
        p.movimientos[0].monto++;
        expect(() => conciliarComprobante(item(), p)).toThrow(/movimientos/);
        const p2 = payments();
        p2.resumen.saldoTotal++;
        expect(() => conciliarComprobante(item(), p2)).toThrow(/movimientos/);
    });
    it("no emite un sueldo sin aprobación ni importes inválidos", () => {
        expect(() => comprobanteHtml({ ...item(), estado: "CALCULADA" }, payments())).toThrow(/aprobado/);
        expect(() => conciliarComprobante({ ...item(), totalBonos: NaN }, payments())).toThrow(/inválido/);
    });
});
