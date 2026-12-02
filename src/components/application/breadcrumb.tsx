import { ChevronRight } from "@untitledui/icons";
import { useLocation } from "react-router";
import { compensacionesMenuLabel } from "@/features/compensaciones/shared/compensaciones-navigation";
import { useAtkBrand } from "@/hooks/use-atk-brand";
import { cx } from "@/utils/cx";

const routeLabels: Record<string, string> = {
    "/sistema/estado": "Estados",
    "/sistema/rol": "Roles",
    "/sistema/sucursal": "Sucursales",
    "/sistema/comunidad": "Comunidades",
    "/sistema/usuario": "Usuarios",
    "/sistema/permiso-menu": "Permisos Menu",
    "/sistema/permiso-usuario": "Permisos Usuario",
    "/sistema/cliente": "Clientes",
    "/sistema/codigo-servicio": "Codigos Servicio",
    "/sistema/banco": "Bancos",
    "/sistema/empresa": "Empresas",
    "/sistema/reglas-efectivizacion": "Reglas Efectivizacion",
    "/sistema/caja-operativa": "Caja Operativa",
    "/sistema": "Sistema",
    "/atencion": "Atencion al Cliente",
    "/atencion/cliente": "Clientes",
    "/atencion/mi-enlace-qr": "Mi enlace y QR",
    "/compensaciones": "Compensaciones",
    "/compensaciones/resumen": "Resumen",
    "/compensaciones/colaboradores": "Colaboradores",
    "/compensaciones/asistencia": "Asistencia",
    "/compensaciones/evidencias": "Todos los registros",
    "/compensaciones/calificaciones": "Atención Calificada",
    "/compensaciones/llamadas": "Llamadas",
    "/compensaciones/tarjetas-erroneas": "Tarjetas erróneas",
    "/compensaciones/referidos": "Referidos",
    "/compensaciones/atenciones": "Registro Nuevo",
    "/compensaciones/otros-bonos": "Otros bonos",
    "/compensaciones/otros-bonos/liderazgo_subordinado": "Bono Liderazgo",
    "/compensaciones/auditoria-activa": "Auditoría de Pagos",
    "/compensaciones/incidencias": "Incidencias del equipo",
    "/compensaciones/mal-flujo-safetypay": "Mal Flujo SafetyPay",
    "/compensaciones/conversacion-al-aire": "Conversación al Aire",
    "/compensaciones/error-registro-codigo": "Error en Registro o Código",
    "/compensaciones/liquidaciones": "Liquidaciones",
    "/compensaciones/mis-bonos-descuentos": "Mis Bonos y Penalidades",
    "/compensaciones/cierres": "Cierres",
    "/compensaciones/configuracion": "Configuración",
    "/compensaciones/reportes": "Reportes",
    "/operaciones": "Operaciones",
    "/operaciones/bcp": "BCP",
    "/operaciones/conciliacion": "Conciliación",
    "/operaciones/bbva": "BBVA",
    "/operaciones/scotiabank": "Scotiabank",
    "/operaciones/banbif": "BanBif",
    "/operaciones/interbank": "Interbank",
    "/operaciones/safetypay": "SafetyPay",
    "/operaciones/pos": "POS",
    "/operaciones/linkpago": "Link Pago",
    "/operaciones/deuda": "Pago Deuda",
    "/operaciones/pago-deuda": "Pago Deuda",
    "/operaciones/pagodeuda": "Pago Deuda",
    "/reportes": "Reportes",
    "/reportes/cierre-caja": "Cierre de Caja",
    "/reportes/conciliacion-bancaria": "Conciliación Bancaria",
    "/reportes/metricas-bancarias": "Métricas Bancarias",
    "/reportes/metricas-bancarias/pago-deuda": "Pago Deuda",
    "/reportes/metricas-bancarias/pos": "POS",
    "/reportes/metricas-bancarias/link-pago": "Link Pago",
    "/bandeja": "Bandeja",
    "/": "Home",
};

export const Breadcrumb = () => {
    const { pathname, search } = useLocation();
    const compact = pathname.startsWith("/compensaciones/");
    useAtkBrand(pathname.startsWith("/compensaciones"));

    return (
        <nav aria-label="Breadcrumb" className={cx("flex items-center gap-2", compact && "min-w-0 flex-1")}>
            <span className={cx("shrink-0 text-sm", pathname === "/" ? "font-medium text-primary" : "text-tertiary")}>Home</span>
            {pathname !== "/" &&
                pathname
                    .split("/")
                    .filter(Boolean)
                    .map((_segment, index, segments) => {
                        const fullPath = "/" + segments.slice(0, index + 1).join("/");
                        const fallbackLabel =
                            routeLabels[fullPath] ||
                            (pathname.startsWith("/compensaciones/otros-bonos/") && index === 2
                                ? segments[index].replaceAll("_", " ").replace(/^./, (letter) => letter.toUpperCase())
                                : segments[index].charAt(0).toUpperCase() + segments[index].slice(1));
                        const isLast = index === segments.length - 1;
                        const label = compensacionesMenuLabel(fallbackLabel, fullPath + (isLast ? search : ""));

                        return (
                            <span key={fullPath} className={cx("flex items-center gap-2", compact && (isLast ? "min-w-0" : "hidden shrink-0 sm:flex"))}>
                                <ChevronRight className="size-4 shrink-0 text-tertiary" aria-hidden="true" />
                                <span title={label} className={cx("text-sm", compact && "truncate", isLast ? "font-medium text-primary" : "text-tertiary")}>
                                    {label}
                                </span>
                            </span>
                        );
                    })}
        </nav>
    );
};
