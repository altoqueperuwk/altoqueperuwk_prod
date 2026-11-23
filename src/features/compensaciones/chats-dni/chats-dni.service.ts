import { supabase } from "@/lib/supabase";

export interface ChatDni {
    id: number;
    documento: string;
    cliente: string | null;
    fecha_atencion: string;
    id_colaborador: number;
    colaborador: string;
    estado: "ACTIVO" | "ANULADO";
    motivo_anulacion: string | null;
    fecha_registro: string;
}
export interface ChatDniResumen {
    id_colaborador: number;
    colaborador: string;
    activos: number;
}
export interface ChatsDniResult {
    periodo: string;
    admin: boolean;
    total: number;
    pagina: number;
    tamano: number;
    items: ChatDni[];
    resumen: ChatDniResumen[];
    certificada: boolean;
    certificacion: { justificacion?: string; chats_activos?: number; fecha?: string } | null;
    usa_pancake: boolean;
    adjudicado: boolean;
    editable: boolean;
}

const rpc = async <T>(name: string, params: Record<string, unknown>): Promise<T> => {
    const { data, error } = await supabase.rpc(name, params);
    if (error) throw new Error(error.message);
    return data as T;
};

export const chatsDniService = {
    list: (month: string, colaborador: number | null, page: number, size: number) =>
        rpc<ChatsDniResult>("f_get_compensacion_chats_dni", { p_mes: `${month}-01`, p_colaborador: colaborador, p_pagina: page, p_tamano: size }),
    /** La clave identifica el envío: reintentar con la misma clave no duplica el registro. */
    register: (dni: string, date: string, key: string) =>
        rpc<{ id: number; idempotente: boolean }>("f_post_compensacion_chat_dni", { p_dni: dni.trim(), p_fecha: date, p_clave: key }),
    cancel: (id: number, reason: string) => rpc<{ id: number }>("f_post_compensacion_chat_dni_anular", { p_id: id, p_motivo: reason.trim() }),
    certify: (month: string, justification: string) =>
        rpc<{ estado: string }>("f_post_compensacion_chat_dni_certificar", { p_mes: `${month}-01`, p_justificacion: justification.trim() }),
    reopen: (month: string, justification: string) =>
        rpc<{ estado: string }>("f_post_compensacion_chat_dni_reabrir", { p_mes: `${month}-01`, p_justificacion: justification.trim() }),
};
