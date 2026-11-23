import { supabase } from "@/lib/supabase";

export interface SafetyPayRegistro {
    codigo: string;
    documento: string;
    tipoDocumento: number;
    monto: number;
    comunidad: number;
    fechaDeposito: string;
    codigoCliente?: string;
    tarjeta?: string;
    banco?: string;
}
export interface SafetyPayOperacion {
    id: number;
    codigo: string;
    documento: string;
    monto: number;
    comunidad: string;
    fecha_atencion: string;
    estado: string;
    estado_operacion: string;
    contabiliza: boolean;
}
export const safetypayRegistroService = {
    async context() {
        const { data, error } = await supabase.rpc("f_get_compensacion_safetypay_registro_contexto");
        if (error) throw error;
        if (!Array.isArray(data?.comunidades)) throw new Error("Configuración SafetyPay no disponible");
        return data as { comunidades: { id: number; nombre: string }[] };
    },
    async register(value: SafetyPayRegistro) {
        const full = value.codigoCliente !== undefined;
        const { data, error } = await supabase.rpc(full ? "f_post_compensacion_atc_safetypay_codigo" : "f_post_compensacion_safetypay_operacion", {
            p_codigo: value.codigo.trim(),
            p_documento: value.documento,
            p_tipo_documento: value.tipoDocumento,
            p_monto: value.monto,
            p_id_comunidad: value.comunidad,
            p_fecha_deposito: value.fechaDeposito,
            ...(full ? { p_codigo_cliente: value.codigoCliente, p_tarjeta: value.tarjeta, p_banco: value.banco } : {}),
        });
        if (error) throw error;
        if (!data?.id || data.error) throw new Error(data?.error ?? "No se confirmó el registro");
        return data as { id: number };
    },
    async list(month: string, page: number, size: number) {
        if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) throw new Error("Selecciona un mes válido");
        const { data, error } = await supabase.rpc("f_get_compensacion_safetypay_operaciones", { p_mes: `${month}-01`, p_pagina: page, p_tamano: size });
        if (error) throw error;
        if (!Array.isArray(data?.items)) throw new Error("No se pudieron consultar tus operaciones");
        return data as { items: SafetyPayOperacion[]; total: number };
    },
    async update(id: number, value: SafetyPayRegistro) {
        const { data, error } = await supabase.rpc("f_patch_compensacion_atc_safetypay_codigo", {
            p_id: id,
            p_codigo: value.codigo.trim(),
            p_documento: value.documento,
            p_tipo_documento: value.tipoDocumento,
            p_monto: value.monto,
            p_id_comunidad: value.comunidad,
            p_fecha_deposito: value.fechaDeposito,
            p_codigo_cliente: value.codigoCliente,
            p_tarjeta: value.tarjeta,
            p_banco: value.banco,
        });
        if (error) throw error;
        if (!data?.id || data.error) throw new Error(data?.error ?? "No se confirmó la edición");
        return data as { id: number };
    },
    async remove(id: number) {
        const { data, error } = await supabase.rpc("f_delete_compensacion_atc_safetypay_codigo", { p_id: id });
        if (error) throw error;
        if (!data?.id || data.error) throw new Error(data?.error ?? "No se confirmó la eliminación");
        return data as { id: number };
    },
};
