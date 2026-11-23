import { supabase } from "@/lib/supabase";

export interface SafetyPayCodigo {
    id: number;
    cliente: string | null;
    documento: string;
    codigo_cliente: string | null;
    tarjeta: string | null;
    banco: string;
    codigo: string;
    monto: number;
    operacion: string;
    colaborador: string;
    fecha: string;
    estado: string;
    duplicado: boolean;
    id_comunidad?: number;
    tipo_documento?: number;
    puede_modificar?: boolean;
}
export interface SafetyPayAgrupacion {
    nombre: string;
    monto: number;
    cantidad: number;
}
export interface SafetyPayPanel {
    bono_jefatura?: {
        estado: "NO_APLICA" | "EN_REVISION" | "POR_EVALUAR" | "META_PENDIENTE" | "HABILITADO" | "PENDIENTE_REVISION_CHATS";
        pendientes: number;
        confirmados: number;
        revision_confirmada: boolean;
    } | null;
    sede: string | null;
    mes: string;
    estado: "OK" | "SIN_ASIGNACION";
    meta: {
        objetivo: number | null;
        acumulado: number | null;
        porcentaje: number | null;
        operaciones: number | null;
        heredada: boolean | null;
        periodo_origen: string | null;
    };
    resumen: { codigos: number; monto_registrado: number; duplicados: number; sin_codigo_cliente: number };
    bancos: SafetyPayAgrupacion[];
    codigos: SafetyPayAgrupacion[];
    ranking: SafetyPayAgrupacion[];
    items: SafetyPayCodigo[];
    total: number;
    pagina: number;
    tamano: number;
}
export interface SafetyPayPanelFiltro {
    mes: string;
    documento: string;
    nombreCliente: string;
    colaborador: string;
    banco: string;
    codigo: string;
    duplicados: boolean;
    pagina: number;
    tamano: number;
    desde?: string;
    hasta?: string;
}
export const getSafetyPayPanel = async (filters: SafetyPayPanelFiltro): Promise<SafetyPayPanel> => {
    if (!/^\d{4}-(0[1-9]|1[0-2])$/.test(filters.mes)) throw new Error("Selecciona un mes válido");
    if (filters.desde && filters.hasta && filters.desde > filters.hasta) throw new Error("La fecha Desde no puede ser posterior a Hasta");
    const { data, error } = await supabase.rpc("f_get_compensacion_atc_safetypay_panel_filtros", {
        p_mes: `${filters.mes}-01`,
        p_documento: filters.documento.trim(),
        p_nombre_cliente: filters.nombreCliente.trim(),
        p_colaborador: filters.colaborador.trim(),
        p_banco: filters.banco,
        p_codigo: filters.codigo,
        p_duplicados: filters.duplicados,
        p_pagina: filters.pagina,
        p_tamano: filters.tamano,
        p_desde: filters.desde || null,
        p_hasta: filters.hasta || null,
    });
    if (error) throw error;
    if (
        !data ||
        !Array.isArray(data.items) ||
        !data.resumen ||
        !data.meta ||
        !Array.isArray(data.bancos) ||
        !Array.isArray(data.codigos) ||
        !Array.isArray(data.ranking)
    )
        throw new Error("El panel SafetyPay no está disponible");
    // Los registros antiguos pueden contener más de cuatro dígitos. Nunca
    // trasladarlos completos a la tabla, el editor o la exportación.
    return {
        ...data,
        items: data.items.map((row: SafetyPayCodigo) => ({
            ...row,
            tarjeta: row.tarjeta == null ? null : String(row.tarjeta).replace(/\D/g, "").slice(-4) || null,
        })),
    } as SafetyPayPanel;
};
