# Usuarios y Supabase Auth — Contrato Vigente

<!-- vigencia-documental-20261112 -->

Actualizado por contraste local el12/11/2026. La sección de origen se conserva al final como antecedente; sus frases sobre ausencia de auth_user_id y alta directa por f_post_tb_usuario ya no describen la implementación actual.

## Flujo implementado

1. La ruta /sistema/usuario se monta con AdminRouteGuard en el frontend.
2. usuarioService.create y usuarioService.update invocan la función Edge admin-user mediante supabase.functions.invoke. No crean por sí solas la identidad de Auth mediante una RPC de tablas.
3. La función Edge valida Bearer/token con Auth, resuelve el perfil de negocio y comprueba rol/estado/sucursal y las restricciones del solicitante. Tiene controles adicionales para roles delegados; eso no habilita automáticamente su ruta en el frontend.
4. tb_usuario contiene auth_user_id como vínculo con el UUID de Auth. Existe compatibilidad de perfiles no vinculados por email; no convertirla en el mecanismo primario ni asumir que el email es una clave inmutable entre ambos sistemas.
5. Crear/invitar, actualizar Auth y guardar el perfil son pasos coordinados por el backend privilegiado. Revisar sus ramas de compensación/reversión ante fallos; no asumir una transacción SQL que incluya el servicio Auth externo.
6. La aceptación de invitación tiene ruta /auth/accept-invite. Un login válido no concede acceso a todos los menús/RPC.

## Seguridad y permisos

- La clave privilegiada solo corresponde al entorno servidor de Edge; nunca al bundle del navegador.
- Las lecturas y asignaciones de usuarios/permisos tienen endurecimiento en SQL51. El rol administrador y flag_super_admin se contrastan contra la identidad real y estado activo.
- Menú, autorización de servidor y cargo de Compensaciones se validan de forma independiente. Crear un usuario no equivale a crear un colaborador ni a asignarle sueldo, sede laboral histórica o beneficios.
- Un cambio de perfil para pruebas lo realiza el usuario; no buscar credenciales ni automatizar una suplantación desde archivos.

## Fuentes y alcance de comprobación

- [Servicio de usuarios](../../src/services/usuario.service.ts).
- [Función Edge admin-user](../../supabase/functions/admin-user/index.ts).
- [Rutas y guardas](../../src/main.tsx).
- [Autenticación/perfil](../../src/providers/auth-provider.tsx).
- [Tabla de usuarios y evolución auth_user_id](../backend_implementacion/01.core_catalogos_permisos.sql).
- [Seguridad de usuarios/permisos](../backend_implementacion/51.seguridad_catalogos_usuario_admin.sql).

Esta revisión no envió invitaciones, no creó usuarios ni comprobó configuración/despliegue de Edge en un ambiente remoto. No inferirlo de la presencia del código.

## Antecedente preservado

El contenido de origen se conserva en la copia Markdown de consolidación fuera del contexto activo. No sustituye el contrato actual descrito arriba.
