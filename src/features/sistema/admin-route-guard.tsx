import type { ReactNode } from "react";
import { Navigate } from "react-router";
import { isAdministrator, useAuth } from "@/providers/auth-provider";

export const AdminRouteGuard = ({ children }: { children: ReactNode }) => {
    const { businessUser, isBusinessUserLoading, isLoading } = useAuth();

    if (isLoading || isBusinessUserLoading) {
        return <p role="status" className="p-6 text-sm text-tertiary">Verificando acceso…</p>;
    }

    return isAdministrator(businessUser) ? <>{children}</> : <Navigate to="/403" replace />;
};
