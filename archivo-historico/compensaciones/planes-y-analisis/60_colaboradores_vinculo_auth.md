# Colaboradores: vinculación de cuenta de acceso — 10/10/2026

## Cambio

El alta y la edición de colaboradores del archivo 20 completan `tb_usuario.auth_user_id` dentro de la misma transacción de guardado. El helper privado busca por el correo del **usuario operativo**, no por datos libres de la ficha ni por un ID Auth enviado desde el navegador.

Requisitos: un solo usuario operativo para ese correo, una sola cuenta Auth no eliminada, correo confirmado, vínculo previo compatible y cuenta no vinculada a otro usuario. Bloquea identidades ambiguas o inconsistentes sin reemplazar vínculos automáticamente. Bloquea la cuenta Auth durante la comprobación para evitar cambios concurrentes del correo.

Si falta la cuenta Auth o está pendiente de confirmar, devuelve un mensaje específico y no deja una ficha parcialmente guardada. **No crea ni invita cuentas Auth automáticamente**: el alta de acceso sigue siendo necesaria si la cuenta aún no existe. No se copian contraseñas legacy ni se conceden roles o permisos.

El formulario explica la vinculación al seleccionar el usuario. No se modificaron las reglas de aprobación ni el aislamiento por sede.

## Aplicación en desarrollo

Se aplicaron `f_private_compensacion_usuario_vincular_auth`, `f_post_tb_compensacion_colaborador` y `f_patch_tb_compensacion_colaborador` en ATK_DESARROLLO, con revocación explícita de acceso directo al helper para PUBLIC, anon y authenticated. Las funciones públicas conservan su autorización existente antes de invocarlo.

Se vinculó exclusivamente `atc_ivonne@atk.com` (usuario 24) con su cuenta Auth existente, única y confirmada. Sin cambios de contraseña, rol, estado o sede. El trigger existente de historial de usuarios conserva el cambio. No se realizó una vinculación masiva.

Sin ALTER TABLE ni DROP ejecutados. Se conservó y amplió la consulta generadora de DROP al final del SQL. El wrapper de guardado de ficha no necesita cambiar: invoca las funciones de alta/edición que ahora validan el vínculo.

## Verificación

- Suite Colaboradores: 45 pruebas aprobadas con `--maxWorkers 1`.
- PostgreSQL real en desarrollo, con ROLLBACK: alta sintética con vinculación automática, edición de ficha de Ivonne con vínculo vacío, preservación de contraseña/rol/sede/estado, idempotencia, correo no confirmado, cuenta inexistente, vínculo previo con identidad distinta y cuenta ocupada por otro usuario. Helper inaccesible directamente desde authenticated y edición no autorizada rechazada.
- Después de vincular dentro de la prueba: Ivonne registra una llamada PENDIENTE; se rechaza su intento de aprobación. Toda esa escritura se revierte al terminar.
- DOM: inicio de sesión real como `atc_ivonne`, navegación a Llamadas, formulario de registro habilitado, cero alertas y cero botones Aprobar. Se dejó esa sesión abierta. No se registraron llamadas persistentes en esta comprobación DOM.
- TypeScript y `npm run build`: correctos. Vite conserva el aviso no bloqueante de tamaño de bundles.

Para repetir la integración: definir `COLABORADORES_TEST_PG` con la ruta local del módulo `pg` y ejecutar `npx vitest run src/features/compensaciones/colaboradores/colaborador-auth-backend.test.ts --maxWorkers 1`. El helper de conexión exige `DATABASE_ENVIRONMENT=development`. La prueba depende de los usuarios de desarrollo 20, 24 y 30, de la ficha 15 y de la matriz operativa vigente.
