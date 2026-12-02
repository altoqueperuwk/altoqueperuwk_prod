import { supabase } from "@/lib/supabase";
import type { ControlCabecera, FilaConciliacion } from "../utils/lectura-conciliacion";

export type ResultadoFila = "VALIDADA" | "REVISAR" | "NO_ENCONTRADA" | "NO_LEIDA";

interface MarcasOperacion {
    eliminada: boolean;
    directo_caja: boolean;
    derivada: boolean;
}

export interface OperacionEnlazada extends MarcasOperacion {
    id: number;
    flujo?: string;
    estado: string | null;
    fecha_deposito: string | null;
    empresa: string | null;
    cliente: string | null;
    dni: string | null;
}

export interface FilaConciliada {
    archivo: string;
    numero: number;
    original: string;
    dni: string | null;
    codigo: string | null;
    monto: number | null;
    fecha: string | null;
    resultado: ResultadoFila;
    motivo: string | null;
    operacion: OperacionEnlazada | null;
    confirmada?: boolean;
}

export interface OperacionSistema extends MarcasOperacion {
    id: number;
    flujo?: string;
    fecha_deposito: string | null;
    codigo: string | null;
    monto: number | null;
    dni: string | null;
    cliente: string | null;
    estado: string | null;
    validacion: { archivo: string; fila: number } | null;
}

export interface Conciliacion {
    id: number;
    fecha_registro: string;
    resumen: { total: number; validadas: number; revisar: number; no_encontradas: number; no_leidas: number };
    filas: FilaConciliada[];
    sistema: OperacionSistema[];
}

export interface ConciliacionResumen {
    id: number;
    nombre_archivo: string;
    nombre_usuario: string;
    fecha_registro: string;
    resumen: Conciliacion["resumen"];
}

export interface ConciliacionGuardada extends Conciliacion, Omit<ConciliacionResumen, "id" | "resumen" | "fecha_registro"> {
    controles: ControlCabecera[];
    avisos: string[];
}

const rpc = async <T>(funcion: string, params: Record<string, unknown>): Promise<T> => {
    const { data, error } = await supabase.rpc(funcion, params);
    if (error) throw new Error(error.message);
    return data as T;
};

export const conciliacionService = {
    historial: (ruta: string, idCuenta: number) =>
        rpc<ConciliacionResumen[]>("f_get_tb_operacion_conciliacion_historial", { p_ruta: ruta, p_id_empresa_cuenta: idCuenta }),

    consultar: (id: number) => rpc<ConciliacionGuardada>("f_get_tb_operacion_conciliacion", { p_id: id }),

    confirmar: (id: number, numero: number) => rpc<ConciliacionGuardada>("f_post_tb_operacion_conciliacion_confirmar", { p_id: id, p_numero: numero }),

    conciliar: (params: { ruta: string; idCuenta: number; nombreArchivo: string; filas: FilaConciliacion[]; controles: ControlCabecera[]; avisos: string[] }) =>
        rpc<Conciliacion>("f_post_tb_operacion_conciliacion", {
            p_ruta: params.ruta,
            p_id_empresa_cuenta: params.idCuenta,
            p_nombre_archivo: params.nombreArchivo,
            p_filas: params.filas,
            p_controles: params.controles,
            p_avisos: params.avisos,
        }),
};
