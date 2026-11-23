import { shareInFlight } from "@/lib/share-in-flight";
import { supabase } from "@/lib/supabase";

export interface LiderazgoPersona {
    id: number;
    nombre: string;
    documento: string;
}
export interface LiderazgoMiembro extends LiderazgoPersona {
    estado: "ELEGIBLE" | "NO_ELEGIBLE" | "PENDIENTE";
    motivo: string;
    bono_puntualidad: number;
    id_liquidacion_fuente: number | null;
    fecha_desde: string;
    fecha_hasta: string | null;
    causas?: Array<{ tipo: string; fecha: string; detalle: string; minutos?: number }>;
}
export interface LiderazgoResult {
    estado: string;
    mes: string;
    mes_fuente: string;
    id_jefe?: number;
    tarifa?: number | null;
    importe?: number | null;
    total_equipo?: number;
    elegibles?: number;
    miembros: LiderazgoMiembro[];
    bloqueos: Array<{ codigo: string; mensaje: string }>;
    jefes: LiderazgoPersona[];
    personas: LiderazgoPersona[];
    puede_configurar: boolean;
    equipo_automatico?: boolean;
    perdidos?: number;
    seguimiento?:
        | (Pick<LiderazgoResult, "estado" | "mes_fuente" | "tarifa" | "importe" | "total_equipo" | "elegibles" | "miembros" | "bloqueos"> & {
              fecha_corte: string;
              actualizado_en: string;
              provisional: boolean;
              perdidos: number;
              pendientes: number;
          })
        | null;
}
export const liderazgoService = {
    async getMonth(month: string, leader: number): Promise<LiderazgoResult> {
        const args = { p_mes: `${month}-01`, p_id_jefe: leader || null };
        const { data, error } = await shareInFlight(`liderazgo:${JSON.stringify(args)}`, () => supabase.rpc("f_get_compensacion_liderazgo", args));
        if (error) throw error;
        if (!data || !Array.isArray(data.miembros)) throw new Error("No se pudo consultar el equipo puntual");
        return data;
    },
    async saveTeam(leader: number, subordinate: number, from: string, to: string) {
        const end = to ? new Date(Date.UTC(Number(to.slice(0, 4)), Number(to.slice(5, 7)), 0)).toISOString().slice(0, 10) : null;
        const { error } = await supabase.rpc("f_put_compensacion_equipo_liderazgo", {
            p_id_jefe: leader,
            p_id_subordinado: subordinate,
            p_desde: `${from}-01`,
            p_hasta: end,
        });
        if (error) throw error;
    },
};
