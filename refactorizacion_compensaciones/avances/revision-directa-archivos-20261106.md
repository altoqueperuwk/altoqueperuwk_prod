# Plan 74: backend de decisiones directas y archivos de Tarjetas

## Contratos

- `evidenciasService.resolve(id, decision, '', null, tipo === 'POR_UNIDAD' ? 1 : null)` transmite nota nula, nunca un motivo inventado ni un importe. El servidor conserva cálculo, snapshot y topes. Las tarifas porcentuales siguen exigiendo base explícita; las tarifas por tiempo/día requieren revisar su cantidad antes de adoptar una acción directa. Las tarifas vigentes comprobadas de Llamadas/Tarjetas son fijas o por unidad.
- Administración conserva `adminRevisionService.get(id)` seguido de `resolve({id, version: revision.version, action, reason: ''})`. SQL103 conserva comparación de versión, bloqueos de periodo/evento/referencias/operaciones/cajas, revisión independiente y permisos. Solo aprobar/rechazar de Llamadas, Calificaciones, Referidos, Tarjetas, TikTok Live y Propuesta de Innovación admite nota opcional. Observación, anulación y otros conceptos conservan el motivo obligatorio.
- El CHECK del historial también exigía comentario al rechazar. Su evolución está inmediatamente debajo de la creación de `tb_compensacion_evento_revision`, en SQL18. Solo exceptúa rechazo en etapas REVISION/ADMIN_CALIFICACION con la marca auditada `REVISION_DIRECTA_PLAN_74` y `nota_humana_opcional=true`. Una marca ausente o nula no exceptúa nada. Las RPC generan la marca; el historial no concede escritura directa al cliente.
- Propuesta de Innovación aprobada sin implementación comprobada conserva importe cero. La constancia de implementación sigue siendo un flujo separado con evidencia, autor independiente y motivo. No se cambian reglas económicas.
- Calificaciones de cliente siguen siendo automáticas: el contrato de selección de operaciones no se convierte en una aprobación manual. El rechazo administrativo de calificaciones conserva versión y controles; editar/reabrir sigue requiriendo motivo.
- Referidos conserva el resolver especializado que vincula la operación antes de aprobar: DNI, banco, importe declarado, Efectivización pagada al 1% y 168 horas. El resolver genérico no sustituye ese enlace.
- Captación ya permite nota humana vacía y genera una marca explícita de confirmación administrativa en su historial. No se modifican sus RPC: versión/huella, actor/fecha, concepto, elegibilidad y notas independientes permanecen.
- Llamadas no admite `EDITAR` en su contexto vigente. Por tanto, ni `f_patch_tb_compensacion_evento` ni la anulación genérica están autorizadas, incluso para una llamada propia pendiente. Además, el patch genérico solo admite borrador. No habilitar esos botones ni ampliar esa política por la homologación.

## Archivos reales de Tarjetas

`tarjetasEvidenceService.uploadCardEvidence(file)` carga los bytes por Supabase Storage y devuelve `{tipo:'IMAGEN_TARJETA', bucket:'compensaciones-tarjetas-erroneas', path, nombre, mime_type, size}`. JPG/PNG/WEBP, de 1 byte a 5 MB. Ruta propia `auth.uid()/uuid.extension`, sin sobrescritura.

`evidenciasService.registerCardFile(dni,nombre,fecha,notas,clave,attachment,codigo?)` invoca `f_post_compensacion_tarjeta_archivo_trazable`. Verifica objeto existente, propietario, tamaño/MIME contra metadatos de Storage, autor del registro, estado y periodo abierto. Bloquea el objeto mientras lo vincula, impide reutilización entre registros y conserva las verificaciones de DNI/código/vínculo. Un intento bloqueado válido no necesita convertirse en operación pagada.

`getCardEvidenceUrl(path)` crea firma de 15 minutos. La política usa la autorización de consulta del evento y verifica que la evidencia pertenezca al autor de ese evento; conocer una ruta no concede acceso. Antes de vincular, solo el titular con permiso de captura puede leerla. `removeCardEvidence(path)` solo elimina archivos huérfanos propios; una evidencia vinculada conserva su historial. No hay política UPDATE. Las URL HTTPS históricas siguen consultables y válidas como evidencia; no se reutiliza el bucket de TikTok.

## Verificación y aplicación

`node scripts/revision-directa-development.cjs` instala los fragmentos en una transacción y revierte siempre fixtures y decisiones. `--apply` primero verifica y revierte, después confirma únicamente los fragmentos SQL en desarrollo. El helper existente exige `DATABASE_ENVIRONMENT=development`. El fragmento estructural se extrae de SQL18, seguido de SQL103 y SQL104; no ejecutar SQL103 aisladamente sin el CHECK actualizado.

Prueba aprobación/rechazo vacíos de seis conceptos elegibles, auditoría sin nota inventada, versión obsoleta, tarifas/snapshots, propuesta sin implementación a cero, protección de calificaciones automáticas, captura independiente, RLS propia/administrativa/ajena, bloqueo de borrado vinculado, metadatos y no reutilización de archivos. Las filas de `storage.objects` de estas pruebas son fixtures de metadatos revertidos; la carga HTTP de bytes queda cubierta por el contrato de servicio y sus pruebas, no por una prueba integrada del servicio remoto Storage. No se utiliza navegador desde este trabajo.

Pruebas de servicio: `revision-directa.service.test.ts`, `referidos.service.test.ts` y `evidencia-tarifa.test.ts`: 27 casos aprobados.
