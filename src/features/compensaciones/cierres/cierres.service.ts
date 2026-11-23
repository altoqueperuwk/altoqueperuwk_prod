import { supabase } from "@/lib/supabase";
import type { PeriodoCompensacion } from "../liquidaciones/liquidaciones.types";
import type { AjusteCatalogo, AjusteCompensacion, AjusteCreateValues, CierreIntegridad, CierreMensual, CierreTotales, CierreValidacion } from "./cierres.types";

type JsonRecord = Record<string, unknown>;
const recordValue = (value: unknown): JsonRecord => (value && typeof value === "object" && !Array.isArray(value) ? (value as JsonRecord) : {});
const arrayValue = (value: unknown): JsonRecord[] => (Array.isArray(value) ? value.map(recordValue) : []);
const numberValue = (value: unknown) => (Number.isFinite(Number(value)) ? Number(value) : 0);
const stringOrNull = (value: unknown) => (value === null || value === undefined || value === "" ? null : String(value));
const rpc = async <T>(name: string, params: JsonRecord): Promise<T> => {
    const { data, error } = await supabase.rpc(name, params);
    if (error) throw error;
    return data as T;
};
const mapTotals = (value: unknown): CierreTotales => {
    const row = recordValue(value);
    return {
        totalColaboradores: numberValue(row.total_colaboradores),
        totalSueldo: numberValue(row.total_sueldo),
        totalBonos: numberValue(row.total_bonos),
        totalComisiones: numberValue(row.total_comisiones),
        totalDescuentos: numberValue(row.total_descuentos),
        totalPagar: numberValue(row.total_pagar),
        totalPagado: numberValue(row.total_pagado),
        totalPendiente: numberValue(row.total_pendiente),
    };
};

export const cierresService = {
    async getPeriods(): Promise<PeriodoCompensacion[]> {
        const data = await rpc<unknown>("f_get_compensacion_cierre_periodos", {});
        if (!Array.isArray(data)) throw new Error("No se recibió el catálogo de períodos de Cierres. Actualiza la consulta.");
        return arrayValue(data).map((row): PeriodoCompensacion => {
            const id = Number(row.id);
            if (!Number.isSafeInteger(id) || id <= 0 || typeof row.estado_periodo !== "string")
                throw new Error("El catálogo de períodos de Cierres está incompleto. Actualiza la consulta.");
            return {
                id,
                periodo: String(row.periodo ?? ""),
                nombre: String(row.nombre ?? ""),
                fechaInicio: String(row.fecha_inicio ?? ""),
                fechaFin: String(row.fecha_fin ?? ""),
                estado: row.estado_periodo,
                numeroCalculo: numberValue(row.numero_calculo),
                totalLiquidaciones: null,
                liquidacionesPendientes: null,
                totalPagar: null,
                totalPagado: null,
                solicitudesAsistenciaPendientes: null,
                eventosPendientes: null,
            };
        });
    },
    async prevalidate(periodId: number, requireFullPayment: boolean): Promise<CierreValidacion> {
        const row = recordValue(
            await rpc<unknown>("f_get_tb_compensacion_cierre_prevalidar", { p_exigir_pago_total: requireFullPayment, p_id_periodo: periodId }),
        );
        const totals = recordValue(row.totales);
        if (
            numberValue(row.id_periodo) !== periodId ||
            typeof row.puede_cerrar !== "boolean" ||
            !Array.isArray(row.bloqueos) ||
            !Array.isArray(row.advertencias) ||
            !["EXIGIR_PAGO_TOTAL", "PERMITIR_CUENTAS_POR_PAGAR"].includes(String(row.politica_pago)) ||
            [
                "total_colaboradores",
                "total_sueldo",
                "total_bonos",
                "total_comisiones",
                "total_descuentos",
                "total_pagar",
                "total_pagado",
                "total_pendiente",
            ].some((key) => totals[key] == null || totals[key] === "" || !Number.isFinite(Number(totals[key])))
        )
            throw new Error("La prevalidación está incompleta. Actualiza antes de cerrar.");
        const messages = (value: unknown) =>
            arrayValue(value).map((item) => ({
                codigo: String(item.codigo ?? ""),
                mensaje: String(item.mensaje ?? ""),
                cantidad: item.cantidad === null || item.cantidad === undefined ? null : numberValue(item.cantidad),
            }));
        return {
            version: typeof row.version === "string" && row.version.trim() ? row.version : undefined,
            idPeriodo: numberValue(row.id_periodo),
            periodo: String(row.periodo ?? ""),
            estadoPeriodo: String(row.estado_periodo ?? ""),
            politicaPago: String(row.politica_pago ?? ""),
            puedeCerrar: row.puede_cerrar === true,
            bloqueos: messages(row.bloqueos),
            advertencias: messages(row.advertencias),
            totales: mapTotals(row.totales),
        };
    },
    close: async (periodId: number, requireFullPayment: boolean, version: string) => {
        if (!Number.isSafeInteger(periodId) || periodId <= 0 || typeof version !== "string" || !version.trim())
            throw new Error("Actualiza la prevalidación para obtener una versión válida antes de cerrar.");
        return rpc<JsonRecord>("f_post_compensacion_cierre_versionado", {
            p_exigir_pago_total: requireFullPayment,
            p_id_periodo: periodId,
            p_version: version,
        });
    },
    reopen: (periodId: number, reason: string) => rpc<JsonRecord>("f_post_tb_compensacion_cierre_reabrir", { p_id_periodo: periodId, p_motivo: reason.trim() }),
    async getClosures(periodId: number): Promise<CierreMensual[]> {
        const data = await rpc<unknown[]>("f_get_tb_compensacion_cierre", { p_id: null, p_id_periodo: periodId, p_incluir_detalle: true });
        if (!Array.isArray(data)) throw new Error("No se recibió el historial de cierres. Actualiza la consulta.");
        return arrayValue(data).map((row) => ({
            id: numberValue(row.id),
            idPeriodo: numberValue(row.id_periodo),
            periodo: String(row.periodo ?? ""),
            periodoNombre: String(row.periodo_nombre ?? ""),
            numeroVersion: numberValue(row.numero_version),
            estado: String(row.estado_cierre ?? ""),
            ...mapTotals(row),
            snapshot: recordValue(row.snapshot_resumen),
            hashIntegridad: String(row.hash_integridad ?? ""),
            motivoReapertura: stringOrNull(row.motivo_reapertura),
            fechaCierre: String(row.fecha_cierre ?? ""),
            fechaReversion: stringOrNull(row.fecha_reversion),
            liquidaciones: arrayValue(row.liquidaciones).map((item) => {
                const collaborator = recordValue(item.colaborador_snapshot);
                return {
                    id: numberValue(item.id),
                    idLiquidacion: numberValue(item.id_liquidacion),
                    idColaborador: numberValue(item.id_colaborador),
                    colaboradorNombre: String(collaborator.nombre_completo ?? collaborator.nombre ?? `Colaborador ${item.id_colaborador}`),
                    totalPagar: numberValue(item.total_pagar),
                    totalPagado: numberValue(item.total_pagado),
                    hashIntegridad: String(item.hash_integridad ?? ""),
                };
            }),
        }));
    },
    async validateIntegrity(closureId: number): Promise<CierreIntegridad> {
        const row = recordValue(await rpc<unknown>("f_get_tb_compensacion_cierre_validar_integridad", { p_id_cierre: closureId }));
        return {
            idCierre: numberValue(row.id_cierre),
            hashAlmacenado: String(row.hash_almacenado ?? ""),
            hashRecalculado: String(row.hash_recalculado ?? ""),
            resumenIntegro: Boolean(row.resumen_integro),
            lineasInvalidas: numberValue(row.lineas_invalidas),
            indiceLineasIntegro: Boolean(row.indice_lineas_integro),
            integro: Boolean(row.integro),
        };
    },
    async getAdjustmentCatalog(periodId: number): Promise<AjusteCatalogo> {
        const row = recordValue(await rpc<unknown>("f_get_tb_compensacion_ajuste_catalogo", { p_id_periodo_destino: periodId }));
        return {
            colaboradores: arrayValue(row.colaboradores).map((item) => ({
                id: numberValue(item.id),
                nombre: String(item.nombre ?? ""),
                documento: String(item.documento ?? ""),
                sucursal: String(item.sucursal ?? ""),
            })),
            conceptos: arrayValue(row.conceptos).map((item) => ({
                id: numberValue(item.id),
                codigo: String(item.codigo ?? ""),
                nombre: String(item.nombre ?? ""),
                categoria: String(item.categoria ?? ""),
                naturaleza: String(item.naturaleza ?? "INGRESO") as "INGRESO" | "DESCUENTO",
            })),
        };
    },
    async getAdjustments(periodId: number): Promise<AjusteCompensacion[]> {
        const data = await rpc<unknown[]>("f_get_tb_compensacion_ajuste", {
            p_estado_ajuste: null,
            p_id: null,
            p_id_colaborador: null,
            p_id_periodo_destino: periodId,
        });
        if (!Array.isArray(data)) throw new Error("No se recibió la consulta de ajustes. Actualiza la consulta.");
        return arrayValue(data).map((row) => ({
            id: numberValue(row.id),
            idPeriodoDestino: numberValue(row.id_periodo_destino),
            periodoDestino: String(row.periodo_destino ?? ""),
            idColaborador: numberValue(row.id_colaborador),
            colaboradorNombre: String(row.colaborador_nombre ?? ""),
            colaboradorDocumento: String(row.colaborador_documento ?? ""),
            idConcepto: numberValue(row.id_concepto),
            conceptoNombre: String(row.concepto_nombre ?? ""),
            naturaleza: String(row.naturaleza ?? ""),
            monto: numberValue(row.monto),
            motivo: String(row.motivo ?? ""),
            evidencia: Array.isArray(row.evidencia) ? row.evidencia : [],
            estado: String(row.estado_ajuste ?? ""),
            fechaSolicitud: String(row.fecha_solicitud ?? ""),
        }));
    },
    createAdjustment: (values: AjusteCreateValues) =>
        rpc<JsonRecord>("f_post_tb_compensacion_ajuste", {
            p_evidencia: [
                ...(values.evidenceUrl.trim() ? [{ tipo: "SUSTENTO", url: values.evidenceUrl.trim() }] : []),
                ...(values.requestKey ? [{ tipo: "SOLICITUD_AJUSTE", clave: values.requestKey }] : []),
            ],
            p_id_colaborador: values.collaboratorId,
            p_id_concepto: values.conceptId,
            p_id_detalle_origen: null,
            p_id_periodo_destino: values.periodId,
            p_monto: values.amount,
            p_motivo: values.reason.trim(),
            p_naturaleza: values.nature,
        }),
    decideAdjustment: (id: number, decision: "APROBADO" | "RECHAZADO", comment: string) =>
        rpc<JsonRecord>("f_post_tb_compensacion_ajuste_decidir", { p_comentario: comment.trim() || null, p_decision: decision, p_id_ajuste: id }),
    annulAdjustment: (id: number, reason: string) => rpc<JsonRecord>("f_post_tb_compensacion_ajuste_anular", { p_id_ajuste: id, p_motivo: reason.trim() }),
};
