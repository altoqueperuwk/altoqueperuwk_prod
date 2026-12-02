/** Fecha y hora en Lima: DD/MM/AAAA, HH:mm. */
export const formatFechaHora = (fecha: string | null) =>
    fecha
        ? new Intl.DateTimeFormat("es-PE", {
              timeZone: "America/Lima",
              day: "2-digit",
              month: "2-digit",
              year: "numeric",
              hour: "2-digit",
              minute: "2-digit",
              hourCycle: "h23",
          }).format(new Date(fecha))
        : "—";

/** Día en Lima como AAAA-MM-DD, para comparar con un calendario. */
export const diaLima = (fecha: string) => new Intl.DateTimeFormat("en-CA", { timeZone: "America/Lima" }).format(new Date(fecha));

/** AAAA-MM-DD → DD/MM/AAAA sin pasar por zonas horarias. */
export const formatDia = (fecha: string | null) => (fecha ? fecha.split("-").reverse().join("/") : "—");

/** Solo el documento, nunca el nombre. El TXT de BCP antepone «EFECTIVO» y rellena con ceros. */
export const formatDni = (dni: string | null | undefined) => dni?.match(/\d{8,}/)?.[0].replace(/^0+(?=\d{8,}$)/, "") ?? "—";
