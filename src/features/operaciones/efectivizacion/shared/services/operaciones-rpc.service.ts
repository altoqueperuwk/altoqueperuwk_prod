import { supabase } from "@/lib/supabase";
import { conSenalSolicitud } from "@/features/operaciones/efectivizacion/shared/utils/senal-solicitud";
import { rpcWithLockRetry } from "@/lib/rpc-lock-retry";
import type {
    CajaOperativa,
    CajaOperativaCierre,
    OperacionAsistidaKpi,
    OperacionBandejaBadge,
    OperacionCargaExcelRollback,
    OperacionCajaMovimiento,
    OperacionEmpresaBadge,
    OperacionProceso,
    RecaudacionOperacionInfo,
    RecaudacionReglaAbono,
    RutaGananciaEspecial,
    RutaOperacionCaja,
    RutaOperacionKpi,
    SafetyPayKpi,
} from "@/features/operaciones/efectivizacion/shared/types/operaciones.types";

const formatMoney = (value: unknown) => {
    const amount = Number(value ?? 0);
    return `S/ ${Number.isFinite(amount) ? amount.toLocaleString("es-PE", { minimumFractionDigits: 2, maximumFractionDigits: 2 }) : "0.00"}`;
};

const buildRpcErrorMessage = (payload: Record<string, unknown>) => {
    if (payload.codigo === "SALDO_INSUFICIENTE_BLOQUE") {
        const boxes = Array.isArray(payload.detalle_cajas) ? payload.detalle_cajas : [];
        if (boxes.length > 1) {
            return "Saldo insuficiente para procesar el bloque. Revisa el saldo disponible de cada caja operativa.";
        }

        return `Saldo insuficiente para procesar el bloque. Saldo actual: ${formatMoney(payload.saldo_disponible)}. Total a transferir: ${formatMoney(payload.monto_requerido)}. Faltante: ${formatMoney(payload.monto_faltante)}. No se procesó ninguna operación.`;
    }

    if (payload.codigo === "SALDO_INSUFICIENTE") {
        return `Saldo insuficiente en caja actual. Disponible: ${formatMoney(payload.saldo_disponible)}. Requerido: ${formatMoney(payload.monto_requerido)}.`;
    }

    const message = String(payload.error ?? "Error en la operacion.");
    const details = Array.isArray(payload.detalle)
        ? payload.detalle
            .map((item) => {
                if (!item || typeof item !== "object") return null;
                const detail = item as Record<string, unknown>;
                return detail.id != null && detail.motivo
                    ? `Operacion ${detail.id}: ${String(detail.motivo)}`
                    : null;
            })
            .filter(Boolean)
            .join("; ")
        : "";

    return details ? `${message} ${details}` : message;
};

const normalizeRpcErrorMessage = (message: string) => {
    if (message.includes("SALDO_INSUFICIENTE")) {
        const disponible = message.match(/Disponible:\s*([0-9.-]+)/i)?.[1];
        const requerido = message.match(/Requerido:\s*([0-9.-]+)/i)?.[1];

        if (disponible || requerido) {
            return `Saldo insuficiente en caja actual. Disponible: ${formatMoney(disponible)}. Requerido: ${formatMoney(requerido)}.`;
        }

        return "Saldo insuficiente en caja actual.";
    }

    return message;
};

interface OperacionPagadoLoteResult {
    cantidad_procesada: number;
    operaciones_actualizadas: OperacionProceso[];
    detalle?: unknown[];
}

interface OperacionDirectoLoteResult {
    cantidad_procesada: number;
    operaciones_actualizadas: OperacionProceso[];
    errores?: Array<{ id: number; error: string }>;
}

interface OperacionReanudarLoteResult {
    cantidad_procesada: number;
    operaciones_actualizadas: OperacionProceso[];
    errores?: Array<{ id: number; error: string }>;
}

const rpc = async <T>(fn: string, params: Record<string, unknown>): Promise<T> => {
    const { data, error } = await rpcWithLockRetry(fn, () => supabase.rpc(fn, params));

    if (error) throw new Error(normalizeRpcErrorMessage(error.message));
    if (data && !Array.isArray(data) && typeof data === "object" && "error" in data) {
        throw new Error(buildRpcErrorMessage(data as Record<string, unknown>));
    }

    return data as T;
};

export interface AvisoSolicitud {
    id: number;
    tipo: "POS" | "Pago Deuda";
    dni_cliente: string | null;
    monto: number | null;
    pendiente: boolean;
}

export const operacionesRpcService = {
    getRutaCajas(ruta: string) {
        return rpc<RutaOperacionCaja[]>("f_get_tb_ruta_operacion_caja", {
            p_ruta: ruta,
            p_id_estado: 1,
        });
    },

    patchRutaOperacionCajaPrincipal(params: Record<string, unknown>) {
        return rpc<RutaOperacionCaja>("f_patch_tb_ruta_operacion_caja_principal", params);
    },

    getRutaKpi(ruta: string, idEmpresa?: number | null, idEmpresaCuentaBancaria?: number | null) {
        return rpc<RutaOperacionKpi[]>("f_get_tb_ruta_operacion_kpi", {
            p_ruta: ruta,
            p_id_empresa: idEmpresa ?? null,
            p_id_empresa_cuenta_bancaria: idEmpresaCuentaBancaria ?? null,
            p_id_estado: 1,
        });
    },

    getRutaKpiOperacionesV2(params: Record<string, unknown>) {
        return rpc<RutaOperacionKpi[]>("f_get_tb_ruta_operacion_kpi_operaciones_v2", params);
    },

    getRutaKpiCierreOperacionesV2(params: Record<string, unknown>) {
        return rpc<RutaOperacionKpi[]>("f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2", params);
    },

    getRutaGastosSalidaV2(params: Record<string, unknown>) {
        return rpc<number>("f_get_tb_ruta_operacion_gastos_salida_v2", params);
    },

    getRutaGananciasEfectivizacion(params: Record<string, unknown>) {
        return rpc<number>("f_get_tb_ruta_operacion_ganancias_efectivizacion", params);
    },

    getRutaGananciasEfectivizacionV2(params: Record<string, unknown>) {
        return rpc<RutaGananciaEspecial[]>("f_get_tb_ruta_operacion_ganancias_efectivizacion_v2", params);
    },

    getOperacionBandejaBadges(params: Record<string, unknown>) {
        return rpc<OperacionBandejaBadge[]>("f_get_tb_operacion_bandeja_badges", params);
    },

    getOperacionRetencionBandejaBadges(params: Record<string, unknown>) {
        return rpc<OperacionBandejaBadge[]>("f_get_tb_operacion_retencion_bandeja_badges", params);
    },

    getOperacionEmpresaBadges(params: Record<string, unknown>) {
        return rpc<OperacionEmpresaBadge[]>("f_get_tb_operacion_empresa_badges", params);
    },

    getOperacionRetencionEmpresaBadges(params: Record<string, unknown>) {
        return rpc<OperacionEmpresaBadge[]>("f_get_tb_operacion_retencion_empresa_badges", params);
    },

    getOperaciones(params: Record<string, unknown>) {
        return rpc<OperacionProceso[]>("f_get_tb_operacion_proceso", params);
    },

    getAvisoSolicitudes(params: Record<string, unknown>) {
        return rpc<AvisoSolicitud[]>("f_get_tb_operacion_aviso_solicitudes", params);
    },

    getOperacionesBandejaUnificada(params: Record<string, unknown>) {
        return rpc<OperacionProceso[]>("f_get_tb_operacion_bandeja_unificada", params);
    },

    getOperacionAsistidaKpi(params: Record<string, unknown>) {
        return rpc<OperacionAsistidaKpi[]>("f_get_tb_operacion_asistida_kpi", params);
    },

    getOperacionAsistidaBandeja(params: Record<string, unknown>) {
        return rpc<OperacionProceso[]>("f_get_tb_operacion_asistida_bandeja", params);
    },

    getOperacionesRetencionBandeja(params: Record<string, unknown>) {
        return rpc<OperacionProceso[]>("f_get_tb_operacion_retencion_bandeja", params);
    },

    getOperacionCargaExcelRollback(params: Record<string, unknown>) {
        return rpc<OperacionCargaExcelRollback[]>("f_get_tb_operacion_carga_excel_rollback", params);
    },

    deleteOperacionCargaExcelRollback(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_delete_tb_operacion_carga_excel_rollback", params);
    },

    getPagoDeudaBandeja(params: Record<string, unknown>) {
        return rpc<OperacionProceso[]>("f_get_tb_pago_deuda_bandeja", params);
    },

    getMovimientos(params: Record<string, unknown>) {
        return rpc<OperacionCajaMovimiento[]>("f_get_tb_operacion_caja", params);
    },

    postMovimientoCaja(params: Record<string, unknown>) {
        return rpc<OperacionCajaMovimiento>("f_post_tb_operacion_caja", params);
    },

    postMovimientoCajaConContraparte(params: Record<string, unknown>) {
        return rpc<OperacionCajaMovimiento>("f_post_tb_operacion_caja_contraparte", params);
    },

    postTransferenciaCaja(params: Record<string, unknown>) {
        return rpc<Record<string, OperacionCajaMovimiento>>("f_post_tb_operacion_caja_transferencia", params);
    },

    deleteMovimientoCajaManual(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_delete_tb_operacion_caja_manual", params);
    },

    postOperacionProceso(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_post_tb_operacion_proceso", params);
    },

    postOperacionAsistida(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_post_tb_operacion_asistida", params).then(conSenalSolicitud);
    },

    postOperacionAsistidaPosSinEnvio(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_post_tb_operacion_asistida_pos_sin_envio", params);
    },

    patchOperacionAsistida(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_asistida", params);
    },

    patchOperacionAsistidaFechaDeposito(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_asistida_fecha_deposito", params);
    },

    patchOperacionBase(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_base", params);
    },

    patchOperacionComisionExtra(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_comision_extra", params);
    },

    patchOperacionComisionRecurrente(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_comision_recurrente", params);
    },

    patchOperacionEstado(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_estado", params);
    },

    calcularOperacion(params: Record<string, unknown>) {
        return rpc<Record<string, number>>("f_get_tb_operacion_proceso_calculo", params);
    },

    syncRutaKpiCaja(ruta: string, idUsuario?: number | null) {
        return rpc<Record<string, unknown> | null>("f_sync_tb_ruta_operacion_kpi_caja", {
            p_ruta: ruta,
            p_id_usuario: idUsuario ?? null,
        });
    },

    postCajaCierre(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_post_tb_caja_operativa_cierre", params);
    },

    postCajaCierreRuta(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_post_tb_caja_operativa_cierre_ruta", params);
    },

    deleteUltimoCierreCajaDia(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_delete_tb_caja_operativa_cierre_ultimo_dia", params);
    },

    getCajaOperativa(params: Record<string, unknown>) {
        return rpc<CajaOperativa[]>("f_get_tb_caja_operativa", params);
    },

    getCajaCierres(params: Record<string, unknown>) {
        return rpc<CajaOperativaCierre[]>("f_get_tb_caja_operativa_cierre", params);
    },

    patchOperacionPagado(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_pagado", params);
    },

    patchOperacionPagadoLote(params: Record<string, unknown>) {
        return rpc<OperacionPagadoLoteResult>("f_patch_tb_operacion_proceso_pagado_lote", params);
    },

    patchOperacionReanudar(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_reanudar", params);
    },

    patchOperacionReanudarLote(params: Record<string, unknown>) {
        return rpc<OperacionReanudarLoteResult>("f_patch_tb_operacion_proceso_reanudar_lote", params);
    },

    patchOperacionReanudarPostCierre(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_reanudar_post_cierre", params);
    },

    deleteOperacionProceso(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_patch_tb_operacion_proceso_eliminar", params);
    },

    restoreOperacionProceso(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_restaurar", params);
    },

    patchOperacionDirectoCaja(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_directo_caja", params);
    },

    revertirOperacionDirectoCaja(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_revertir_directo_caja", params);
    },

    patchOperacionDirectoCajaLote(params: Record<string, unknown>) {
        return rpc<OperacionDirectoLoteResult>("f_patch_tb_operacion_proceso_directo_caja_lote", params);
    },

    patchOperacionDerivacion(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_derivacion", params);
    },

    devolverOperacionDerivada(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_devolver_derivacion", params);
    },

    patchOperacionUsuario(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_usuario", params);
    },

    patchOperacionEmpresa(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_empresa", params);
    },

    patchOperacionRetencion(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_retencion", params);
    },

    patchOperacionFueraHorario(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_fuera_horario", params);
    },

    patchOperacionTipoRecaudacionSafetyPay(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_tipo_recaudacion_sf", params);
    },

    confirmarOperacionRetencion(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_confirmar_retencion", params);
    },

    retornarRetencion(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_operacion_proceso_retornar_retencion", params);
    },

    getReglaAbono(params: Record<string, unknown>) {
        return rpc<RecaudacionReglaAbono[]>("f_get_tb_recaudacion_regla_abono", params);
    },

    patchReglaAbono(params: Record<string, unknown>) {
        return rpc<RecaudacionReglaAbono>("f_patch_tb_recaudacion_regla_abono", params);
    },

    runLiberarRetenciones(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_run_tb_recaudacion_liberar_retenciones", params);
    },

    getRecaudacionOperacionInfo(params: Record<string, unknown>) {
        return rpc<RecaudacionOperacionInfo[]>("f_get_tb_recaudacion_operacion_info", params);
    },

    patchPagoDeudaSalida(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_salida", params);
    },

    patchPagoDeudaDerivarBanco(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_derivar_banco", params);
    },

    postOperacionExcel(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_post_tb_operacion_proceso_excel", params);
    },

    postOperacionExcelGanancia(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_post_tb_operacion_proceso_excel_ganancia", params);
    },

    getReporteCierre(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_get_reporte_cierre", params);
    },

    getSafetyPayKpi(params: Record<string, unknown>) {
        return rpc<SafetyPayKpi>("f_get_tb_ruta_operacion_kpi_safetypay", params);
    },
};
