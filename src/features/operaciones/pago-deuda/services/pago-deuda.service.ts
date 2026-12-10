import { supabase } from "@/lib/supabase";
import { conSenalSolicitud } from "@/features/operaciones/efectivizacion/shared/utils/senal-solicitud";
import { rpcWithLockRetry } from "@/lib/rpc-lock-retry";
import type { OperacionProceso } from "@/features/operaciones/efectivizacion/shared/types/operaciones.types";

export type PagoDeudaMatchBatchItem = {
    id_operacion_efectivizacion: number;
    matches: OperacionProceso[];
};

export type PagoDeudaMatchFlagBatchItem = {
    id_operacion_efectivizacion: number;
    tiene_match: boolean;
};

/** Vista previa de lo que deshace el reinicio de la devolución. */
export type PagoDeudaReversion = {
    puede_reiniciar: boolean;
    motivo_bloqueo: string | null;
    avisos: string[];
    comisiones: { monto: number; empresa: string | null; banco: string | null }[];
    depositos: {
        id: number;
        codigo_operacion: string | null;
        monto: number;
        empresa: string | null;
        banco: string | null;
        retenido: boolean;
        comision_servicio: number;
        monto_transferencia: number;
    }[];
    deudas: { id: number; dni_cliente: string | null; nombre_cliente: string | null; monto_solicitado: number }[];
};

const rpc = async <T>(fn: string, params: Record<string, unknown>): Promise<T> => {
    const { data, error } = await rpcWithLockRetry(fn, () => supabase.rpc(fn, params));

    if (error) throw error;
    if (data && !Array.isArray(data) && typeof data === "object" && "error" in data) {
        throw new Error(String((data as Record<string, unknown>).error));
    }

    return data as T;
};

export const pagoDeudaService = {
    getSolicitudes(params: Record<string, unknown>) {
        return rpc<OperacionProceso[]>("f_get_tb_pago_deuda", params);
    },

    getKpi(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>[]>("f_get_tb_pago_deuda_kpi", params);
    },

    getMatches(params: Record<string, unknown>) {
        return rpc<OperacionProceso[]>("f_get_tb_pago_deuda_match", params);
    },

    getMatchesBatch(params: Record<string, unknown>) {
        return rpc<PagoDeudaMatchBatchItem[]>("f_get_tb_pago_deuda_match_lote", params);
    },

    getMatchFlagsBatch(params: Record<string, unknown>) {
        return rpc<PagoDeudaMatchFlagBatchItem[]>("f_get_tb_pago_deuda_match_flags_lote", params);
    },

    postSolicitud(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_post_tb_pago_deuda_solicitud", params).then(conSenalSolicitud);
    },

    patchSalida(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_salida", params);
    },

    patchEmpresa(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_empresa", params);
    },

    patchComisionCuenta(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_comision_cuenta", params);
    },

    patchComisionEspecial(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_comision_especial", params);
    },

    patchComisionExtra(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_comision_extra", params);
    },

    patchCodigoOperacion(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_patch_tb_pago_deuda_codigo_operacion", params);
    },

    getEmpresasComision(params: Record<string, unknown> = {}) {
        return rpc<Record<string, unknown>[]>("f_get_tb_pago_deuda_empresa_comision", params);
    },

    patchEmpresaComision(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_patch_tb_pago_deuda_empresa_comision", params);
    },

    deleteSolicitud(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_delete_tb_pago_deuda_solicitud", params);
    },

    patchMatch(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_match", params);
    },

    patchMatchMultiple(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_match_multiple", params);
    },

    patchDirecto(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_directo", params);
    },

    postComision(params: Record<string, unknown>) {
        return rpc<Record<string, unknown>>("f_post_tb_pago_deuda_comision", params);
    },

    patchPagado(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_pagado", params);
    },

    getReversion(idSolicitud: number) {
        return rpc<PagoDeudaReversion>("f_get_tb_pago_deuda_reversion", { p_id: idSolicitud });
    },

    patchReiniciarDevolucion(idSolicitud: number) {
        return rpc<{ reiniciadas: number; depositos: number }>("f_patch_tb_pago_deuda_reiniciar_devolucion", { p_id: idSolicitud });
    },

    patchEliminarComision(idSolicitud: number) {
        return rpc<{ id: number }>("f_patch_tb_pago_deuda_eliminar_comision", { p_id: idSolicitud });
    },

    patchReiniciarTransferencia(params: Record<string, unknown>) {
        return rpc<OperacionProceso>("f_patch_tb_pago_deuda_reiniciar_transferencia", params);
    },
};
