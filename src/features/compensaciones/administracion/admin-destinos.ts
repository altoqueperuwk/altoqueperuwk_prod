import { compensationPagosControlHref, compensationPath, getCompensationDestinations } from "../shared/compensacion-destinos";

export const adminGroups = [
    "Gestión de Personal",
    "Revisar Registros",
    "Control y Auditoría",
    "Sueldos y Cierre",
    "Consultar Resultados",
    "Configuración",
] as const;
type AdminGroup = (typeof adminGroups)[number];
export interface AdminDestination {
    href: string;
    label: string;
    description: string;
    group: AdminGroup;
}
const extra: AdminDestination[] = [
    {
        href: "/compensaciones/incidencias",
        label: "Reportes de Penalidad",
        description: "Revisa casos y descargos con sus responsables y consecuencias.",
        group: "Control y Auditoría",
    },
    {
        href: "/compensaciones/evidencias",
        label: "Evidencias",
        description: "Consulta expedientes y sus revisiones autorizadas.",
        group: "Control y Auditoría",
    },
    {
        href: "/compensaciones/liquidaciones",
        label: "Sueldos",
        description: "Revisa cálculos, aprobaciones y pagos de los colaboradores.",
        group: "Sueldos y Cierre",
    },
    {
        href: "/compensaciones/cierres",
        label: "Cierre Mensual",
        description: "Consulta el estado de consolidación y los bloqueos del período.",
        group: "Sueldos y Cierre",
    },
    {
        href: "/compensaciones/reportes",
        label: "Reportes",
        description: "Consulta reportes de compensaciones según tus accesos.",
        group: "Consultar Resultados",
    },
    {
        href: "/compensaciones/configuracion",
        label: "Administración",
        description: "Gestiona reglas y parámetros con vigencia y trazabilidad.",
        group: "Configuración",
    },
    {
        href: "/compensaciones/otros-bonos/bono_puntualidad",
        label: "Puntualidad y Disciplina",
        description: "Consulta la evaluación automática desde asistencia e incidencias.",
        group: "Consultar Resultados",
    },
    {
        href: "/compensaciones/otros-bonos/liderazgo_subordinado",
        label: "Bono Liderazgo",
        description: "Consulta el cálculo automático y el equipo considerado.",
        group: "Consultar Resultados",
    },
    {
        href: "/compensaciones/otros-bonos/colaborador_mes_atenciones",
        label: "Colaborador del Mes",
        description: "Revisa las fuentes y la adjudicación mensual del reconocimiento.",
        group: "Revisar Registros",
    },
];
export const getAdminDestinations = (routes: readonly string[]): AdminDestination[] => {
    const assigned = new Set(routes.map(compensationPath));
    const campaigns = ["/compensaciones/otros-bonos/video_viral", "/compensaciones/otros-bonos/recuperacion_cliente"];
    const shared: AdminDestination[] = getCompensationDestinations(routes).map((entry) => ({
        ...entry,
        label: campaigns.includes(entry.href) ? "Campañas de Marketing" : entry.label,
        group:
            entry.href === "/compensaciones/asistencia" || entry.href === "/compensaciones/colaboradores"
                ? "Gestión de Personal"
                : entry.group === "Supervisar Equipo" ||
                    ["/compensaciones/auditoria-activa", "/compensaciones/otros-bonos/alerta_temprana"].includes(entry.href)
                  ? "Control y Auditoría"
                  : entry.href === "/compensaciones/resumen"
                    ? "Consultar Resultados"
                    : "Revisar Registros",
        description:
            entry.href === "/compensaciones/resumen"
                ? "Consulta los pendientes de gestión por sede, rol y período."
                : entry.href === "/compensaciones/asistencia"
                  ? "Revisa marcaciones y solicitudes de corrección autorizadas."
                  : entry.href === "/compensaciones/colaboradores"
                    ? "Consulta fichas, asignaciones y vigencias de los colaboradores."
                    : "Consulta registros, evidencia y decisiones de esta opción.",
    }));
    return [
        ...shared,
        ...extra.filter((entry) => assigned.has(compensationPath(entry.href))),
        ...(assigned.has("/compensaciones/resumen")
            ? [
                  {
                      href: compensationPagosControlHref,
                      label: "Control de Pagos",
                      description: "Consulta cierres, vouchers y controles operativos autorizados.",
                      group: "Control y Auditoría" as const,
                  },
              ]
            : []),
    ];
};
