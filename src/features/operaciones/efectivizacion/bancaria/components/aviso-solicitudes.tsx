import { useEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { Bell01 } from "@untitledui/icons";
import { AnimatePresence } from "motion/react";
import { ToastCard, getToastViewport } from "@/components/shared/toast-card";
import { prepararSonidoAviso, sonarAviso } from "@/features/operaciones/efectivizacion/bancaria/utils/sonido-aviso";
import { type AvisoSolicitud, operacionesRpcService } from "@/features/operaciones/efectivizacion/shared/services/operaciones-rpc.service";
import { formatMoney } from "@/features/operaciones/efectivizacion/shared/utils/money";
import { escucharSenalSolicitud } from "@/features/operaciones/efectivizacion/shared/utils/senal-solicitud";

export const INTERVALO_REVISION_MS = 60_000;
export const DURACION_AVISO_MS = 6_000;
/** Si pasó más tiempo sin revisar (equipo suspendido), lo acumulado no se avisa. */
const HUECO_MAXIMO_MS = 150_000;

interface AvisoSolicitudesProps {
    rutas: string[];
    idEmpresa?: number | null;
    idCuenta?: number | null;
    enabled?: boolean;
}

/**
 * Aviso en tiempo real de solicitudes POS y Pago Deuda para la empresa que se está atendiendo. Solo avisa lo que llega
 * mientras la pantalla está abierta, una vez por solicitud y de una en una.
 */
export const AvisoSolicitudes = ({ rutas, idEmpresa, idCuenta, enabled = true }: AvisoSolicitudesProps) => {
    const vistas = useRef(new Set<number>());
    const [cola, setCola] = useState<AvisoSolicitud[]>([]);
    const clave = rutas.join(",");
    const revisarAhora = useRef<() => void>(() => {});

    useEffect(() => prepararSonidoAviso(), []);
    // La señal llega apenas se registra una solicitud; la revisión periódica queda de respaldo.
    useEffect(() => escucharSenalSolicitud(() => revisarAhora.current()), []);

    useEffect(() => {
        setCola([]);
        if (!enabled || !idEmpresa) return;
        let cancelado = false;
        let ultimaRevision = 0;

        const revisar = async () => {
            try {
                const filas =
                    (await operacionesRpcService.getAvisoSolicitudes({
                        p_rutas: clave.split(","),
                        p_id_empresa: idEmpresa,
                        p_id_empresa_cuenta: idCuenta ?? null,
                    })) ?? [];
                if (cancelado) return;

                const ahora = Date.now();
                // La primera lectura (o la que sigue a una pausa larga) solo toma nota de lo que ya existía.
                const soloTomarNota = ahora - ultimaRevision > HUECO_MAXIMO_MS;
                ultimaRevision = ahora;
                const nuevas = filas.filter((fila) => fila.pendiente && !vistas.current.has(Number(fila.id)));
                filas.forEach((fila) => vistas.current.add(Number(fila.id)));

                if (soloTomarNota || !nuevas.length) return;
                setCola((actual) => [...actual, ...nuevas]);
                sonarAviso();
            } catch {
                // El aviso es una ayuda: si falla la consulta no interrumpe la operación y se reintenta.
            }
        };

        void revisar();
        revisarAhora.current = () => void revisar();
        const reloj = window.setInterval(() => void revisar(), INTERVALO_REVISION_MS);
        return () => {
            cancelado = true;
            revisarAhora.current = () => {};
            window.clearInterval(reloj);
        };
    }, [clave, enabled, idCuenta, idEmpresa]);

    const actual = cola[0];

    useEffect(() => {
        if (!actual) return;
        const reloj = window.setTimeout(() => setCola((resto) => resto.slice(1)), DURACION_AVISO_MS);
        return () => window.clearTimeout(reloj);
    }, [actual]);

    return createPortal(
        <AnimatePresence mode="wait">
            {actual && (
                <ToastCard
                    key={actual.id}
                    role="status"
                    color="blue"
                    icon={Bell01}
                    title={`Nueva solicitud · ${actual.tipo}`}
                    message={`DNI ${actual.dni_cliente ?? "-"} · ${formatMoney(actual.monto)}`}
                    onClose={() => setCola((resto) => resto.slice(1))}
                />
            )}
        </AnimatePresence>,
        getToastViewport(),
    );
};
