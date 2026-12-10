/**
 * Señal "hay una solicitud nueva": se envía cuando la base ya confirmó un registro y las pantallas de bancos consultan en
 * ese momento. No lleva datos del cliente. Es una ayuda: si falla, el registro no se ve afectado y el aviso llega con la
 * revisión periódica.
 */
import type { RealtimeChannel } from "@supabase/supabase-js";
import { supabase } from "@/lib/supabase";

const TEMA = "atk-solicitudes";
const EVENTO = "revisar";

const oyentes = new Set<() => void>();
let escucha: RealtimeChannel | null = null;

export const enviarSenalSolicitud = () => {
    try {
        const yaAbierto = supabase.getChannels().some((canal) => canal.topic === `realtime:${TEMA}`);
        const canal = supabase.channel(TEMA);
        // Por HTTP: quien registra no necesita mantener una conexión abierta. No se espera la respuesta.
        void canal
            .httpSend(EVENTO, {})
            .catch(() => {})
            .finally(() => {
                if (!yaAbierto) void supabase.removeChannel(canal);
            });
    } catch {
        // Sin señal: queda la revisión periódica.
    }
};

/** Para registros: avisa y devuelve el mismo resultado. */
export const conSenalSolicitud = <T>(resultado: T): T => {
    enviarSenalSolicitud();
    return resultado;
};

export const escucharSenalSolicitud = (alRecibir: () => void) => {
    oyentes.add(alRecibir);
    try {
        escucha ??= supabase
            .channel(TEMA)
            .on("broadcast", { event: EVENTO }, () => oyentes.forEach((oyente) => oyente()))
            .subscribe();
    } catch {
        escucha = null;
    }
    return () => {
        oyentes.delete(alRecibir);
        // Margen para no cerrar y reabrir la conexión cuando la pantalla se vuelve a montar enseguida.
        setTimeout(() => {
            if (oyentes.size || !escucha) return;
            void supabase.removeChannel(escucha);
            escucha = null;
        }, 1_000);
    };
};
