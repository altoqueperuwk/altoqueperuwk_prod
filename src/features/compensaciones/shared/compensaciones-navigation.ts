import { LayoutGrid01 } from "@untitledui/icons";
import type { NavItemType } from "@/components/application/app-navigation/config";
import { advisorRouteAllowed } from "./atc-route-policy";
import { compensationDestinations, compensationPagosControlHref, compensationViewKey, compensationWorkspaceHref } from "./compensacion-destinos";
import { facturacionRouteAllowed } from "./facturacion-route-policy";
import { storeManagerRouteAllowed } from "./jefatura-route-policy";
import { marketingRouteAllowed } from "./marketing-route-policy";
import { pagosRouteAllowed } from "./pagos-route-policy";

const root = "/compensaciones";
const bonus = `${root}/otros-bonos`;

/** Única definición de nombres, grupos y orden para todos los perfiles. */
const sections: { label: string; entries: [string, string][] }[] = [
    {
        label: "General",
        entries: [
            [compensationWorkspaceHref, "Centro de Trabajo"],
            [`${root}/resumen`, "Dashboard"],
            [compensationPagosControlHref, "Control de Pagos"],
        ],
    },
    {
        label: "Personal",
        entries: [
            [`${root}/asistencia`, "Asistencia"],
            [`${root}/colaboradores`, "Colaboradores"],
            [`${root}/calificaciones`, "Atención Calificada"],
        ],
    },
    {
        label: "Registros",
        entries: [
            [`${bonus}/meta_sede_safetypay`, "SafetyPay"],
            [`${root}/referidos`, "Referidos"],
            [`${root}/llamadas`, "Llamadas"],
            [`${root}/tarjetas-erroneas`, "Tarjetas Erróneas"],
            [`${root}/atenciones`, "Registro Nuevo"],
            [`${bonus}/recuperacion_cliente`, "Campañas de Marketing"],
            [`${bonus}/reporte_abandono`, "Abandono Comercial"],
        ],
    },
    {
        label: "Bonos",
        entries: [
            [`${bonus}/bono_puntualidad`, "Puntualidad y Disciplina"],
            [`${bonus}/propuesta_innovacion`, "Propuesta de Innovación"],
            [`${bonus}/tiktok_live`, "TikTok Live"],
            [`${root}/mis-bonos-descuentos`, "Mis Bonos y Penalidades"],
            [`${bonus}/liderazgo_subordinado`, "Bono Liderazgo"],
            [`${bonus}/colaborador_mes_atenciones`, "Colaborador del Mes"],
            [`${bonus}/video_viral`, "Campañas de Marketing"],
        ],
    },
    {
        label: "Control",
        entries: [
            [`${root}/auditoria-activa`, "Auditoría de Pagos"],
            [`${root}/incidencias`, "Incidencias del equipo"],
            [`${root}/incidencias?concepto=uniforme`, "Falta de Uniforme Completo"],
            [`${root}/incidencias?concepto=indisciplina`, "Indisciplina Recurrente Activa"],
            [`${root}/evidencias`, "Evidencias"],
            [`${bonus}/alerta_temprana`, "Alerta Temprana"],
        ],
    },
    {
        label: "Liquidaciones",
        entries: [
            [`${root}/liquidaciones`, "Sueldos"],
            [`${root}/cierres`, "Cierre Mensual"],
        ],
    },
    {
        label: "Gestión de Bonos",
        entries: [
            [`${root}/configuracion`, "Administración"],
            [`${root}/reportes`, "Reportes"],
        ],
    },
];

const menuLabels = new Map([
    ...sections.flatMap((section) => section.entries),
    ...compensationDestinations.map((entry): [string, string] => [entry.href, entry.label]),
]);
const routePath = (route: string) => route.split(/[?#]/)[0].replace(/\/+$/, "");
export const compensacionesMenuLabel = (label: string, route?: string | null) => (route ? (menuLabels.get(compensationViewKey(route)) ?? label) : label);

/** Ordena únicamente enlaces recibidos; nunca crea accesos. */
export const groupCompensacionesMenu = (items: NavItemType[]): NavItemType[] => {
    const result = sections.flatMap((section) => {
        const entries = section.entries.flatMap(([route, label]) =>
            items.filter((item) => compensationViewKey(item.href ?? "") === route).map((item) => ({ ...item, label })),
        );
        return entries.length ? [{ label: section.label, sectionHeading: true }, ...entries] : [];
    });
    const extra = items.filter((item) => !menuLabels.has(compensationViewKey(item.href ?? "")));
    return extra.length ? [...result, { label: "Otras Actividades", sectionHeading: true }, ...extra] : result;
};

export const compensacionesMainMenus = (items: NavItemType[]): NavItemType[] => {
    const groups: NavItemType[] = [];
    for (const item of groupCompensacionesMenu(items)) {
        if (item.sectionHeading) groups.push({ label: item.label, items: [] });
        else groups.at(-1)?.items?.push(item);
    }
    return groups;
};

/** Presentación transversal; el rol solo filtra permisos antes de reagrupar. */
export const sharedCompensacionesMenus = (authorizedGroups: NavItemType[], includePersonalSupervision = true, separateCampaigns = false): NavItemType[] => {
    const entries = authorizedGroups.flatMap((group) => group.items ?? []);
    const compensation = entries.filter((item) => routePath(item.href ?? "").startsWith(`${root}/`));
    // A second view of an assigned resource, not a newly assigned permission.
    const dashboard = compensation.find((item) => compensationViewKey(item.href ?? "") === `${root}/resumen`);
    const views = compensation.filter(
        (item) =>
            compensationViewKey(item.href ?? "") !== compensationWorkspaceHref &&
            (separateCampaigns ||
                compensationViewKey(item.href ?? "") !== `${bonus}/recuperacion_cliente` ||
                !compensation.some((entry) => compensationViewKey(entry.href ?? "") === `${bonus}/video_viral`)) &&
            (includePersonalSupervision || !compensationViewKey(item.href ?? "").startsWith(`${root}/incidencias?concepto=`)),
    );
    if (dashboard) views.push({ ...dashboard, href: compensationWorkspaceHref, label: "Centro de Trabajo", icon: LayoutGrid01, badge: undefined });
    const incidences = compensation.find((item) => compensationViewKey(item.href ?? "") === `${root}/incidencias`);
    if (incidences && includePersonalSupervision) {
        for (const concept of ["uniforme", "indisciplina"]) {
            const href = `${root}/incidencias?concepto=${concept}`;
            if (!views.some((item) => compensationViewKey(item.href ?? "") === href)) views.push({ ...incidences, href, badge: undefined });
        }
    }
    const remaining = authorizedGroups.flatMap((group) => {
        const items = group.items?.filter((item) => !compensation.includes(item));
        return items?.length ? [{ ...group, items }] : [];
    });
    const operations = (group: NavItemType) => group.items?.some((item) => item.href?.startsWith("/operaciones/"));
    return [...remaining.filter(operations), ...compensacionesMainMenus(views), ...remaining.filter((group) => !operations(group))];
};

const filterMenus = (groups: NavItemType[], allowed: (route: string) => boolean, includePersonalSupervision = true, separateCampaigns = false) =>
    sharedCompensacionesMenus(
        groups.flatMap((group) => {
            const items = group.items?.filter((item) => allowed(item.href ?? ""));
            return items?.length ? [{ ...group, items }] : [];
        }),
        includePersonalSupervision,
        separateCampaigns,
    );

export const atcConceptMenus = (groups: NavItemType[]) =>
    filterMenus(groups, (route) => routePath(route) !== "/atencion/mi-enlace-qr" && advisorRouteAllowed(routePath(route)));
export const jefaturaConceptMenus = (groups: NavItemType[]) => {
    // Incidencias del equipo concentra los tres hallazgos; Uniforme e Indisciplina
    // permanecen bloqueados como rutas por concepto (D3).
    return filterMenus(groups, (route) => !route.startsWith("/sistema/") && storeManagerRouteAllowed(route), false);
};
/** Para Facturación "Colaboradores" es su propia ficha, no una lista del equipo. */
export const facturacionConceptMenus = (groups: NavItemType[]) =>
    filterMenus(groups, facturacionRouteAllowed, false).map((group) => ({
        ...group,
        // Facturación ve solo sus propias incidencias: la opción se llama "Incidencias", no "del equipo".
        items: group.items?.map((item) =>
            routePath(item.href ?? "") === `${root}/colaboradores`
                ? { ...item, label: "Mi ficha" }
                : routePath(item.href ?? "") === `${root}/incidencias`
                  ? { ...item, label: "Incidencias" }
                  : item,
        ),
    }));
/** Pagos ve solo sus propias incidencias: la opción se llama "Incidencias", no "del equipo". */
export const pagosConceptMenus = (groups: NavItemType[]) =>
    filterMenus(
        groups.map((group) => {
            const dashboard = group.items?.find((item) => item.href === "/compensaciones/resumen");
            return dashboard
                ? { ...group, items: [...(group.items ?? []), { ...dashboard, href: compensationPagosControlHref, label: "Control de Pagos" }] }
                : group;
        }),
        (route) => route.split(/[?#]/)[0] !== "/compensaciones/mis-bonos-descuentos" && pagosRouteAllowed(route),
        false,
    ).map((group) => ({
        ...group,
        items: group.items?.map((item) => (routePath(item.href ?? "") === `${root}/incidencias` ? { ...item, label: "Incidencias" } : item)),
    }));

const marketingLabels: Record<string, string> = {
    [`${bonus}/video_viral`]: "Video Viral",
    [`${bonus}/recuperacion_cliente`]: "Recuperación",
    [`${root}/incidencias`]: "Incidencias",
};
/** Marketing ve Video Viral y Recuperación como dos entradas, e Incidencias solo con lo propio. */
export const marketingConceptMenus = (groups: NavItemType[]) =>
    filterMenus(groups, (route) => route.split(/[?#]/)[0] !== "/compensaciones/mis-bonos-descuentos" && marketingRouteAllowed(route), false, true).map(
        (group) => ({
            ...group,
            items: group.items?.map((item) => {
                const label = marketingLabels[routePath(item.href ?? "")];
                return label ? { ...item, label } : item;
            }),
        }),
    );

/** Administración conserva los permisos de destino; Control de Pagos es vista del Dashboard. */
export const administracionConceptMenus = (groups: NavItemType[]) =>
    sharedCompensacionesMenus(
        groups.map((group) => {
            const items = group.items?.filter(
                (item) => !["/compensaciones/mis-bonos-descuentos", "/atencion/mi-enlace-qr"].includes(routePath(item.href ?? "")),
            );
            const dashboard = items?.find((item) => item.href === "/compensaciones/resumen");
            return {
                ...group,
                items:
                    dashboard && !items?.some((item) => item.href === compensationPagosControlHref)
                        ? [...(items ?? []), { ...dashboard, href: compensationPagosControlHref, label: "Control de Pagos", badge: undefined }]
                        : items,
            };
        }),
    );
