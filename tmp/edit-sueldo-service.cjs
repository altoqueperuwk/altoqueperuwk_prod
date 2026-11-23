const fs=require('node:fs');
const p='src/features/compensaciones/liquidaciones/liquidaciones.service.ts';let s=fs.readFileSync(p,'utf8');
const a=s.indexOf('    async getPayments('),b=s.indexOf('    pay(',a);
s=s.slice(0,a)+`    async getPayments(id: number): Promise<PagoInfo> {
        const data = recordValue(await rpc<unknown>("f_get_tb_compensacion_pago", { p_id_liquidacion: id }));
        const summary = recordValue(data.resumen);
        if (!Array.isArray(data.movimientos) || (data.id_liquidacion !== undefined && Number(data.id_liquidacion) !== id)) {
            throw new Error("No se pudo verificar el historial de pagos. Actualiza antes de continuar.");
        }
        return {
            resumen: {
                objetivoTotal: financialNumber(summary.objetivo_total), objetivoSueldo: financialNumber(summary.objetivo_sueldo),
                objetivoComisiones: financialNumber(summary.objetivo_comisiones), pagadoAcumulado: financialNumber(summary.pagado_acumulado),
                saldoTotal: financialNumber(summary.saldo_total), saldoSueldo: financialNumber(summary.saldo_sueldo),
                saldoComisiones: financialNumber(summary.saldo_comisiones), modalidad: nullableString(summary.modalidad),
            },
            movimientos: data.movimientos.map((value) => {
                const row = recordValue(value);
                if (!Number.isSafeInteger(Number(row.id)) || Number(row.id) <= 0 || !["PAGO", "REVERSA"].includes(String(row.tipo_movimiento))) {
                    throw new Error("El historial de pagos está incompleto. Actualiza antes de continuar.");
                }
                return { id: Number(row.id), idPagoOrigen: nullableNumber(row.id_pago_origen), tipoMovimiento: String(row.tipo_movimiento),
                    componente: String(row.componente ?? ""), monto: financialNumber(row.monto), fechaPago: String(row.fecha_pago ?? ""),
                    medioPago: nullableString(row.medio_pago), referencia: String(row.referencia ?? ""), observacion: nullableString(row.observacion), usuario: String(row.usuario ?? "") };
            }),
        };
    },
`+s.slice(b);fs.writeFileSync(p,s);
const t='src/features/compensaciones/liquidaciones/liquidaciones.service.test.ts';s=fs.readFileSync(t,'utf8').replace('objetivo_total: 100, pagado_acumulado: 0, saldo_total: 100','objetivo_total: 100, objetivo_sueldo: 80, objetivo_comisiones: 20, pagado_acumulado: 0, saldo_total: 100, saldo_sueldo: 80, saldo_comisiones: 20');fs.writeFileSync(t,s);
