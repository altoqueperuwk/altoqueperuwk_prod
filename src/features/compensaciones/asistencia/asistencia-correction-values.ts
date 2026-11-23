import type { AsistenciaJornada } from "./asistencia.types";

export const limaTime = (value: string | null) =>
    value ? new Intl.DateTimeFormat("en-GB", { hour: "2-digit", minute: "2-digit", hour12: false, timeZone: "America/Lima" }).format(new Date(value)) : "";

/** Identity and date remain attached to the selected journal. */
export const correctionValues = (
    jornada: AsistenciaJornada,
    entry: string,
    exit: string,
    flags: { ingreso_justificado: boolean; salida_justificada: boolean; dia_justificado: boolean },
    status?: string,
) => {
    if ([entry, exit].some((value) => value && !/^([01]\d|2[0-3]):[0-5]\d$/.test(value))) throw new Error("Ingresa horas válidas");
    let exitDate = jornada.fecha;
    if (entry && exit && exit < entry) {
        if (jornada.horario?.cruza_medianoche !== true) throw new Error("La salida no puede ser anterior a la entrada");
        exitDate = new Date(new Date(`${jornada.fecha}T12:00:00Z`).getTime() + 86400000).toISOString().slice(0, 10);
    }
    const changed = entry !== limaTime(jornada.entradaReal) || exit !== limaTime(jornada.salidaReal);
    return {
        entrada_real: entry ? `${jornada.fecha}T${entry}:00-05:00` : null,
        salida_real: exit ? `${exitDate}T${exit}:00-05:00` : null,
        estado_dia: status || (changed ? (entry && exit ? "COMPLETO" : entry ? "FALTA_SALIDA" : exit ? "FALTA_ENTRADA" : "AUSENTE") : jornada.estadoDia),
        ...flags,
    };
};
