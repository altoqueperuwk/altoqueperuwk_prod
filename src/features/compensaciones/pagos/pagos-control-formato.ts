export const errorText = (e: unknown) => (e && typeof e === "object" && "message" in e ? String(e.message) : "No se pudo completar la solicitud");
export const money = (value: unknown) => (value == null || value === "" || !Number.isFinite(Number(value)) ? "—" : `S/ ${Number(value).toFixed(2)}`);

/** Ruta de Operaciones por cartera (banco de salida); solo se enlazan carteras conocidas. */
const CARTERAS_OPERACIONES = ["bcp", "bbva", "scotiabank", "banbif", "interbank", "safetypay"];
export const rutaOperaciones = (cartera: unknown) => {
    const clave = String(cartera ?? "")
        .trim()
        .toLowerCase();
    return CARTERAS_OPERACIONES.includes(clave) ? `/operaciones/${clave}` : null;
};
