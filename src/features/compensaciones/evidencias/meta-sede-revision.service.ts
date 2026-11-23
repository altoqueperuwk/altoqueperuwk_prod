import { supabase } from "@/lib/supabase";

export interface MetaSedeRevision {
    id: number;
    estado: string;
    motivo: string | null;
    fecha_solicitud: string;
    importe_aprobado: number | null;
    respuesta: string | null;
    decision: string | null;
    fecha_respuesta: string | null;
    revisor: string | null;
}
export const metaSedeRevisionService = {
    async request(month: string, reason: string, link: string) {
        if (!reason.trim()) throw new Error("Indica el motivo de revisión");
        const { data, error } = await supabase.rpc("f_post_compensacion_meta_sede_revision", {
            p_mes: `${month}-01`,
            p_motivo: reason.trim(),
            p_enlace: link.trim() || null,
        });
        if (error) throw error;
        return data;
    },
    async results(month: string, page: number, size: number): Promise<{ items: MetaSedeRevision[]; total: number }> {
        const { data, error } = await supabase.rpc("f_get_compensacion_meta_sede_revisiones", {
            p_mes: `${month}-01`,
            p_pagina: page,
            p_tamano: size,
        });
        if (error) throw error;
        if (!data || !Array.isArray(data.items)) throw new Error("No se pudo consultar el resultado");
        return data;
    },
};
