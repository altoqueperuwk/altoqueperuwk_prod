# Calificaciones públicas por enlace y QR

## Flujo y decisiones

El cliente abre `/calificar/:token`, recibe el nombre del asesor y sede actuales, elige 1–5 estrellas, DNI según política y comentario. No necesita Auth. Un enlace no demuestra una atención real: es reutilizable por varios clientes, no una invitación por operación. Los enlaces duran un año y generar otro revoca el anterior. No hay URL basada en IDs predecibles.

La opción **Atención al Cliente → Mi enlace y QR** (`/atencion/mi-enlace-qr`) crea automáticamente el enlace propio al primer acceso y permite recuperarlo, copiarlo, descargar su QR y regenerarlo con confirmación. No requiere intervención del jefe ni `EVIDENCIAS/REGISTRAR`: la autorización se determina en servidor mediante Auth, usuario y colaborador activos, y la última asignación vigente al cargo `ATENCION_CLIENTE`. El RPC no acepta IDs de otro asesor. El menú consulta elegibilidad sin crear enlaces; abrir la pantalla sí obtiene o crea el propio. El administrador conserva la bandeja de revisión, sin selector de generación para terceros.

Para recuperar el mismo enlace entre sesiones se agregó `token_value` a la tabla privada de enlaces, además de su SHA-256 y una validación de consistencia. Ni anon ni authenticated tienen lectura directa: solamente el RPC propio devuelve el token del asesor autenticado. Los enlaces previos que solo conservaban hash se reemplazan una única vez al abrir esta opción; no se revocan globalmente al aplicar SQL. Regenerar o alcanzar la vigencia de un año reemplaza el enlace. Descargar o copiar no lo cambia. El bloqueo por colaborador serializa la obtención inicial y la regeneración.

Crear el enlace propio no modifica ni exige una tarifa: la recepción sigue requiriendo configuración vigente antes de insertar la calificación. No se copió S/ 2.00 de la captura a configuraciones reales. Los RPC administrativos anteriores se mantienen por compatibilidad con sus permisos existentes, pero ya no se exponen en la bandeja.

## Seguridad y trazabilidad

- Tablas nuevas con RLS y sin permisos directos para anon/authenticated.
- Solo service_role ejecuta los dos RPC de recepción pública. No se expone esa clave en Vite.
- La Edge Function acepta solicitudes sin JWT únicamente para este flujo. Verifica origen exacto, payload acotado, CAPTCHA servidor/hostname/action y deja de aceptar envíos si falta configuración.
- Las respuestas se guardan como eventos `CALIFICACION_PRESENCIAL`, fuente `CLIENTE`, estado `PENDIENTE`, sin importe aprobado, con captura de tarifa vigente. La aprobación utiliza el resolver existente; solo 4/5 estrellas y los campos requeridos son elegibles para bono.
- `id_usuario_registra` mantiene el usuario vinculado al asesor como custodio técnico del evento (restricción existente NOT NULL). **No representa una sesión del cliente**. `datos.autor_externo`, `datos.origen`, `datos.id_enlace` y `datos.id_usuario_genera_enlace` identifican el origen y generador reales. La UI muestra “Cliente · formulario público”. Se mantiene la prohibición de autorresolver al custodio; el administrador que generó un enlace para otro asesor sí puede revisarlo.
- Fecha, sede, asesor, tarifa y estado se determinan en servidor, no desde el payload público.
- Mismo enlace + clave UUID + mismo contenido devuelve recepción exitosa sin duplicar; diferente contenido con la misma clave se rechaza. Un bloqueo por enlace serializa envíos/revocación y un límite persistente de 60 respuestas por hora por enlace contiene abuso. No se implementó límite por IP ni prueba de identidad del DNI. Añadir un rate limit perimetral antes de una campaña de alto tráfico.
- Se conservan también las respuestas de 1–3 estrellas. No se autorizan bonos ni cambios de reglas desde el formulario.
- Consultar el formulario público o la elegibilidad del menú no crea datos. Abrir Mi enlace y QR crea el enlace propio si falta, expiró o aún era irrecuperable. Los errores públicos no incluyen detalles SQL. No se consultó ni modificó el legacy de producción.

## Despliegue pendiente para completar la prueba desde celular

1. Aplicar `backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql` después de 27. Se aplicó únicamente a la conexión marcada `DATABASE_ENVIRONMENT=development`. El helper `scripts/calificaciones-publicas-deploy.cjs <ruta-al-modulo-pg>` no genera enlaces ni respuestas.
2. Crear un widget Turnstile para los hostnames de prueba autorizados. Configurar en frontend `VITE_TURNSTILE_SITE_KEY` y `VITE_CALIFICACIONES_PUBLIC_ORIGIN=https://<dominio-publico-de-pruebas>`; reiniciar Vite si cambian variables.
3. Configurar secretos de la Edge Function en Supabase (no en archivos versionados):
   - `TURNSTILE_SECRET_KEY`: clave privada del widget.
   - `TURNSTILE_ALLOWED_HOSTNAMES`: nombres sin protocolo, separados por coma, por ejemplo `localhost,pruebas.example.com`.
   - `CALIFICACIONES_ALLOWED_ORIGINS`: orígenes exactos separados por coma, por ejemplo `http://localhost:5173,https://pruebas.example.com`.
   - `SUPABASE_URL` y `SUPABASE_SERVICE_ROLE_KEY`: variables del servidor Supabase, nunca `VITE_*`.
4. Desplegar `supabase/functions/calificacion-publica` con el proyecto **de desarrollo** seleccionado. `supabase/config.toml` desactiva `verify_jwt` exclusivamente para esta función. Ejemplo CLI: `supabase functions deploy calificacion-publica --project-ref <ref-desarrollo>`.
5. Publicar frontend de pruebas con rewrite SPA para `/calificar/*`. No compartir localhost con clientes: desde un celular apunta al propio teléfono.
6. Configurar la tarifa del concepto en el plan del asesor y abrir Mi enlace y QR como asesor. Probar móvil/incógnito, CAPTCHA, envío, consulta en bandeja, rechazo y aprobación con administrador.

Actualización 09/10/2026: CLI vinculado a `ATK_DESARROLLO` (`ouehhtlrcvcixurgonrb`) y Edge Function `calificacion-publica` desplegada. Se configuraron `CALIFICACIONES_ALLOWED_ORIGINS=http://localhost:5173` y `TURNSTILE_ALLOWED_HOSTNAMES=localhost`. Verificación remota: OPTIONS devuelve 204 con el origen local y POST de contexto devuelve 200, asesor/sede/política, sin JWT y sin insertar respuestas. No se modificó producción. Faltan las claves pública/privada del widget Turnstile y el dominio público. El formulario permanece bloqueado cuando falta CAPTCHA, y no hay modo de bypass en desarrollo.

## Verificación reproducible

- `npx vitest run src/features/compensaciones/evidencias/calificacion-publica.test.tsx src/features/compensaciones/evidencias/calificacion-edge.test.ts src/features/compensaciones/evidencias/calificaciones-page.test.tsx`
- Definir `CALIFICACIONES_TEST_PG` con la ruta de `pg` y ejecutar `calificacion-publica-backend.test.ts`. Usa los colaboradores existentes, configuración de tarifa sintética y todos los cambios bajo ROLLBACK, incluyendo aprobación y negativas de permisos.
- `npx tsc -p tsconfig.app.json --noEmit`
- `npx deno check --config supabase/deno.json supabase/functions/calificacion-publica/index.ts`

Las pruebas de Edge inyectan la respuesta de Turnstile, no resuelven ni eluden un CAPTCHA real. Las pruebas de recepción y aprobación PostgreSQL sí ejecutan las funciones reales. La prueba de navegador completa desde QR sigue pendiente de la configuración/despliegue externo.

Resultado actualizado: 36 pruebas dirigidas de UI/Edge/bandeja y 2 integraciones PostgreSQL aprobadas; TypeScript sin errores (Deno check sin errores en la versión anterior; no se modificó Edge en este ajuste). El DOM real con Nicolle confirma menú personal, creación automática, enlace estable tras recargar, cancelación y regeneración, renderizado QR y confirmaciones de copia. Se conservó el enlace regenerado en desarrollo; no se crearon respuestas ni bonos. La descarga real no quedó certificada en el navegador integrado. Detalle en 56.

La suite amplia de Evidencias reportó anteriormente 118 aprobadas, 1 omitida y 1 fallo en `referido-historial.test.tsx` (la fila anterior continúa durante la transición de paginación); se reprodujo de forma aislada, no se modificó Referidos en este trabajo.

Referencias: https://supabase.com/docs/guides/functions/auth y https://developers.cloudflare.com/turnstile/get-started/server-side-validation/.
