import { supabase } from "@/lib/supabase";
import type { FilaObservada } from "../utils/filas-observadas";

/** Fila guardada en la base: se puede marcar como resuelta o reabrir. */
export interface FilaObservadaGuardada extends FilaObservada {
    id: number;
    forma_resolucion: "CHECK" | "AUTOMATICA" | null;
    resuelta_por: string | null;
    fecha_resolucion: string | null;
}

export interface ObservadasGuardadas {
    pendientes: FilaObservadaGuardada[];
    resueltas: FilaObservadaGuardada[];
}

export interface RegistroObservadas extends ObservadasGuardadas {
    /** Estado de cada fila enviada, en el mismo orden. */
    filas: { id: number | null; resuelta: boolean }[];
}

const rpc = async <T>(nombre: string, params: Record<string, unknown>) => {
    const { data, error } = await supabase.rpc(nombre, params);
    if (error) throw new Error(error.message);
    return data as T;
};

export const filasObservadasService = {
    consultar: (ruta: string, idCuenta: number) =>
        rpc<ObservadasGuardadas>("f_get_tb_operacion_carga_observada", { p_ruta: ruta, p_id_empresa_cuenta: idCuenta }),

    registrar: (ruta: string, idCuenta: number, filas: (FilaObservada & { importe: number | null })[], guardar: boolean) =>
        rpc<RegistroObservadas>("f_post_tb_operacion_carga_observada", {
            p_ruta: ruta,
            p_id_empresa_cuenta: idCuenta,
            p_filas: filas,
            p_guardar: guardar,
        }),

    marcar: (id: number, resuelta: boolean) =>
        rpc<ObservadasGuardadas>("f_post_tb_operacion_carga_observada_estado", { p_id: id, p_resuelta: resuelta }),
};
