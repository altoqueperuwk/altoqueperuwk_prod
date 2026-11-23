import { supabase } from "@/lib/supabase";

export interface PuntualidadItem {
    id_colaborador: number;
    nombre: string;
    documento: string;
    sede: string;
    cargo: string;
    estado: "CONSERVA" | "PERDIDO" | "SIN_DATOS" | "REVISAR" | "SIN_TARIFA" | "NO_APLICA";
    motivo: string;
    jornadas: number;
    tardanzas: number;
    minutos_tarde: number;
    salidas_anticipadas: number;
    minutos_salida_anticipada: number;
    descuento_tardanzas: number;
    descuento_salidas_anticipadas: number;
    descuentos_sin_tarifa: number;
    horarios: { entrada: string; salida: string }[];
    bono_referencia: number;
    importe: number;
    provisional: boolean;
    detalle_tardanzas: { fecha: string; entrada_programada: string; entrada_real: string; minutos: number }[];
}

export const puntualidadService = {
    async getMonth(month: string): Promise<PuntualidadItem[]> {
        const { data, error } = await supabase.rpc("f_get_compensacion_puntualidad", { p_periodo: `${month}-01` });
        if (error) throw new Error(error.message);
        return (data?.items ?? []) as PuntualidadItem[];
    },
};
