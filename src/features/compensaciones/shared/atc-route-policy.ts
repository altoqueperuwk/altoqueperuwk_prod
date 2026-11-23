const root = "/compensaciones/";

/** Pantallas propias de ATC. La asignación del servidor sigue siendo obligatoria. */
export const advisorRoutes = [
    "resumen",
    "asistencia",
    "calificaciones",
    "llamadas",
    "atenciones",
    "chats-dni",
    "referidos",
    "tarjetas-erroneas",
    "otros-bonos/meta_sede_safetypay",
    "otros-bonos/propuesta_innovacion",
    "otros-bonos/tiktok_live",
].map((route) => root + route);

const routePath = (route: string) => route.split(/[?#]/)[0].replace(/\/+$/, "");

export const advisorRouteAllowed = (path: string) => {
    const pathname = routePath(path);
    return !pathname.startsWith(root) || advisorRoutes.includes(pathname);
};

/** Compatibilidad de enlaces: el guard exige el permiso del destino, nunca el del alias. */
export const advisorRouteRedirect = (path: string, search = ""): string | null => {
    const pathname = routePath(path);
    const summary = `${root}resumen`;
    if (pathname === `${root}mis-bonos-descuentos`) return summary;
    if (pathname === `${root}liquidaciones` && new URLSearchParams(search).get("vista") === "bonos-descuentos") return summary;
    if (pathname === "/atencion/mi-enlace-qr") return `${root}calificaciones`;
    if (pathname === `${root}atenciones` && new URLSearchParams(search).get("canal")?.toUpperCase() === "LIVE") return `${root}otros-bonos/tiktok_live`;
    const concepts: Record<string, string> = {
        [`${root}otros-bonos/bono_puntualidad`]: "BONO_PUNTUALIDAD",
        [`${root}otros-bonos/liderazgo_subordinado`]: "LIDERAZGO_SUBORDINADO",
        [`${root}otros-bonos/colaborador_mes_atenciones`]: "COLABORADOR_MES_ATENCIONES",
        [`${root}otros-bonos/colaborador_mes_calificaciones`]: "COLABORADOR_MES_CALIFICACIONES",
    };
    return concepts[pathname] ? `${summary}?concepto=${concepts[pathname]}` : null;
};
