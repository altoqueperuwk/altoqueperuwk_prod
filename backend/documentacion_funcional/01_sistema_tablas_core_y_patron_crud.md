# Sistema, Seguridad, Clientes y CRUD — Guía Vigente

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Alcance y fuentes de identidad

El dominio Sistema administra estados, roles, sedes, comunidades, usuarios, permisos, bancos, empresas, cuentas y reglas comerciales. Clientes es un maestro compartido con Atención y Operaciones; no es una tabla laboral ni una comisión de captación.
Autenticación corresponde a Supabase Auth. El perfil de negocio está en tb_usuario y se vincula por auth_user_id. Rol, permiso de menú, cargo de Compensaciones y asignación laboral por vigencia no son equivalentes. Ocultar una ruta no reemplaza autorización en Edge/RPC.

## Patrón administrativo actual

FilterBar y DataTable compartidos; paginación20/50/100, estado editable cuando el módulo lo permite, popup Nuevo/Editar e historial. No mostrar PK como columna. Respetar las diferencias de cada módulo, sus datos y validaciones; no convertir todos los registros en capturas laborales.
El historial de catálogos usa snapshots de sus tablas espejo donde están implementadas. Comprobar el contrato de cada tabla/RPC antes de asumir una FK, una operación de borrado físico o el mismo historial para todos los dominios.
Usuarios y asignación de permisos tienen guardas administrativas de frontend y validación de identidad de servidor. Las operaciones privilegiadas de Auth se delegan a admin-user, no a una clave privilegiada en el navegador.

## Clientes y atribución

El cliente mantiene tipo/número de documento, nombre, datos de contacto, comunidad, estado y registro. Validar identidad documental y el resultado vigente de su consulta. La creación puede proceder de Atención u Operaciones; no atribuir automáticamente una captación al usuario que hizo cualquier operación posterior.
DNI/CE y comunidades son contextos comerciales; no sustituyen usuario, sede ni cargo. La regla de cliente nuevo y plazo de Compensaciones debe verificarse en su motor propio.

## Mapa técnico

- [Catálogos/usuarios/permisos](../backend_implementacion/01.core_catalogos_permisos.sql).
- [Clientes, bancos, empresas/cuentas y reglas](../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql).
- [Seguridad de catálogos](../backend_implementacion/51.seguridad_catalogos_usuario_admin.sql).
- [Administración frontend](../../src/features/sistema).
- [Clientes de Atención](../../src/features/atencion/cliente/atencion-cliente-page.tsx).
- [Usuarios y Auth](38_creacion_usuarios_supabase_auth.md).

## Validación pendiente del ambiente

La revisión confirma archivos y contratos locales, no cuentas autorizadas, ACL/RLS instaladas ni aislamiento de todas las RPC. Antes de cambiar accesos, revisar las funciones concretas y sus consumidores.
