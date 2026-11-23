import { AlertMessage, withAlertProvider } from "@/components/shared/alert-center";
import { useAtkBrand } from "@/hooks/use-atk-brand";
import { useCompensacionPerfil } from "../shared/compensacion-perfil";
import { ClientesNuevosPage } from "./clientes-nuevos-page";

/**
 * Registro Nuevo es la pantalla vigente para los perfiles autorizados.
 * La pantalla de atenciones legacy fue retirada: las rutas autorizadas usan
 * ClientesNuevosPage y los perfiles sin permiso quedan bloqueados por el guard.
 */
export const AtencionesPage = withAlertProvider(() => {
    useAtkBrand();
    const { isAdvisor, isStoreManager, isPagos, isAdministrator, isResolving } = useCompensacionPerfil();
    if (isResolving) return null;
    if (isAdvisor || isStoreManager || isPagos || isAdministrator) return <ClientesNuevosPage readOnly={isAdministrator} />;
    return <AlertMessage tone="notice">Registro Nuevo no está habilitado para este perfil.</AlertMessage>;
});
