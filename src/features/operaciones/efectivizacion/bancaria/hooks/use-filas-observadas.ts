import { useCallback, useEffect, useRef, useState } from "react";
import { montoANumero } from "@/features/operaciones/conciliacion/utils/lectura-conciliacion";
import {
    type FilaObservadaGuardada,
    filasObservadasService,
    type ObservadasGuardadas,
    type RegistroObservadas,
} from "@/features/operaciones/efectivizacion/shared/services/filas-observadas.service";
import type { FilaObservada } from "@/features/operaciones/efectivizacion/shared/utils/filas-observadas";

const vacio: ObservadasGuardadas = { pendientes: [], resueltas: [] };

const conImporte = (filas: FilaObservada[]) => filas.map((fila) => ({ ...fila, importe: fila.monto ? montoANumero(fila.monto) : null }));

/**
 * Filas observadas de una cuenta: las guardadas y las del archivo actual.
 * Si la base no responde, se muestran solo las del archivo, sin check.
 */
export const useFilasObservadas = (ruta: string, idCuenta: number | null) => {
    const [guardadas, setGuardadas] = useState<ObservadasGuardadas>(vacio);
    /** Del archivo actual que aún no están en la base. */
    const [sinGuardar, setSinGuardar] = useState<FilaObservada[]>([]);
    const [yaResueltas, setYaResueltas] = useState(0);
    /** Filas ilegibles del archivo que todavía hay que enviar al procesar. */
    const lectura = useRef<FilaObservada[]>([]);
    const resueltasAlCargar = useRef(0);
    const cuentaActual = useRef("");
    cuentaActual.current = `${ruta}|${idCuenta}`;

    const reiniciarArchivo = useCallback(() => {
        lectura.current = [];
        resueltasAlCargar.current = 0;
        setSinGuardar([]);
        setYaResueltas(0);
    }, []);

    // Una respuesta que llega después de cambiar de empresa se descarta.
    const enCuenta = useCallback(async <T>(consulta: () => Promise<T>): Promise<T | null> => {
        const pedida = cuentaActual.current;
        const respuesta = await consulta();
        return pedida === cuentaActual.current ? respuesta : null;
    }, []);

    useEffect(() => {
        reiniciarArchivo();
        setGuardadas(vacio);
        if (!idCuenta) return;

        enCuenta(() => filasObservadasService.consultar(ruta, idCuenta))
            .then((respuesta) => respuesta && setGuardadas(respuesta))
            .catch(() => setGuardadas(vacio));
    }, [ruta, idCuenta, enCuenta, reiniciarArchivo]);

    const enviar = useCallback(
        async (filas: FilaObservada[], guardar: boolean): Promise<RegistroObservadas | null> => {
            if (!idCuenta) return null;
            try {
                return await enCuenta(() => filasObservadasService.registrar(ruta, idCuenta, conImporte(filas), guardar));
            } catch {
                return null;
            }
        },
        [ruta, idCuenta, enCuenta],
    );

    /** Al cargar el archivo: quita las ya resueltas. Devuelve las que siguen observadas. */
    const alCargar = useCallback(
        async (filas: FilaObservada[]) => {
            reiniciarArchivo();
            const respuesta = filas.length ? await enviar(filas, false) : null;
            const abiertas = filas.filter((_, index) => !respuesta?.filas[index]?.resuelta);

            lectura.current = abiertas;
            resueltasAlCargar.current = filas.length - abiertas.length;
            setYaResueltas(resueltasAlCargar.current);
            setSinGuardar(filas.filter((_, index) => !respuesta?.filas[index]?.resuelta && !respuesta?.filas[index]?.id));
            if (respuesta) setGuardadas(respuesta);

            return abiertas;
        },
        [enviar, reiniciarArchivo],
    );

    /** Al procesar: guarda ilegibles, rechazadas y advertencias. Devuelve lo que queda por revisar. */
    const alProcesar = useCallback(
        async (delProceso: FilaObservada[]) => {
            const todas = [...lectura.current, ...delProceso];
            // Aun sin filas nuevas se envía: así se resuelven las pendientes ya registradas a mano.
            const respuesta = await enviar(todas, true);
            const abiertas = todas.filter((_, index) => !respuesta?.filas[index]?.resuelta);

            setYaResueltas(resueltasAlCargar.current + todas.length - abiertas.length);
            setSinGuardar(todas.filter((_, index) => !respuesta?.filas[index]?.resuelta && !respuesta?.filas[index]?.id));
            if (respuesta) setGuardadas(respuesta);

            const advertencias = abiertas.filter((fila) => fila.tipo === "ADVERTENCIA").length;
            return { errores: abiertas.length - advertencias, advertencias };
        },
        [enviar],
    );

    const marcar = useCallback(
        async (fila: FilaObservadaGuardada, resuelta: boolean) => {
            const respuesta = await enCuenta(() => filasObservadasService.marcar(fila.id, resuelta));
            if (respuesta) setGuardadas(respuesta);
        },
        [enCuenta],
    );

    return {
        pendientes: [...guardadas.pendientes, ...sinGuardar] as (FilaObservada | FilaObservadaGuardada)[],
        resueltas: guardadas.resueltas,
        yaResueltas,
        alCargar,
        alProcesar,
        marcar,
        reiniciarArchivo,
    };
};
