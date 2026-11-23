# Referidos: registro y validación simplificados

Fecha: 7 de octubre de 2026. Alcance: Compensaciones, frontend y backend de desarrollo. Producción no modificada.

Actualización posterior: [bloque 43](43_referidos_efectivizaciones_multiples.md) incorpora múltiples efectivizaciones, exclusiones conservadoras y mes de operación. Las limitaciones de primera operación exclusiva que siguen abajo describen el estado histórico de este bloque, no la implementación actual.

## Pantalla implementada

- Ruta `/compensaciones/referidos`, bandeja específica, no formulario genérico de evidencias.
- Dos indicadores: referidos visibles y comisión validada. Totales calculados en servidor sobre todos los resultados filtrados, antes de paginar.
- Formulario visible: DNI del referido, notas opcionales y **Guardar referido**. No solicita beneficiario, fecha, monto de bono, versión ni guardado como borrador.
- El nombre viene del cliente existente en Operaciones. No se crean clientes ficticios ni se permite escribir un nombre distinto del registro maestro.
- Filtros por nombre/DNI/colaborador, estado y mes; opción Todo el tiempo. Paginación 20/50/100, textos breves y componentes Untitled UI.
- Tabla: referido, DNI, referente/sede, banco, monto efectivizado, comisión validada, estado, fecha y notas. Banco y monto solo se muestran si existe una operación vinculada; no se inventan en pendientes.
- Detalle: primera operación candidata, código, banco, monto y fecha. Validar usa esa operación; Rechazar exige motivo. No existe ingreso manual de comisión ni aprobación automática.
- El detalle se enfoca al abrirlo. No se ofrece autoaprobación ni revisión sin permisos. El backend vuelve a validar el alcance y estado al resolver.

## Contratos backend

SQL `28.compensaciones_referidos_funciones.sql`:

1. `f_post_compensacion_referido(varchar,varchar,uuid)`: nueva RPC simple. Resuelve colaborador desde sesión, cliente por DNI (tipo_documento=1), tipo REFERIDO activo y fecha del servidor. Guarda referido y envía su evento en la misma transacción. UUID con lock por actor, comparación del payload y retorno del registro existente en reintentos.
2. `f_get_compensacion_referido_operacion(bigint)`: nueva consulta autorizada por el evento. Retorna únicamente la primera operación pagada, posterior al registro y con el porcentaje requerido, conforme al resolver existente. No modifica operaciones ni vincula nada durante la consulta.
3. `f_get_tb_compensacion_referido`: expone registrador para evitar autoaprobación en UI; filtros de fecha de referencia en Lima. Conserva alcance, resumen y paginación existentes.
4. `f_post_tb_compensacion_referido_resolver`: acepta `porcentaje_operacion_requerido` y el alias `tasa_operacion_requerida` sembrado por SQL 18. Se mantiene prioridad del primer nombre. No se altera el porcentaje ni la tarifa capturada del evento.

Se conservan referencias y snapshots de la operación, una atribución por cliente y la operación única. La declaración estructurada de registro no es un adjunto ni prueba de una efectivización: para validar se exige una operación pagada existente.

## Diferencias deliberadas y brechas abiertas

La referencia de UX es [auditoría DOM legacy](39_auditoria_dom_legacy_actual.md). Esta entrega **no declara paridad financiera completa**:

- Legacy permite ingresar nombre, banco y monto manualmente. Aquí el cliente debe existir y el banco/monto vienen de Operaciones; se evita repetir información y pagar importes sin origen.
- El motor actual remunera **solo la primera operación elegible posterior al registro**, no cada efectivización del mismo cliente. Se conserva esta regla; `Agregar efect.` del legacy queda pendiente de diseño e implementación contable, sin simularlo con otro referido ni duplicar la comisión.
- Las exclusiones visibles del legacy para pago de tarjeta/tarjetas comerciales no están certificadas por este bloque. El resolver conserva sus criterios existentes de cliente, fecha, estado, porcentaje y primera operación; no se afirma que el porcentaje por sí solo pruebe esas exclusiones.
- No se implementó eliminar referidos validados. La anulación previa a valorización existente permanece en backend, sin borrado físico ni nueva acción UI.
- Los borradores históricos se identifican como **Sin enviar**; este bloque no hace envío masivo ni modifica históricos. Solo las nuevas altas simples se envían automáticamente.
- No se certifican carreras de RPC completas, conciliación real ni aprobación de períodos cerrados en esta suite. Las pruebas de permisos se concentran en el flujo especializado.
- SafetyPay y Todos los registros siguen aplazados por directriz del usuario.

## Verificación

- TypeScript: `npx tsc --noEmit -p tsconfig.app.json`, sin errores; no se ejecutó build.
- Vitest: **81 pruebas aprobadas en 9 archivos** de Evidencias. Las 10 nuevas comprueban alta simple, vínculo obligatorio, validación DNI, reintento con misma clave, operación real sin monto manual, autoaprobación, falta de candidato, rechazo con motivo, totales y respuestas obsoletas.
- PostgreSQL desarrollo: [56 comprobaciones con fixtures revertidos](ejecuciones/referidos-simple-2026-10-07T15-47-35-970Z/resultado.json), incluyendo 25 comprobaciones comunes. Alta/envío atómicos, rollback de alta si falla envío, clave idempotente, cliente duplicado/inexistente, primera operación, tasas incompatibles, operación anterior, autoaprobación, comisión 0.4% = S/ 4 sobre S/ 1,000, doble aprobación, rechazo, snapshots y alcance PROPIO/anon/authenticated.
- Despliegue selectivo inicial en desarrollo, después de probar dentro de una transacción revertida: [51 comprobaciones](ejecuciones/referidos-simple-2026-10-07T15-42-42-849Z/resultado.json). La segunda ejecución amplió pruebas sin redeploy. Solo las cuatro funciones y sus ACL fueron aplicadas; no tablas ni datos de prueba persistentes.
- Regresión Llamadas: [58 comprobaciones](ejecuciones/llamadas-simple-2026-10-07T15-46-09-127Z/resultado.json), fixtures revertidos.
- DOM localhost: carga sin error de RPC y estado vacío correcto. La sesión actual no tiene colaborador activo vinculado, por lo que el formulario queda bloqueado con explicación; no se alteró esa cuenta. Las filas pobladas y acciones se probaron en Vitest/PostgreSQL, **no visualmente en navegador con registros persistentes**.
- Escritorio observado: 1280 × 720; scroll vertical de main 380 px.
- Móvil real del navegador: ancho 390 px y documento 390 px, sin desborde global. Región de tabla 292 px, contenido 1073 px; desplazamiento horizontal por teclado observado de 40 px (máximo 781). Scroll vertical de main observado de 811.2 px. Se restauró el tamaño del navegador al finalizar. No sustituye una prueba en teléfono físico.
- Capturas: [superior](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-2026-10-07/referidos-top.jpg), [inferior](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-2026-10-07/referidos-bottom.jpg), [móvil superior](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-2026-10-07/referidos-mobile-top.jpg), [móvil inferior](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-2026-10-07/referidos-mobile-bottom.jpg), [scroll de tabla móvil](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-2026-10-07/referidos-mobile-scroll.jpg).

## Migración y reversión

1. Respaldar definiciones y ACL de las cuatro funciones de SQL 28. El runner de desarrollo guarda `baseline.json`; la segunda ejecución incluye ACL. No contiene credenciales.
2. Con dependencias 18/20/27 ya migradas, actualizar consulta y resolver y crear las dos RPC simples. Revocar PUBLIC/anon y conceder authenticated únicamente a las RPC públicas. Recargar esquema PostgREST.
3. Publicar frontend después del backend. Comprobar vínculo usuario-colaborador activo y permisos EVIDENCIAS. No vincular automáticamente al administrador ni otorgar permisos globales como solución a un bloqueo de registro.
4. No ejecutar por defecto los DROP: la consulta final genera sentencias para revisar firmas, no las ejecuta. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado en este bloque.
5. Reversión: restaurar definiciones/ACL respaldadas y frontend anterior; para retirar nuevas RPC revisar primero dependencias y consumidores. No borrar referidos ni snapshots para revertir UI.
