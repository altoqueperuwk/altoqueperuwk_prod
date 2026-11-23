# Referidos: múltiples efectivizaciones

Fecha: 7 de octubre de 2026. Continuación de [42](42_referidos_registro_y_validacion.md). Aplicación exclusivamente en desarrollo, sin acciones sobre producción.

## Flujo para el usuario

1. Registrar referido con DNI de cliente existente y notas opcionales.
2. El revisor valida su primera operación elegible. Se conserva el evento y la tarifa capturada al registrar el referido.
3. Abrir el detalle del referido validado. La siguiente operación elegible disponible aparece con banco, monto y fecha de Operaciones.
4. Pulsar **Agregar efectivización**. Se crea y envía una solicitud pendiente, no una comisión aprobada.
5. Otra persona con permiso valida o rechaza la operación desde **Efectivizaciones**. Rechazar exige motivo y no revierte el referido ni las comisiones anteriores.

La tabla principal muestra montos acumulados, comisión validada acumulada, número de operaciones validadas y pendientes. Si hay más de un banco muestra **Varios**. El historial tiene paginación 20/50/100. El botón agrega la siguiente operación disponible; no pide un identificador interno ni monto manual.

## Criterios e inferencias

- Se admite una atribución de cliente a referente; cada operación puede pagar una sola comisión. Cada efectivización adicional tiene un evento independiente y su propio estado, tarifa, revisión y período.
- Solo operaciones del mismo cliente, pagadas, con monto positivo, posteriores al registro del referido y comisión de servicio **1%**, sin comisión extra.
- Criterio conservador de equivalencia: `tipo_servicio` debe ser EFECTIVIZACION/EFECTIVIZACIÓN. Pago Deuda, pago de tarjeta identificado por nombre de servicio, POS/Link Pago, tarjetas comerciales identificadas y tipos desconocidos quedan fuera. También se excluyen operaciones derivadas/hijas para no pagar el mismo movimiento financiero otra vez.
- La equivalencia **POS/Link Pago → exclusión comercial** es una inferencia de migración, no una regla probada dentro del código del legacy. No se habilitan esos canales por el solo hecho de tener tasa 1%. Si el negocio espera alguna excepción deberá revisarse en aceptación.
- Tanto la primera validación nueva como las adicionales se imputan al mes de la operación en Lima. En la primera se ajustan fecha/período del evento pendiente, conservando la fecha de referencia del referido y su tarifa. **No se reimputan eventos históricos aprobados/liquidados**, ni se mueve un pendiente desde un mes cerrado.
- Las adicionales capturan su propia tarifa al registrarse. Cambiar Configuración después no altera esa comisión pendiente. No se reutiliza un importe mutable del primer evento.
- No se modifica monto, banco, fecha ni estado de la operación financiera original.
- Una operación registrada como adicional no vuelve a ofrecerse después de rechazarla. No se implementó reenvío/corrección de rechazadas ni borrado de comisiones aprobadas; se conserva trazabilidad.
- El filtro Mes de la bandeja principal sigue filtrando **fecha de referencia**; su comisión es acumulada. Para importes de un mes de pago usar Sueldos/Reportes, no interpretar ese indicador como una conciliación mensual.

## Backend y trazabilidad

### SQL 18 — estructura

Debajo de la creación de `tb_compensacion_referido_operacion` se agrega `id_evento bigint` con FK a `tb_compensacion_evento` e índice único parcial por evento. Sigue vigente la unicidad de `id_operacion`.

Backfill conservador: solo se vincula al evento original cuando el referido tiene exactamente una operación y ese evento no está vinculado a otra. No se adivinan asociaciones múltiples. La columna permanece nullable para compatibilidad; las nuevas aprobaciones siempre la completan. La validación integral detecta registros sin evento o inconsistentes.

### SQL 28 — operaciones y consultas

- Helpers privados `f_private_compensacion_referido_elegible`, `f_private_compensacion_referido_validar`, `f_private_compensacion_referido_confirmar`: elegibilidad compartida, base exactamente igual al monto real, cantidad 1, referente/tipo/fecha/período consistentes, vínculo y snapshot atómicos. Revocados para PUBLIC, anon y authenticated.
- `f_post_tb_compensacion_referido_resolver`: primera validación con orden de locks período(s) → evento → referido → operación; cambia fecha/período solo del pendiente y protege el período original cerrado.
- `f_get_compensacion_referido_operacion`: siguiente candidato no consumido ni previamente registrado. Sirve para la primera operación y para agregar adicionales.
- `f_post_compensacion_referido_efectivizacion`: alta/envío atómico de adicional, alcance REGISTRAR, clave determinística por referido/operación, exclusión transaccional por operación y verificación de mes cerrado.
- `f_post_compensacion_referido_efectivizacion_resolver`: revisión sin base manual en el contrato frontend; toma el monto real y delega al resolver protegido.
- `f_get_compensacion_referido_efectivizaciones`: historial autorizado, estados/importe/mes y paginación en servidor.
- `f_get_tb_compensacion_referido`: acumulado por snapshots de eventos aprobados/liquidados y conteo de adicionales pendientes, antes de paginar.

### SQL 27 — resolución común

`f_post_tb_compensacion_evento_resolver` ejecuta los helpers de Referidos. Así, usar la RPC genérica desde otra pantalla no omite la operación, no permite una base inventada y no deja una aprobación sin su snapshot. El rechazo del evento original sincroniza el referido; el rechazo de una adicional solo afecta esa solicitud.

### SQL 34 — validación integral

`f_private_compensacion_validacion_hallazgos` valida el snapshot del evento inicial por separado y cada operación contra su evento. Varias efectivizaciones válidas ya no se marcan como si el referido debiera tener exactamente una operación total.

Sueldos no requiere sumar manualmente el total acumulado del referido: SQL 30 ya consume cada evento aprobado por su período y clave `EVENTO:<id>`. Así no se agrega el acumulado otra vez ni se reescribe una liquidación anterior.

## Verificación realizada

- [88 comprobaciones PostgreSQL](ejecuciones/referidos-simple-2026-10-07T16-13-17-360Z/resultado.json): 25 comunes y 63 del flujo. Ejecución y despliegue selectivo en desarrollo; todos los fixtures revertidos antes del COMMIT de funciones/estructura.
- Tres operaciones de S/ 1,000, S/ 2,000 y S/ 3,000 producen S/ 4 + S/ 8 + S/ 12 = **S/ 24**. Cada una conserva un evento y snapshot independiente.
- Primera operación ocurrida en otro mes: se imputa a febrero de 2027 y conserva 0.4% capturado. Adicional de febrero: se encuentra su línea EVENTO en simulación de Sueldos de ese mes; no constituye cierre/pago real.
- Reintento de alta adicional devuelve el mismo evento. Doble aprobación, autoaprobación, base manual, ausencia de operación, operación anterior/otra tasa, tipos excluidos, extras, derivadas, hijas y registro en mes cerrado quedan bloqueados.
- Cambiar regla a 9% después de registrar una adicional no altera sus S/ 8 capturados. Rechazar una adicional no cambia VALIDADO del referido ni crea comisión.
- Historial paginado, alcance PROPIO, anonymous denegado y validación integral sin falsos positivos por múltiples operaciones.
- [Regresión Calificaciones: 55 comprobaciones](ejecuciones/calificaciones-legacy-2026-10-07T16-14-04-234Z/resultado.json), fixtures revertidos, sin aplicar sus definiciones antiguas.
- Frontend: **87 pruebas en 10 archivos** de Evidencias aprobadas. Incluye tabla real poblada de historial en Testing Library, paginación, alta adicional, revisión sin base y bloqueo de autoaprobación.
- `npx tsc --noEmit -p tsconfig.app.json`: sin errores. No se ejecutó `npm run build`.
- DOM localhost 1280 × 720: carga correcta, nuevos contadores/columna y scroll vertical hasta el footer. [Captura superior](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-multiples-2026-10-07/referidos-top.jpg), [inferior](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-multiples-2026-10-07/referidos-bottom.jpg).
- Durante la transacción de prueba estructural se observó un lock timeout de lectura en desarrollo; tras completar la migración, Actualizar recuperó la consulta sin error. El runner evita repetir ALTER no-op cuando columna/índice ya existen. Planificar el DDL productivo en una ventana controlada.

## Límites de esta entrega

No certifica carreras simultáneas completas de estas nuevas RPC, cierre/reporte integral nuevo ni conciliación con legacy real. La sesión del navegador sigue sin colaborador vinculado y sin referidos persistentes visibles: el DOM de historial poblado y su aprobación real en navegador sigue pendiente. Las filas pobladas se verificaron en componentes y PostgreSQL con rollback, no se presenta esa prueba como aceptación visual. El móvil del bloque 42 cubre bandeja previa, no el historial adicional nuevo.

SafetyPay, formulario externo de Calificaciones y Todos los registros permanecen fuera de este bloque.

## Orden de migración a producción

1. Respaldar definiciones/ACL, columna/índice y asociaciones actuales. Auditar referidos que ya tengan múltiples operaciones sin evento; no ejecutar un backfill que adivine vínculos.
2. En **una transacción**: evolución de tabla en SQL 18 → helpers y RPC SQL 28 → resolver común SQL 27 → hallazgos SQL 34 → ACL (helpers privados sin acceso directo; RPC públicas solo authenticated).
3. Recargar PostgREST después del COMMIT; frontend después del backend. No ejecutar los DROP sugeridos automáticamente: la consulta final solo genera sentencias de revisión de firmas.
4. Validar permisos, asociación usuario-colaborador, catálogo de tipos/rutas y operación pagada elegible; probar aprobación por una persona distinta del registrador.
5. Reversión: conservar snapshots/eventos aprobados. Restaurar código/ACL solo después de conciliar las adicionales ya registradas. **No eliminar columna, operaciones ni eventos** como reversión rápida. `baseline.json` registra definiciones/ACL previas a cada ejecución; el respaldo anterior al último despliegue no equivale necesariamente al sistema previo al bloque completo.
