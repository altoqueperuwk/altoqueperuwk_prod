/** Pagos: resultados propios y capturas operativas; sin gestión de planillas o disciplina. */
export const pagosRoutes = [
    "resumen",
    "asistencia",
    "atenciones",
    "referidos",
    "calificaciones",
    "auditoria-activa",
    "incidencias",
    "otros-bonos/bono_puntualidad",
    "otros-bonos/tiktok_live",
    "otros-bonos/propuesta_innovacion",
    "otros-bonos/reporte_abandono",
].map((route) => `/compensaciones/${route}`);
export const pagosRouteAllowed = (path: string) => {
    const route = path.split(/[?#]/)[0].replace(/\/+$/, "");
    if (route === "/sistema" || route.startsWith("/sistema/")) return false;
    return !route.startsWith("/compensaciones/") || pagosRoutes.includes(route);
};
