import { describe, expect, it } from "vitest";
import {
    atcConceptMenus,
    compensacionesMainMenus,
    compensacionesMenuLabel,
    facturacionConceptMenus,
    groupCompensacionesMenu,
    jefaturaConceptMenus,
    sharedCompensacionesMenus,
} from "./compensaciones-navigation";

describe("Agrupación de Compensaciones", () => {
    it("usa el mismo nombre y grupo para cada ruta compartida en todos los perfiles", () => {
        const routes = [
            "asistencia",
            "colaboradores",
            "calificaciones",
            "atenciones",
            "llamadas",
            "referidos",
            "tarjetas-erroneas",
            "resumen",
            "incidencias",
            "evidencias",
            "auditoria-activa",
            "mis-bonos-descuentos",
            "otros-bonos/bono_puntualidad",
            "otros-bonos/propuesta_innovacion",
            "otros-bonos/meta_sede_safetypay",
            "otros-bonos/tiktok_live",
            "otros-bonos/liderazgo_subordinado",
        ];
        const input = [{ label: "Catálogo", items: routes.map((route) => ({ label: "Nombre anterior", href: `/compensaciones/${route}`, badge: 2 })) }];
        const original = structuredClone(input);
        const baseline = sharedCompensacionesMenus(input);
        const expected = new Map(baseline.flatMap((group) => (group.items ?? []).map((item) => [item.href, { group: group.label, label: item.label }])));
        for (const build of [atcConceptMenus, jefaturaConceptMenus, facturacionConceptMenus, sharedCompensacionesMenus]) {
            const result = build(input);
            for (const group of result)
                for (const item of group.items ?? []) {
                    // Incidencias del equipo es la única entrada unificada para supervisión.
                    const own = expected.get(item.href);
                    const esFichaPropia = build === facturacionConceptMenus && item.href === "/compensaciones/colaboradores";
                    // Facturación ve solo sus incidencias: "Incidencias", no "del equipo".
                    const esIncidenciaPropia = build === facturacionConceptMenus && item.href === "/compensaciones/incidencias";
                    expect({ group: group.label, label: item.label }).toEqual(
                        esFichaPropia ? { ...own, label: "Mi ficha" } : esIncidenciaPropia ? { ...own, label: "Incidencias" } : own,
                    );
                    expect(item.badge).toBe(item.href?.includes("vista=centro") || item.href?.includes("concepto=") ? undefined : 2);
                }
            expect(build(result)).toEqual(result);
        }
        expect(input).toEqual(original);
        expect(compensacionesMenuLabel("Anterior", "/compensaciones/atenciones/?mes=2026-10")).toBe("Registro Nuevo");
    });
    it("homologa el menú ATC y conserva las rutas e información de los enlaces", () => {
        const groups = [
            { label: "Operaciones", items: [{ label: "BCP", href: "/operaciones/bcp", badge: 3 }] },
            ...compensacionesMainMenus([
                { label: "Resumen", href: "/compensaciones/resumen" },
                { label: "Mi ficha", href: "/compensaciones/colaboradores" },
                { label: "Asistencia", href: "/compensaciones/asistencia" },
                { label: "Calificaciones", href: "/compensaciones/calificaciones" },
                { label: "Mi sueldo", href: "/compensaciones/liquidaciones" },
                { label: "Mi resumen", href: "/compensaciones/mis-bonos-descuentos" },
                { label: "Puntualidad", href: "/compensaciones/otros-bonos/bono_puntualidad" },
                { label: "Colaborador", href: "/compensaciones/otros-bonos/colaborador_mes_atenciones" },
                { label: "SafetyPay", href: "/compensaciones/otros-bonos/meta_sede_safetypay" },
                { label: "Referido", href: "/compensaciones/referidos" },
                { label: "Llamadas", href: "/compensaciones/llamadas" },
                { label: "Tarjetas", href: "/compensaciones/tarjetas-erroneas" },
                { label: "Atenciones", href: "/compensaciones/atenciones" },
                { label: "Evidencias", href: "/compensaciones/evidencias" },
                { label: "Idea", href: "/compensaciones/otros-bonos/propuesta_innovacion" },
                { label: "TikTok", href: "/compensaciones/otros-bonos/tiktok_live" },
            ]),
            { label: "Atención al Cliente", items: [{ label: "Mi enlace y QR", href: "/atencion/mi-enlace-qr" }] },
        ];
        const original = structuredClone(groups);
        const result = atcConceptMenus(groups);
        expect(result.map((g) => g.label)).toEqual(["Operaciones", "General", "Personal", "Registros", "Bonos"]);
        expect(result[1].items?.map((i) => i.label)).toEqual(["Centro de Trabajo", "Dashboard"]);
        expect(result[2].items?.map((i) => i.label)).toEqual(["Asistencia", "Atención Calificada"]);
        expect(result[3].items?.map((i) => i.label)).toEqual(["SafetyPay", "Referidos", "Llamadas", "Tarjetas Erróneas", "Registro Nuevo"]);
        expect(result[4].items?.map((i) => i.label)).toEqual(["Propuesta de Innovación", "TikTok Live"]);
        const hrefs = result.flatMap((g) => g.items ?? []).map((i) => i.href);
        expect(new Set(hrefs).size).toBe(hrefs.length);
        const removed = [
            "/compensaciones/evidencias",
            "/compensaciones/otros-bonos/colaborador_mes_atenciones",
            "/compensaciones/liquidaciones",
            "/atencion/mi-enlace-qr",
            "/compensaciones/colaboradores",
            "/compensaciones/otros-bonos/bono_puntualidad",
            "/compensaciones/mis-bonos-descuentos",
        ];
        for (const group of groups)
            for (const item of group.items ?? []) {
                if (removed.includes(item.href ?? "")) expect(hrefs).not.toContain(item.href);
                else expect(hrefs).toContain(item.href);
            }
        expect(result[0]).toEqual(groups[0]);
        expect(groups).toEqual(original);
        expect(atcConceptMenus(result)).toEqual(result);
    });
    it("no muestra opciones sin permiso ni secciones vacías", () => {
        const result = atcConceptMenus([{ label: "Gestión comercial", items: [{ label: "Llamada", href: "/compensaciones/llamadas" }] }]);
        expect(result).toEqual([{ label: "Registros", items: [{ label: "Llamadas", href: "/compensaciones/llamadas" }] }]);
        expect(atcConceptMenus([])).toEqual([]);
    });
    it("promueve cada sección a menú principal sin contenedor Compensaciones", () => {
        const entries = [
            { label: "Asistencia", href: "/compensaciones/asistencia" },
            { label: "Llamadas", href: "/compensaciones/llamadas" },
        ];
        const result = compensacionesMainMenus(entries);
        expect(result).toEqual([
            { label: "Personal", items: [entries[0]] },
            { label: "Registros", items: [entries[1]] },
        ]);
        expect(result.some((menu) => menu.label === "Compensaciones" || menu.sectionHeading)).toBe(false);
        expect(compensacionesMainMenus([])).toEqual([]);
    });
    it("ordena secciones y mantiene enlaces directos", () => {
        const result = groupCompensacionesMenu([
            { label: "Configuración", href: "/compensaciones/configuracion" },
            { label: "Llamadas", href: "/compensaciones/llamadas" },
            { label: "Asistencia", href: "/compensaciones/asistencia" },
        ]);
        expect(result.map((item) => item.label)).toEqual(["Personal", "Asistencia", "Registros", "Llamadas", "Gestión de Bonos", "Administración"]);
        expect(result.every((item) => !item.items)).toBe(true);
    });
    it("no crea accesos ni encabezados vacíos", () => {
        expect(groupCompensacionesMenu([])).toEqual([]);
        const result = groupCompensacionesMenu([{ label: "Llamadas", href: "/compensaciones/llamadas" }]);
        expect(result.filter((item) => !item.sectionHeading)).toEqual([{ label: "Llamadas", href: "/compensaciones/llamadas" }]);
    });
    it("preserva futuras opciones sin clasificación e iconos originales", () => {
        const entry = { label: "Nuevo bono", href: "/compensaciones/otros-bonos/nuevo", accentColor: "original" };
        expect(groupCompensacionesMenu([entry])).toEqual([{ label: "Otras Actividades", sectionHeading: true }, entry]);
    });
    it("clasifica Calificaciones en Personal y mantiene etiquetas cortas fuera del menú legado", () => {
        const items = [
            { label: "Calificaciones", href: "/compensaciones/calificaciones" },
            { label: "Nombre extenso del bono", href: "/compensaciones/otros-bonos/colaborador_mes_atenciones" },
        ];
        expect(groupCompensacionesMenu(items)).toEqual([
            { label: "Personal", sectionHeading: true },
            { ...items[0], label: "Atención Calificada" },
            { label: "Bonos", sectionHeading: true },
            { ...items[1], label: "Colaborador del Mes" },
        ]);
        expect(compensacionesMenuLabel("Nombre extenso del bono", items[1].href)).toBe("Colaborador del Mes");
    });
    it("acorta nombres de bonos sin mutar el catálogo ni cambiar rutas, iconos o permisos", () => {
        const names = [
            ["bono_puntualidad", "Puntualidad y Disciplina"],
            ["colaborador_mes_atenciones", "Colaborador del Mes"],
            ["liderazgo_subordinado", "Bono Liderazgo"],
            ["recuperacion_cliente", "Campañas de Marketing"],
            ["reporte_abandono", "Abandono Comercial"],
            ["meta_sede_safetypay", "SafetyPay"],
            ["propuesta_innovacion", "Propuesta de Innovación"],
            ["tiktok_live", "TikTok Live"],
            ["video_viral", "Campañas de Marketing"],
            ["alerta_temprana", "Alerta Temprana"],
        ];
        const entries = names.map(([code]) => ({ label: `Nombre largo: ${code}`, href: `/compensaciones/otros-bonos/${code}`, badge: 2 }));
        const original = structuredClone(entries);
        const groups = compensacionesMainMenus(entries);
        const links = groups.flatMap((group) => group.items ?? []);
        expect(links).toHaveLength(entries.length);
        for (const [code, label] of names) {
            const href = `/compensaciones/otros-bonos/${code}`;
            expect(links.find((item) => item.href === href)).toEqual({ ...entries.find((item) => item.href === href), label });
        }
        expect(groups.every((group) => group.label.length <= 21)).toBe(true);
        expect(links.every((link) => link.label.length <= 30)).toBe(true);
        expect(entries).toEqual(original);
    });
});
