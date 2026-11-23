# Referidos: conciliación ficticia y QA

Actualización posterior: los pendientes de concurrencia, cierre global y DOM autenticado poblado se verifican con alcance acotado en el [bloque 45](45_referidos_concurrencia_cierre_dom.md). Este documento conserva la evidencia histórica de su ejecución.

Fecha: 7 de octubre de 2026. Continuación del [bloque 43](43_referidos_efectivizaciones_multiples.md). Solo desarrollo; producción no fue abierta ni modificada.

## Resultado funcional

- Cambiar de referido limpia la operación, el motivo y el error anteriores mientras se carga el nuevo candidato. No permite validar con datos del cliente anterior.
- El usuario sin permisos de revisión ve «Esperando revisión», en lugar de una celda vacía. Se mantiene el bloqueo de autoaprobación.
- Una efectivización rechazada/anulada sin importe muestra «—», no una comisión «Pendiente».
- Rechazar requiere motivo. Los clics repetidos durante una solicitud generan una sola llamada. Un error permite reintentar y no anuncia un éxito falso.

## Conciliación en PostgreSQL

El runner `scripts/referidos-simple.cjs` amplía los fixtures del bloque 43. Todas las cuentas, permisos y datos de prueba se revierten, incluso el cálculo/aprobación ficticios. La publicación selectiva de funciones ocurre solo después del ROLLBACK de pruebas y únicamente con `--apply`.

[Ejecución aplicada](ejecuciones/referidos-simple-2026-10-07T16-28-57-365Z/resultado.json): **101 comprobaciones** (25 comunes + 76 de Referidos/integración), fixtures revertidos, `applied: true` en desarrollo.

Caso: el referido acumula S/ 24 entre meses, pero solo una operación de S/ 3,000 pertenece a febrero de 2027: **S/ 12** al 0.4%.

1. Se completa asistencia ficticia y se calcula la liquidación mediante RPC real.
2. Recalcular reemplaza la anterior: no duplica la comisión ni los eventos.
3. El detalle vigente contiene exactamente un evento de Referidos de febrero por S/ 12.
4. La misma persona que calcula no puede aprobar. Otra persona autorizada sí puede.
5. Reporte financiero: una liquidación vigente y S/ 12 de comisiones; el cálculo reemplazado no suma.
6. Reporte por conceptos: una línea COMISION_REFERIDO por S/ 12.
7. Prevalidación de cierre: S/ 12 de comisiones. **No equivale a ejecutar un cierre global**: febrero puede contener asignaciones existentes fuera del fixture.
8. Cambiar el importe aprobado del evento después del cálculo sigue bloqueando la aprobación por desactualización.

## Corrección SQL 31: precisión de la firma

La integración detectó que una tarifa prorrateada `1200 / 28` se guardaba como `42.857143` (seis decimales), mientras la simulación conservaba más decimales. Aunque el cálculo no cambiaba, la comparación JSON marcaba la liquidación como desactualizada.

`f_private_compensacion_liquidacion_decidir` ahora convierte la firma simulada a la precisión existente de `tb_compensacion_liquidacion_detalle`: base/cantidad `numeric(16,4)`, tarifa `numeric(16,6)` e importe `numeric(14,2)`. No redondea indiscriminadamente la firma ni omite comparar conceptos, reglas o importes. La regresión prueba que un cambio real de S/ 12 a S/ 13 sigue bloqueado.

Sin ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados. Se conserva al final de SQL 31 la consulta generadora de DROP para revisión de firmas.

## Frontend y DOM

- **96 pruebas de Evidencias, 10 archivos**, aprobadas. Incluyen DataTable real poblado, paginación de servidor, errores, permisos, motivo obligatorio, bloqueo de doble envío, reintento y limpieza al cambiar de referido.
- `npx tsc --noEmit -p tsconfig.app.json`: correcto. Sin `npm run build`.
- Vite ya estaba disponible en localhost:5173; no se inició otra instancia.
- [Arnés móvil](../archivo-historico/refactorizacion_compensaciones/preview/referidos-movil.html): iframe de **390 × 844 px**, historial ficticio de 23 operaciones, scroll horizontal y vertical, segunda página, rechazo con motivo y aprobación únicamente en memoria.
- Se verificó que el scroll queda dentro de la tabla, sin ampliar el documento. Las columnas y las acciones de revisión son componentes reales; **la tabla/paginación del arnés son simplificadas**, no se presenta como recorrido integrado autenticado. DataTable real se verifica por separado en las pruebas de componentes.
- Los botones del arnés llaman un resolver en memoria; nunca la RPC de revisión. No persiste eventos ni comisiones ni suplanta la sesión del usuario.
- [Formulario de rechazo móvil](../archivo-historico/refactorizacion_compensaciones/capturas/referidos-integral-2026-10-07/movil-rechazo.jpg). Las capturas documentan el arnés, no producción.

## Migración y pendientes explícitos

Después del backend del bloque 43, publicar la función privada corregida de SQL 31 y conservar su ACL privada. Recargar PostgREST tras COMMIT. Publicar los ajustes frontend de Referidos. No ejecutar los DROP generados ni borrar snapshots.

Siguen pendientes: carreras simultáneas completas de las nuevas RPC de Referidos, cierre global y reporte desde snapshot cerrado, recorrido autenticado con historial poblado y prueba en teléfono físico. La vista aislada no sustituye esas verificaciones. Las exclusiones POS/Link Pago siguen siendo inferencias sujetas a aceptación, no reglas confirmadas del legacy.

SafetyPay y Todos los registros siguen aplazados. Este bloque no declara terminado todo Compensaciones.
