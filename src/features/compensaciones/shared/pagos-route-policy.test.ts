import { describe, expect, it } from "vitest";
import { isCompensacionPagos } from "./compensacion-perfil";
import { pagosConceptMenus } from "./compensaciones-navigation";
import { pagosRouteAllowed, pagosRoutes } from "./pagos-route-policy";

describe("Pagos: acceso personal del bloque 1", () => {
    it("identifica el rol por id y respeta superadministración", () => {
        expect(isCompensacionPagos({ id: "11", email: "", id_rol: 2 })).toBe(true);
        for (const id_rol of [1, 3, 4, 5]) expect(isCompensacionPagos({ id: "11", email: "bcp_uno@atk.com", id_rol })).toBe(false);
        expect(isCompensacionPagos({ id: "11", email: "", id_rol: 2, flag_super_admin: true })).toBe(false);
        expect(isCompensacionPagos(null)).toBe(false);
    });
    it.each(pagosRoutes)("preserva la ruta propia %s", (route) => expect(pagosRouteAllowed(`${route}?mes=2026-11`)).toBe(true));
    it.each([
        "configuracion",
        "colaboradores",
        "liquidaciones",
        "cierres",
        "reportes",
        "mis-bonos-descuentos",
        "llamadas",
        "tarjetas-erroneas",
        "otros-bonos/liderazgo_subordinado",
    ])("rechaza %s aunque exista permiso antiguo", (route) => expect(pagosRouteAllowed(`/compensaciones/${route}`)).toBe(false));
    it("no altera bancos ni concede subrutas o Sistema", () => {
        expect(pagosRouteAllowed("/operaciones/bcp")).toBe(true);
        expect(pagosRouteAllowed("/compensaciones/asistencia/ajena")).toBe(false);
        expect(pagosRouteAllowed("/sistema/usuario")).toBe(false);
    });
    it("menú transversal no fabrica accesos ni expone supervisión", () => {
        const menus = pagosConceptMenus([
            {
                label: "Compensaciones",
                items: [
                    { label: "Resumen", href: "/compensaciones/resumen" },
                    { label: "Asistencia", href: "/compensaciones/asistencia" },
                    { label: "Sueldos", href: "/compensaciones/liquidaciones" },
                    { label: "Incidencias", href: "/compensaciones/incidencias" },
                ],
            },
        ]);
        const links = menus.flatMap((menu) => menu.items ?? []).map((item) => item.href);
        expect(links).toEqual(expect.arrayContaining(["/compensaciones/resumen", "/compensaciones/resumen?vista=centro", "/compensaciones/asistencia"]));
        expect(links).toHaveLength(5);
        expect(links).toContain("/compensaciones/incidencias");
        expect(links).not.toContain("/compensaciones/liquidaciones");
        expect(links).toContain("/compensaciones/resumen?vista=control-pagos");
        expect(pagosConceptMenus([])).toEqual([]);
    });
});
