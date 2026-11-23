import type { ReactNode } from "react";
import { cleanup, fireEvent, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router";
import { afterEach, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { administracionConceptMenus } from "../shared/compensaciones-navigation";
import { AdminCentroTrabajoPage } from "./admin-centro-page";
import { getAdminDestinations } from "./admin-destinos";

const cache = vi.hoisted(() => ({ navegacion: { rutas_permitidas: [] as string[] }, isLoading: false, navigationError: "" }));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => cache }));
vi.mock("@/components/application/app-layout", () => ({ AppLayout: ({ children }: { children: ReactNode }) => <>{children}</> }));
afterEach(() => {
    cleanup();
    cache.isLoading = false;
    cache.navigationError = "";
    cache.navegacion.rutas_permitidas = [];
});
it("incluye gestion administrativa solo si el servidor asigna sus rutas", () => {
    const routes = [
        "/compensaciones/resumen",
        "/compensaciones/liquidaciones",
        "/compensaciones/cierres",
        "/compensaciones/configuracion",
        "/compensaciones/incidencias",
    ];
    const items = getAdminDestinations(routes);
    expect(items.map((x) => x.label)).toEqual(
        expect.arrayContaining([
            "Dashboard",
            "Sueldos",
            "Cierre Mensual",
            "Administración",
            "Reportes de Penalidad",
            "Falta de Uniforme Completo",
            "Indisciplina Recurrente Activa",
            "Control de Pagos",
        ]),
    );
    expect(getAdminDestinations([])).toEqual([]);
    expect(getAdminDestinations(["/compensaciones/resumen"]).some((x) => x.label === "Sueldos")).toBe(false);
});
it("menu y cards coinciden en Control de Pagos sin crear un permiso diferente", () => {
    const menus = administracionConceptMenus([{ label: "General", items: [{ label: "Resumen", href: "/compensaciones/resumen" }] }]);
    const links = menus.flatMap((x) => x.items ?? []).map((x) => x.href);
    expect(links).toContain("/compensaciones/resumen?vista=control-pagos");
    expect(administracionConceptMenus(menus)).toEqual(menus);
});
it("no duplica Campañas y conserva el acceso cuando solo se asigna Recuperaciones", () => {
    const video = "/compensaciones/otros-bonos/video_viral",
        rec = "/compensaciones/otros-bonos/recuperacion_cliente";
    expect(getAdminDestinations([video, rec]).filter((x) => x.label === "Campañas de Marketing")).toHaveLength(1);
    expect(getAdminDestinations([rec])[0].href).toBe(rec);
});
it("busca tareas sin mezclar bonos personales ni registrar nada", () => {
    cache.navegacion.rutas_permitidas = ["/compensaciones/resumen", "/compensaciones/liquidaciones", "/compensaciones/asistencia"];
    render(
        <MemoryRouter>
            <AdminCentroTrabajoPage />
        </MemoryRouter>,
    );
    fireEvent.change(screen.getByRole("textbox", { name: "Buscar opción" }), { target: { value: "sueldos" } });
    expect(screen.getAllByRole("link")).toHaveLength(1);
    expect(screen.getByRole("link", { name: /Sueldos/ })).toHaveAttribute("href", "/compensaciones/liquidaciones");
});
it("un error de navegacion no muestra accesos antiguos", () => {
    cache.navegacion.rutas_permitidas = ["/compensaciones/liquidaciones"];
    cache.navigationError = "Sin conexión";
    render(
        <MemoryRouter>
            <AdminCentroTrabajoPage />
        </MemoryRouter>,
    );
    expect(screen.queryByRole("link")).toBeNull();
});
