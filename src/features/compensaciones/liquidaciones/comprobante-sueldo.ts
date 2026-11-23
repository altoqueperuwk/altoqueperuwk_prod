import type { Liquidacion, PagoInfo } from "./liquidaciones.types";

const cents = (value: number) => {
    if (typeof value !== "number" || !Number.isFinite(value)) throw new Error("Importe inválido en el comprobante");
    return Math.round(value * 100);
};
/** Contrasta tres fuentes: cabecera, conceptos persistidos y movimientos de pago. */
export const conciliarComprobante = (item: Liquidacion, payments: PagoInfo) => {
    const total = cents(item.totalPagar);
    const components = cents(item.totalSueldo) + cents(item.totalBonos) + cents(item.totalComisiones) - cents(item.totalDescuentos);
    const details = item.detalles.reduce((sum, d) => sum + (d.naturaleza === "DESCUENTO" ? -1 : 1) * cents(d.importe), 0);
    const paid = payments.movimientos.reduce((sum, p) => sum + (p.tipoMovimiento === "REVERSA" ? -1 : 1) * cents(p.monto), 0);
    if (total !== components || total !== details)
        throw new Error("Los conceptos del sueldo no concilian con el total. Actualiza y solicita revisión administrativa.");
    if (
        paid !== cents(item.totalPagado) ||
        paid !== cents(payments.resumen.pagadoAcumulado) ||
        total !== cents(payments.resumen.objetivoTotal) ||
        total - paid !== cents(payments.resumen.saldoTotal)
    )
        throw new Error("Los movimientos de pago no concilian. Actualiza antes de descargar el comprobante.");
    if (paid < 0 || paid > total) throw new Error("El importe pagado está fuera del saldo del sueldo.");
    return { total: total / 100, pagado: paid / 100, pendiente: (total - paid) / 100 };
};
const escape = (value: unknown) =>
    String(value ?? "")
        .replaceAll("&", "&amp;")
        .replaceAll("<", "&lt;")
        .replaceAll(">", "&gt;")
        .replaceAll('"', "&quot;")
        .replaceAll("'", "&#39;");
const money = (v: number) => new Intl.NumberFormat("es-PE", { style: "currency", currency: "PEN" }).format(v);
export const comprobanteHtml = (item: Liquidacion, payments: PagoInfo) => {
    if (!["APROBADA", "PAGO_PARCIAL", "PAGADA"].includes(item.estado)) throw new Error("El sueldo debe estar aprobado para emitir el comprobante.");
    const summary = conciliarComprobante(item, payments);
    return `<!doctype html><html lang="es"><head><meta charset="utf-8"><title>Comprobante de sueldo</title><style>body{font-family:Arial,sans-serif;max-width:900px;margin:32px auto;padding:16px;color:#101828}table{width:100%;border-collapse:collapse;margin:20px 0}th,td{text-align:left;padding:10px;border-bottom:1px solid #ddd}h1{font-size:24px}td:last-child{text-align:right}p{line-height:1.6}@media print{body{margin:0;max-width:none}}</style></head><body><h1>Al Toque Perú · Comprobante de sueldo</h1><p>${escape(item.colaboradorNombre)}<br>Documento: ${escape(item.colaboradorDocumento)}<br>Período: ${escape(item.periodoNombre)} · Cálculo v${escape(item.numeroCalculo)}<br>Estado: ${escape(item.estado)}</p><table><thead><tr><th>Concepto</th><th>Monto</th></tr></thead><tbody>${item.detalles.map((d) => `<tr><td>${escape(d.conceptoNombre)}</td><td>${d.naturaleza === "DESCUENTO" ? "−" : ""}${escape(money(d.importe))}</td></tr>`).join("")}</tbody></table><p>Total: ${escape(money(summary.total))}<br>Pagado neto de reversas: ${escape(money(summary.pagado))}<br>Saldo pendiente: ${escape(money(summary.pendiente))}</p><h2>Movimientos registrados</h2><table><thead><tr><th>Fecha</th><th>Movimiento</th><th>Referencia</th><th>Monto</th></tr></thead><tbody>${payments.movimientos.map((p) => `<tr><td>${escape(new Intl.DateTimeFormat("es-PE", { timeZone: "America/Lima" }).format(new Date(p.fechaPago)))}</td><td>${escape(p.tipoMovimiento)}</td><td>${escape(p.referencia)}</td><td>${p.tipoMovimiento === "REVERSA" ? "−" : ""}${escape(money(p.monto))}</td></tr>`).join("")}</tbody></table><p>Documento informativo del sistema. No sustituye una boleta legal ni acredita importes pendientes como pagados. Puedes imprimirlo o guardarlo como PDF desde tu navegador.</p></body></html>`;
};

export const descargarComprobante = (item: Liquidacion, payments: PagoInfo) => {
    const blob = new Blob([comprobanteHtml(item, payments)], { type: "text/html;charset=utf-8" });
    const url = URL.createObjectURL(blob);
    const link = document.createElement("a");
    link.href = url;
    link.download = `comprobante-sueldo-v${item.numeroCalculo}.html`;
    document.body.appendChild(link);
    link.click();
    link.remove();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
};
