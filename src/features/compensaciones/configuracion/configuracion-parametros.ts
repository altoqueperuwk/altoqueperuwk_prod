export interface CambioParametro {
    tipo: "REGLA" | "META" | "PENALIDAD" | "ENTRADA" | "SALIDA" | "TOLERANCIA" | "REFRIGERIO" | "TOLERANCIA_CARGO";
    id: number;
    anterior: string;
    valor: string;
}

export const prepararCambiosParametros = (values: Record<string, string>, initial: Record<string, string>): CambioParametro[] => {
    const tipos: Record<string, CambioParametro["tipo"]> = {
        rule: "REGLA",
        goal: "META",
        penalty: "PENALIDAD",
        entry: "ENTRADA",
        exit: "SALIDA",
        tolerance: "TOLERANCIA",
        break: "REFRIGERIO",
        cargotol: "TOLERANCIA_CARGO",
    };
    return Object.entries(values).flatMap(([key, value]) => {
        if (value === initial[key]) return [];
        const [category, rawId, field] = key.split("-");
        const tipo = tipos[category === "journey" ? field : category];
        const id = Number(rawId);
        if (!tipo || !Number.isSafeInteger(id) || id <= 0 || initial[key] === undefined) {
            throw new Error("Actualiza la configuración antes de guardar.");
        }
        if (!value.trim()) throw new Error("Completa los campos modificados.");
        if (tipo === "ENTRADA" || tipo === "SALIDA") {
            if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(value)) throw new Error("Revisa el formato de los horarios.");
        } else if (!/^\d+(\.\d+)?$/.test(value) || !Number.isFinite(Number(value))) {
            throw new Error("Usa valores numéricos no negativos.");
        } else if (tipo === "TOLERANCIA_CARGO" && (!Number.isInteger(Number(value)) || Number(value) > 1440)) {
            throw new Error("La tolerancia debe ser un entero de minutos entre 0 y 1440.");
        }
        return [{ tipo, id, anterior: initial[key], valor: value }];
    });
};
