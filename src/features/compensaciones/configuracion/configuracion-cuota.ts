import type { MetaSede } from "./configuracion.types";

// La cuota diaria de calidad se guarda como metas de sede con estos indicadores.
// Es un control informativo de Jefatura: no concede ni anula el bono de Meta de Sede.
export const CUOTA_MENSAJES = "CALIDAD_MENSAJES_DIA";
export const CUOTA_RESPUESTAS = "CALIDAD_RESPUESTAS_DIA";
export const CUOTA_UNIDAD = "UNIDAD";

export const esCuotaCalidad = (meta: Pick<MetaSede, "codigoIndicador">) => meta.codigoIndicador === CUOTA_MENSAJES || meta.codigoIndicador === CUOTA_RESPUESTAS;

export interface CuotaSede {
    clave: string;
    idSucursal: number;
    sucursalNombre: string;
    periodo: string;
    mensajes: MetaSede | null;
    respuestas: MetaSede | null;
}

export const agruparCuotas = (metas: MetaSede[]): CuotaSede[] => {
    const grupos = new Map<string, CuotaSede>();
    metas.filter(esCuotaCalidad).forEach((meta) => {
        const clave = `${meta.idSucursal}-${meta.periodo.slice(0, 7)}`;
        const grupo = grupos.get(clave) ?? {
            clave,
            idSucursal: meta.idSucursal,
            sucursalNombre: meta.sucursalNombre,
            periodo: meta.periodo.slice(0, 7),
            mensajes: null,
            respuestas: null,
        };
        if (meta.codigoIndicador === CUOTA_MENSAJES) grupo.mensajes = meta;
        else grupo.respuestas = meta;
        grupos.set(clave, grupo);
    });
    return [...grupos.values()].sort((a, b) => b.periodo.localeCompare(a.periodo) || a.sucursalNombre.localeCompare(b.sucursalNombre, "es-PE"));
};

export const cuotaValida = (value: unknown) => {
    const number = Number(value);
    return value !== "" && value !== null && value !== undefined && Number.isInteger(number) && number > 0 && number <= 100000;
};
