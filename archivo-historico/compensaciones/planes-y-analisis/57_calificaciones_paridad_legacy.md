# Calificaciones: paridad visual y administración

## Implementación (09/10/2026)

- Cuatro KPI compactos: visibles, pendientes, aprobadas y ganancia aprobada.
- Gráficos de torta con leyendas accesibles: ranking de aprobadas y distribución de estrellas. Usan el resultado completo filtrado, no la página de la tabla. Ranking muestra los diez primeros y agrupa el resto como Otros asesores.
- Tabla con acciones dentro de Estado, texto multilínea y sin columna adicional de acciones.
- Pendientes: Editar, Aprobar, Rechazar. Aprobadas: Editar, Rechazar, Volver pendiente. Rechazadas: Editar, Volver pendiente.
- Edición compacta con estrellas, DNI de cliente, comentario y motivo para auditoría; no cambia asesor ni sede.
- Filtro Todo tiempo además del mes seleccionado.

## Seguridad y datos

RPC nuevo exclusivo del administrador, verificación en servidor y control optimista por fecha de actualización, además de bloqueo transaccional del evento. No habilita permisos a asesores o jefaturas.

Al editar, rechazar o devolver a pendiente se retira el importe aprobado. Se conserva el snapshot de tarifa/validez de registro para que la siguiente aprobación no use reglas actuales diferentes. Historial incluye actor, motivo, evento anterior completo y datos nuevos.

Se bloquean eventos liquidados/anulados/borradores, periodos aprobados o cerrados y registros incluidos en liquidaciones vigentes. Se mantiene la prohibición de resolver el registro propio. No se modificaron tablas ni se desplegó a producción.

Aplicados en ATK_DESARROLLO: consulta `f_get_compensacion_calificaciones` (archivo 27) y RPC `f_patch_compensacion_calificacion_administrar` (archivo 36). Recarga del esquema PostgREST realizada.

## Verificación

- Suite frontend: acciones administrativas, bandeja, formulario público, seguridad Edge y llamadas: 55 pruebas aprobadas.
- TypeScript: `npx tsc -p tsconfig.app.json --noEmit`, sin errores.
- PostgreSQL: suite transaccional nueva con ROLLBACK; edición de aprobada, rechazo, reapertura, historial, snapshot original, versión obsoleta, estrellas/DNI/motivo inválidos, usuario sin permiso, registro propio, estado liquidado, periodo cerrado, liquidación vigente y acceso anon.
- DOM en sesión de administrador: edición precargada, guardado sin modificar los valores de la muestra, aprobación y gráfico/KPI con S/2 de la tarifa registrada, rechazo con ganancia retirada, reapertura a pendiente y filtro Todo tiempo.
- Solo se ejercitaron cambios DOM sobre evento sintético QA 265. Estado final PENDIENTE, importe NULL, datos originales conservados y revisiones persistentes de prueba. No se modificó la otra respuesta de cliente.
- Medición DOM a ancho de ventana 845 px: página 845 px y tabla 746 px sin desbordamiento horizontal.

El ranking vacío al terminar es correcto: no se dejaron aprobaciones artificiales para llenar métricas. No se cambiaron requisitos de validez ni tarifas reales.
