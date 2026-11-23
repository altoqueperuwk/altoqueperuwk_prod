/** Jefatura supervisa su equipo vigente; el servidor verifica cada expediente. */
export const storeManagerRoutes = [
    "resumen",
    "colaboradores",
    "asistencia",
    "calificaciones",
    "llamadas",
    "atenciones",
    "referidos",
    // Paquete K: "Incidencias del equipo" concentra los tres hallazgos de supervisión.
    "incidencias",
    "otros-bonos/meta_sede_safetypay",
    "otros-bonos/propuesta_innovacion",
    "otros-bonos/tiktok_live",
    // Marketing las registra; el Jefe de Tienda las revisa (SQL 147). Video Viral sigue siendo solo de Administración.
    "otros-bonos/alerta_temprana",
    "otros-bonos/recuperacion_cliente",
].map((route) => `/compensaciones/${route}`);
export const storeManagerRouteAllowed = (route: string) => {
    const path = route.split(/[?#]/)[0].replace(/\/+$/, "");
    // Uniforme e Indisciplina ya se registran desde "Incidencias del equipo"; las vistas por concepto quedan retiradas.
    if (path.startsWith("/compensaciones/") && /[?&]concepto=/.test(route)) return false;
    return !path.startsWith("/compensaciones/") || storeManagerRoutes.includes(path);
};
