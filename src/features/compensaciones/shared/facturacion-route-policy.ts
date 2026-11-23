/** Facturación (rol 5). Esta lista restringe permisos existentes; nunca los concede. */
export const facturacionRoutes = [
    "resumen",
    "colaboradores",
    "asistencia",
    "incidencias",
    "referidos",
    "otros-bonos/bono_puntualidad",
    "auditoria-activa",
    "otros-bonos/propuesta_innovacion",
].map((route) => `/compensaciones/${route}`);

export const facturacionRouteAllowed = (path: string) => {
    const route = path.split(/[?#]/)[0].replace(/\/+$/, "");
    if (route === "/sistema" || route.startsWith("/sistema/")) return false;
    return !route.startsWith("/compensaciones/") || facturacionRoutes.includes(route);
};
