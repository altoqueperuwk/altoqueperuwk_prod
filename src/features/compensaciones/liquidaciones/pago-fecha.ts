/** Los controles de pago usan la fecha y hora de la operación en Lima. */
export const pagoFechaLocal = (date = new Date()): string => {
    const parts = new Intl.DateTimeFormat("en-CA", {
        timeZone: "America/Lima",
        year: "numeric",
        month: "2-digit",
        day: "2-digit",
        hour: "2-digit",
        minute: "2-digit",
        hourCycle: "h23",
    }).formatToParts(date);
    const value = (type: Intl.DateTimeFormatPartTypes) => parts.find((part) => part.type === type)?.value;
    return `${value("year")}-${value("month")}-${value("day")}T${value("hour")}:${value("minute")}`;
};

export const pagoFechaISO = (value: string): string => {
    const local = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}$/.test(value);
    if (!local && !/^\d{4}-\d{2}-\d{2}T.+(?:Z|[+-]\d{2}:\d{2})$/.test(value)) throw new Error("Indica una fecha y hora válidas para el pago.");
    const date = new Date(local ? `${value}:00-05:00` : value);
    if (!Number.isFinite(date.getTime()) || (local && pagoFechaLocal(date) !== value)) throw new Error("Indica una fecha y hora válidas para el pago.");
    return date.toISOString();
};
