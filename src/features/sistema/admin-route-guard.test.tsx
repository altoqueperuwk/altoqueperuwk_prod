import { render, screen } from "@testing-library/react";
import { MemoryRouter, Route, Routes } from "react-router";
import { beforeEach, describe, expect, it, vi } from "vitest";
import { AdminRouteGuard } from "./admin-route-guard";

const auth = vi.hoisted(() => ({
    state: { businessUser: null as Record<string, unknown> | null, isBusinessUserLoading: false, isLoading: false },
}));

vi.mock("@/providers/auth-provider", () => ({ useAuth: () => auth.state, isAdministrator: (user: Record<string, unknown> | null) => Number(user?.id_rol) === 1 || user?.flag_super_admin === true }));

const renderRoute = () => render(
    <MemoryRouter initialEntries={["/sistema/permiso-usuario"]}>
        <Routes>
            <Route path="/403" element={<p>Acceso denegado</p>} />
            <Route path="/sistema/permiso-usuario" element={<AdminRouteGuard><p>Gestión de permisos</p></AdminRouteGuard>} />
        </Routes>
    </MemoryRouter>,
);

describe("AdminRouteGuard", () => {
    beforeEach(() => { auth.state = { businessUser: null, isBusinessUserLoading: false, isLoading: false }; });

    it("deniega a una asesora incluso al abrir directamente la ruta", () => {
        auth.state.businessUser = { id_rol: 4 };
        renderRoute();
        expect(screen.getByText("Acceso denegado")).toBeTruthy();
        expect(screen.queryByText("Gestión de permisos")).toBeNull();
    });

    it("permite al administrador", () => {
        auth.state.businessUser = { id_rol: 1 };
        renderRoute();
        expect(screen.getByText("Gestión de permisos")).toBeTruthy();
    });

    it("espera la resolución del perfil antes de decidir", () => {
        auth.state.isBusinessUserLoading = true;
        renderRoute();
        expect(screen.getByRole("status").textContent).toContain("Verificando");
    });
});
