import { cleanup, screen } from "@testing-library/react";
import { MemoryRouter, Route, Routes } from "react-router";
import { afterEach, beforeEach, expect, it, vi } from "vitest";
import { renderWithAlerts as render } from "@/features/compensaciones/shared/test-alerts";
import { OtrosBonosPage } from "../evidencias/otros-bonos-page";
import { CompensacionRouteGuard } from "../shared/compensacion-route-guard";
import { storeManagerRouteAllowed } from "../shared/jefatura-route-policy";

const mocks = vi.hoisted(() => ({ routes: [] as string[], isStoreManager: true, isMarketing: false, isAdministrator: false }));
vi.mock("../shared/compensacion-perfil", () => ({
    useCompensacionPerfil: () => ({ ...mocks, isAdvisor: false, isFacturacion: false, isPagos: false, isResolving: false, userId: 3 }),
    advisorRouteAllowed: () => true,
}));
vi.mock("@/providers/session-cache-provider", () => ({ useSessionCache: () => ({ navegacion: { rutas_permitidas: mocks.routes }, isLoading: false }) }));
vi.mock("./marketing-capturas-page", () => ({
    MarketingCapturasPage: ({ alert, initialRecovery }: { alert?: boolean; initialRecovery?: boolean }) => (
        <h1>{alert ? "Marketing Alerta" : initialRecovery ? "Marketing Recuperación" : "Marketing Videos"}</h1>
    ),
}));

beforeEach(() => {
    mocks.routes = [];
    mocks.isStoreManager = true;
    mocks.isMarketing = false;
    mocks.isAdministrator = false;
});
afterEach(cleanup);
const open = (code: string) =>
    render(
        <MemoryRouter initialEntries={[`/compensaciones/otros-bonos/${code}`]}>
            <Routes>
                <Route
                    path="/compensaciones/otros-bonos/:codigo"
                    element={
                        <CompensacionRouteGuard>
                            <OtrosBonosPage />
                        </CompensacionRouteGuard>
                    }
                />
                <Route path="/403" element={<h1>Sin acceso</h1>} />
            </Routes>
        </MemoryRouter>,
    );

it.each(["alerta_temprana", "recuperacion_cliente"])("jefatura revisa %s solo si el servidor le concede la ruta (SQL 147)", (code) => {
    expect(storeManagerRouteAllowed(`/compensaciones/otros-bonos/${code}`)).toBe(true);
    open(code);
    expect(screen.getByRole("heading", { name: "Sin acceso" })).toBeVisible();
});
it.each([
    ["alerta_temprana", "Marketing Alerta"],
    ["recuperacion_cliente", "Marketing Recuperación"],
])("jefatura con la ruta concedida abre la pantalla de Marketing de %s", (code, title) => {
    mocks.routes = [`/compensaciones/otros-bonos/${code}`];
    open(code);
    expect(screen.getByRole("heading", { name: title })).toBeVisible();
});
it("jefatura no accede a video_viral aunque figure en la navegación", () => {
    mocks.routes = ["/compensaciones/otros-bonos/video_viral"];
    open("video_viral");
    expect(screen.getByRole("heading", { name: "Sin acceso" })).toBeVisible();
});
it.each(["isMarketing", "isAdministrator"] as const)("conserva las tres pantallas para %s", (role) => {
    mocks.isStoreManager = false;
    mocks[role] = true;
    for (const [code, title] of [
        ["video_viral", "Marketing Videos"],
        ["recuperacion_cliente", "Marketing Recuperación"],
        ["alerta_temprana", "Marketing Alerta"],
    ]) {
        mocks.routes = [`/compensaciones/otros-bonos/${code}`];
        open(code);
        expect(screen.getByRole("heading", { name: title })).toBeVisible();
        cleanup();
    }
});
