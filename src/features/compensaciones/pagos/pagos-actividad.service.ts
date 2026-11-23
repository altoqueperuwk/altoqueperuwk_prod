import { supabase } from "@/lib/supabase";

export interface PagosActividadCarga {
    banco: string;
    operaciones: number;
    monto: number;
}
export interface PagosActividadColaborador extends Record<string, unknown> {
    id_usuario: number;
    id_colaborador: number | null;
    nombre: string;
    cargo: string | null;
    operaciones_pagadas: number;
    monto_pagado: number;
    derivadas: number;
    recibidas: number;
    dias_con_pagos: number;
    dias_cierre_a_tiempo: number;
    dias_cierre_tardio: number;
    dias_cierre_pendiente: number;
    carga_cartera: PagosActividadCarga[];
}
export interface PagosActividadDetalle extends Record<string, unknown> {
    id_usuario: number;
    id_operacion_ref: number | null;
    tipo: string;
    fecha: string | null;
    servicio: string | null;
    banco: string;
    monto: number | null;
    cierre_estado: string | null;
}
export interface PagosActividadResult {
    periodo: string;
    es_admin: boolean;
    es_jefe_superior: boolean;
    colaboradores: PagosActividadColaborador[];
    detalle: PagosActividadDetalle[];
    total_detalle: number;
    detalle_truncado: boolean;
}
/** `disponible: false` = la función del servidor no existe; la pantalla muestra aviso y no inventa datos. */
export type PagosActividadRespuesta = { disponible: true; data: PagosActividadResult } | { disponible: false };

const num = (v: unknown) => (Number.isFinite(Number(v)) ? Number(v) : 0);
const numOrNull = (v: unknown) => (v == null || !Number.isFinite(Number(v)) ? null : Number(v));
const txtOrNull = (v: unknown) => (v == null ? null : String(v));
const lista = (v: unknown): Record<string, unknown>[] => (Array.isArray(v) ? (v.filter((x) => x && typeof x === "object") as Record<string, unknown>[]) : []);

export const normalizarActividad = (raw: unknown, periodo: string): PagosActividadResult => {
    const r = (raw && typeof raw === "object" ? raw : {}) as Record<string, unknown>;
    const detalle = lista(r.detalle).map((d) => ({
        ...d,
        id_usuario: num(d.id_usuario),
        id_operacion_ref: numOrNull(d.id_operacion_ref),
        tipo: String(d.tipo ?? ""),
        fecha: txtOrNull(d.fecha),
        servicio: txtOrNull(d.servicio),
        banco: String(d.banco ?? "Sin banco"),
        monto: numOrNull(d.monto),
        cierre_estado: txtOrNull(d.cierre_estado),
    }));
    return {
        periodo: String(r.periodo ?? periodo),
        es_admin: r.es_admin === true,
        es_jefe_superior: r.es_jefe_superior === true,
        colaboradores: lista(r.colaboradores).map((c) => ({
            ...c,
            id_usuario: num(c.id_usuario),
            id_colaborador: numOrNull(c.id_colaborador),
            nombre: String(c.nombre ?? "—"),
            cargo: txtOrNull(c.cargo),
            operaciones_pagadas: num(c.operaciones_pagadas),
            monto_pagado: num(c.monto_pagado),
            derivadas: num(c.derivadas),
            recibidas: num(c.recibidas),
            dias_con_pagos: num(c.dias_con_pagos),
            dias_cierre_a_tiempo: num(c.dias_cierre_a_tiempo),
            dias_cierre_tardio: num(c.dias_cierre_tardio),
            dias_cierre_pendiente: num(c.dias_cierre_pendiente),
            carga_cartera: lista(c.carga_cartera).map((k) => ({ banco: String(k.banco ?? "Sin banco"), operaciones: num(k.operaciones), monto: num(k.monto) })),
        })),
        detalle,
        total_detalle: num(r.total_detalle ?? detalle.length),
        detalle_truncado: r.detalle_truncado === true,
    };
};

const funcionAusente = (error: { code?: string; message?: string }) =>
    error.code === "PGRST202" || error.code === "42883" || /could not find the function|does not exist/i.test(error.message ?? "");

export const pagosActividadService = {
    list: async (month: string): Promise<PagosActividadRespuesta> => {
        const { data, error } = await supabase.rpc("f_get_compensacion_pagos_actividad", {
            p_periodo: month + "-01",
            p_id_usuario: null,
            p_detalle_limite: 200,
        });
        if (error) {
            if (funcionAusente(error)) return { disponible: false };
            throw error;
        }
        return { disponible: true, data: normalizarActividad(data, month + "-01") };
    },
};
