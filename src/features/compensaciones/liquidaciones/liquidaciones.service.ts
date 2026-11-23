import { supabase } from "@/lib/supabase";
import type {
    AprobacionLiquidacion,
    Liquidacion,
    LiquidacionDecision,
    LiquidacionDetalle,
    LiquidacionRevision,
    LiquidacionSimulacion,
    PagoInfo,
    PeriodoCompensacion,
} from "./liquidaciones.types";
import { pagoFechaISO } from "./pago-fecha";

type JsonRecord = Record<string, unknown>;
const recordValue = (value: unknown): JsonRecord => (value && typeof value === "object" && !Array.isArray(value) ? (value as JsonRecord) : {});
const arrayValue = (value: unknown): JsonRecord[] => (Array.isArray(value) ? value.map(recordValue) : []);
const numberValue = (value: unknown) => (Number.isFinite(Number(value)) ? Number(value) : 0);
const nullableNumber = (value: unknown) => (value === null || value === undefined || value === "" ? null : numberValue(value));
const nullableString = (value: unknown) => (value === null || value === undefined || value === "" ? null : String(value));
const rpc = async <T>(name: string, params: JsonRecord): Promise<T> => {
    const { data, error } = await supabase.rpc(name, params);
    if (error) throw error;
    return data as T;
};
const financialNumber = (value: unknown): number => {
    if ((typeof value !== "number" && typeof value !== "string") || (typeof value === "string" && !value.trim()) || !Number.isFinite(Number(value))) {
        throw new Error("No se pudo verificar el resumen de pagos. Actualiza antes de continuar.");
    }
    return Number(value);
};
const mapDetail = (value: unknown): LiquidacionDetalle => {
    const row = recordValue(value);
    return {
        id: numberValue(row.id),
        tipoOrigen: String(row.tipo_origen ?? ""),
        conceptoNombre: String(row.concepto_nombre_snapshot ?? row.concepto_nombre ?? ""),
        categoria: String(row.categoria_snapshot ?? row.categoria ?? ""),
        naturaleza: String(row.naturaleza_snapshot ?? row.naturaleza ?? ""),
        formula: nullableString(row.formula_snapshot),
        baseCalculo: numberValue(row.base_calculo),
        cantidad: numberValue(row.cantidad),
        tarifa: numberValue(row.tarifa),
        importe: numberValue(row.importe),
    };
};

export const liquidacionesService = {
    async getReview(id: number): Promise<LiquidacionRevision> {
        const row = recordValue(await rpc<unknown>("f_get_compensacion_sueldo_revision", { p_id_liquidacion: id }));
        const flags = ["fuente_vigente", "puede_aprobar", "puede_observar", "puede_rechazar", "puede_reabrir", "puede_pagar"] as const;
        if (
            Number(row.id) !== id ||
            typeof row.version !== "string" ||
            !row.version.trim() ||
            typeof row.estado !== "string" ||
            flags.some((key) => typeof row[key] !== "boolean")
        ) {
            throw new Error("No se pudo verificar la revisión del sueldo. Actualiza antes de continuar.");
        }
        return {
            id,
            version: row.version,
            estado: row.estado,
            motivo: typeof row.motivo === "string" ? row.motivo : "",
            ...Object.fromEntries(flags.map((key) => [key, row[key]])),
        } as LiquidacionRevision;
    },
    reviewDecision(id: number, version: string, action: LiquidacionDecision, comment: string) {
        if (
            !Number.isSafeInteger(id) ||
            id <= 0 ||
            !version.trim() ||
            !["APROBAR", "OBSERVAR", "RECHAZAR", "REABRIR"].includes(action) ||
            comment.trim().length < 10
        ) {
            throw new Error("Actualiza la revisión e indica un motivo de al menos diez caracteres.");
        }
        return rpc<JsonRecord>("f_post_compensacion_sueldo_revision", {
            p_id_liquidacion: id,
            p_version: version,
            p_accion: action,
            p_comentario: comment.trim(),
        });
    },
    async getPeriods(): Promise<PeriodoCompensacion[]> {
        const data = await rpc<unknown[]>("f_get_tb_compensacion_periodo", {
            p_estado_periodo: null,
            p_id: null,
            p_periodo_desde: null,
            p_periodo_hasta: null,
        });
        if (!Array.isArray(data)) throw new Error("No se recibió la consulta de períodos. Actualiza antes de continuar.");
        return arrayValue(data).map((row) => ({
            id: numberValue(row.id),
            periodo: String(row.periodo ?? ""),
            nombre: String(row.nombre ?? ""),
            fechaInicio: String(row.fecha_inicio ?? ""),
            fechaFin: String(row.fecha_fin ?? ""),
            estado: String(row.estado_periodo ?? ""),
            numeroCalculo: numberValue(row.numero_calculo),
            totalLiquidaciones: nullableNumber(row.total_liquidaciones),
            liquidacionesPendientes: nullableNumber(row.liquidaciones_pendientes),
            totalPagar: nullableNumber(row.total_pagar),
            totalPagado: nullableNumber(row.total_pagado),
            solicitudesAsistenciaPendientes: nullableNumber(row.solicitudes_asistencia_pendientes),
            eventosPendientes: nullableNumber(row.eventos_pendientes),
        }));
    },
    async getList(filters: { periodId: number; status: string; search: string; page: number; pageSize: number }) {
        const data = recordValue(
            await rpc<unknown>("f_get_tb_compensacion_liquidacion", {
                p_busqueda: filters.search.trim() || null,
                p_estado_liquidacion: filters.status || null,
                p_id: null,
                p_id_colaborador: null,
                p_id_periodo: filters.periodId || null,
                p_pagina: filters.page,
                p_tamano_pagina: filters.pageSize,
            }),
        );
        if (!Array.isArray(data.items) || !Number.isSafeInteger(Number(data.total_paginas)) || Number(data.total_paginas) < 0)
            throw new Error("No se recibió la consulta de sueldos. Actualiza antes de continuar.");
        return {
            items: arrayValue(data.items).map((row): Liquidacion => ({
                id: numberValue(row.id),
                idPeriodo: numberValue(row.id_periodo),
                idColaborador: numberValue(row.id_colaborador),
                periodoNombre: String(row.periodo_nombre ?? ""),
                colaboradorNombre: String(row.colaborador_nombre ?? ""),
                colaboradorDocumento: String(row.colaborador_documento ?? ""),
                numeroCalculo: numberValue(row.numero_calculo),
                estado: String(row.estado_liquidacion ?? ""),
                totalSueldo: financialNumber(row.total_sueldo),
                totalBonos: financialNumber(row.total_bonos),
                totalComisiones: financialNumber(row.total_comisiones),
                totalDescuentos: financialNumber(row.total_descuentos),
                totalPagar: financialNumber(row.total_pagar),
                totalPagado: financialNumber(row.total_pagado),
                observacion: nullableString(row.observacion),
                fechaCalculo: String(row.fecha_calculo ?? ""),
                detalles: arrayValue(row.detalles).map(mapDetail),
            })),
            totalPages: numberValue(data.total_paginas),
        };
    },
    calculateBatch(periodId: number) {
        return rpc<JsonRecord>("f_post_tb_compensacion_liquidacion_calcular_lote", {
            p_detener_si_error: false,
            p_id_periodo: periodId,
            p_ids_colaborador: null,
            p_observacion: "Cálculo iniciado desde la bandeja de liquidaciones",
        });
    },
    calculate(periodId: number, collaboratorId: number, observation?: string) {
        return rpc<JsonRecord>("f_post_tb_compensacion_liquidacion_calcular", {
            p_id_colaborador: collaboratorId,
            p_id_periodo: periodId,
            p_observacion: observation?.trim() || null,
        });
    },
    async simulate(periodId: number, collaboratorId: number): Promise<LiquidacionSimulacion> {
        const row = recordValue(await rpc<unknown>("f_get_tb_compensacion_liquidacion_simular", { p_id_colaborador: collaboratorId, p_id_periodo: periodId }));
        return {
            puedeCalcular: Boolean(row.puede_calcular),
            bloqueos: arrayValue(row.bloqueos).map((item) => ({ codigo: String(item.codigo ?? ""), mensaje: String(item.mensaje ?? "") })),
            totalSueldo: numberValue(row.total_sueldo),
            totalBonos: numberValue(row.total_bonos),
            totalComisiones: numberValue(row.total_comisiones),
            totalDescuentos: numberValue(row.total_descuentos),
            totalPagar: numberValue(row.total_pagar),
            detalles: arrayValue(row.detalles).map(mapDetail),
        };
    },
    approve: (id: number, comment: string) =>
        rpc<JsonRecord>("f_patch_tb_compensacion_liquidacion_aprobar", { p_comentario: comment.trim() || null, p_id_liquidacion: id }),
    observe: (id: number, comment: string) =>
        rpc<JsonRecord>("f_patch_tb_compensacion_liquidacion_observar", { p_comentario: comment.trim(), p_id_liquidacion: id }),
    reject: (id: number, comment: string) =>
        rpc<JsonRecord>("f_patch_tb_compensacion_liquidacion_rechazar", { p_comentario: comment.trim(), p_id_liquidacion: id }),
    reopen: (id: number, reason: string) =>
        rpc<JsonRecord>("f_patch_tb_compensacion_liquidacion_reabrir_revision", { p_id_liquidacion: id, p_motivo: reason.trim() }),
    async getApprovals(id: number): Promise<AprobacionLiquidacion[]> {
        const data = await rpc<unknown[]>("f_get_tb_compensacion_liquidacion_aprobacion", { p_id_liquidacion: id });
        return arrayValue(data).map((row) => ({
            id: numberValue(row.id),
            numeroPaso: numberValue(row.numero_paso),
            etapa: String(row.etapa ?? ""),
            decision: String(row.decision ?? ""),
            comentario: nullableString(row.comentario),
            usuario: String(row.usuario_aprueba ?? ""),
            fecha: String(row.fecha_aprobacion ?? ""),
        }));
    },
    async getPayments(id: number): Promise<PagoInfo> {
        const data = recordValue(await rpc<unknown>("f_get_tb_compensacion_pago", { p_id_liquidacion: id }));
        const summary = recordValue(data.resumen);
        if (!Array.isArray(data.movimientos) || (data.id_liquidacion !== undefined && Number(data.id_liquidacion) !== id)) {
            throw new Error("No se pudo verificar el historial de pagos. Actualiza antes de continuar.");
        }
        return {
            resumen: {
                objetivoTotal: financialNumber(summary.objetivo_total),
                objetivoSueldo: financialNumber(summary.objetivo_sueldo),
                objetivoComisiones: financialNumber(summary.objetivo_comisiones),
                pagadoAcumulado: financialNumber(summary.pagado_acumulado),
                saldoTotal: financialNumber(summary.saldo_total),
                saldoSueldo: financialNumber(summary.saldo_sueldo),
                saldoComisiones: financialNumber(summary.saldo_comisiones),
                modalidad: nullableString(summary.modalidad),
            },
            movimientos: data.movimientos.map((value) => {
                const row = recordValue(value);
                if (!Number.isSafeInteger(Number(row.id)) || Number(row.id) <= 0 || !["PAGO", "REVERSA"].includes(String(row.tipo_movimiento))) {
                    throw new Error("El historial de pagos está incompleto. Actualiza antes de continuar.");
                }
                return {
                    id: Number(row.id),
                    idPagoOrigen: nullableNumber(row.id_pago_origen),
                    tipoMovimiento: String(row.tipo_movimiento),
                    componente: String(row.componente ?? ""),
                    monto: financialNumber(row.monto),
                    fechaPago: String(row.fecha_pago ?? ""),
                    medioPago: nullableString(row.medio_pago),
                    referencia: String(row.referencia ?? ""),
                    observacion: nullableString(row.observacion),
                    usuario: String(row.usuario ?? ""),
                };
            }),
        };
    },
    pay(values: { liquidationId: number; component: string; amount: number; paidAt: string; reference: string; method: string; observation: string }) {
        return rpc<JsonRecord>("f_post_tb_compensacion_pago", {
            p_componente: values.component,
            p_fecha_pago: pagoFechaISO(values.paidAt),
            p_id_cuenta_pago: null,
            p_id_liquidacion: values.liquidationId,
            p_medio_pago: values.method.trim() || null,
            p_monto: values.amount,
            p_observacion: values.observation.trim() || null,
            p_referencia: values.reference.trim(),
        });
    },
    reversePayment(values: { paymentId: number; reference: string; reason: string }) {
        return rpc<JsonRecord>("f_post_tb_compensacion_pago_reversar", {
            p_id_pago: values.paymentId,
            p_motivo: values.reason.trim(),
            p_referencia: values.reference.trim(),
        });
    },
};
