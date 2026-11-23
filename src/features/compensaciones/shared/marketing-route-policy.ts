/** Marketing: resultados propios y capturas del bloque 2; sin gestión administrativa. */
export const marketingRoutes = [
    "resumen",
    "asistencia",
    "referidos",
    "incidencias",
    "otros-bonos/bono_puntualidad",
    "otros-bonos/video_viral",
    "otros-bonos/recuperacion_cliente",
    "otros-bonos/alerta_temprana",
    "otros-bonos/tiktok_live",
    "otros-bonos/propuesta_innovacion",
].map((route) => `/compensaciones/${route}`);
export const marketingRouteAllowed = (path: string) => {
    const route = path.split(/[?#]/)[0].replace(/\/+$/, "");
    if (["/sistema", "/reportes", "/dashboard"].includes(route) || route.startsWith("/sistema/") || route.startsWith("/reportes/")) return false;
    return (route !== "/compensaciones" && !route.startsWith("/compensaciones/")) || marketingRoutes.includes(route);
};
