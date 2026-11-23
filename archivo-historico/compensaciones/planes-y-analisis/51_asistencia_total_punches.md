# Asistencia: exportación Total Punches del huellero

8/10/2026. Implementación frontend sobre el importador existente, sin modificaciones SQL ni despliegues en producción. El Excel original no se modifica ni se copia al repositorio.

## Lectura por columnas y DNI

Se reconoce la cabecera debajo del título y se localizan columnas por nombre, independientemente del orden. `Person ID` es documento/DNI, no nombre ni código alternativo. `Person Name` solo conserva el nombre de origen: no vincula ni crea colaboradores. `Department` y `Weekday` quedan como evidencia, no trasladan de sede ni reemplazan la fecha de `Date`.

`Punch Records` se separa en marcaciones individuales conservando todas las horas y su orden. También admite una hora como valor de tiempo Excel, comas, punto y coma o saltos de línea. Se compara la cantidad con `No. of Punch(s)` cuando está informada. Cantidades inconsistentes, fechas inválidas y horas ilegibles bloquean el procesamiento antes de registrar una carga. No se sustituye una hora ilegible por medianoche.

Fechas/horas se envían en ISO con offset Lima `-05:00`. Cada detalle tiene `numero_fila` único, necesario por la restricción existente `(id_carga, numero_fila)`. La fila física del Excel y el índice dentro de Punch Records se conservan en `datos_origen.fila_excel` / `indice_marcacion`. Los errores del modal muestran la fila Excel correspondiente. Los números de documento conservan ceros presentes como texto, sin completar identificadores cortos con ceros inventados.

Todas las marcaciones de este formato llegan como DESCONOCIDA: el archivo no informa tipo. La consolidación existente usa primera/última cuando hay varias; una marcación sola queda pendiente, sin asignarle entrada o salida por su hora. Las horas repetidas se conservan para validación de duplicados por el servidor. No se descarta la tercera marcación ni se interpreta automáticamente como refrigerio.

El modal informa filas de origen y marcaciones leídas. El contador de validación se llama Marcaciones, no Filas. Se mantiene el flujo registrar → validar → confirmar. No se confirma automáticamente ni se ejecutan pagos.

## Archivo aportado y situación de desarrollo

Archivo `Total Punches(20260901-20260922).xlsx`, hoja `Total Punches`, cabecera en fila 2, datos A3:G25. Son 23 filas, 47 marcaciones y dos documentos, con fechas del 1 al 22 de septiembre de 2026. Incluye dos filas de una sola marcación, tiempos almacenados como valor Excel y horas repetidas. Se verificó lectura completa, sin editar el archivo.

Consulta de solo lectura: los DNI `45862986` y `60733076` no tienen ficha en desarrollo. La lectura está implementada, pero para confirmar este archivo se necesitan ambas fichas y asignaciones vigentes en septiembre. No se crean colaboradores por nombre ni se cambian fechas de ingreso para sortear esta condición. La carga anterior de ocho colaboradores corresponde a otras identidades y fechas de prueba de octubre.

## Pruebas

26 pruebas aprobadas: parser (incluyendo el archivo original), contrato del servicio, etiquetas de carga e integración PostgreSQL. TypeScript sin errores. No se ejecutó build.

Cobertura nueva: columnas reordenadas, títulos previos a cabecera, tres horas, hora aislada, tiempo Excel numérico, ceros iniciales, identificadores cortos, horas repetidas, conteo inconsistente y hora inválida. Se preservan formatos anteriores de fecha/hora combinada y columnas separadas.

`asistencia-huellero-backend.test.ts` solo se ejecuta con `ASISTENCIA_HUELLERO_SAMPLE` y `ASISTENCIA_TEST_PG`. Usa el guard de desarrollo existente y una transacción: valida las 47 marcaciones originales con las RPC públicas y comprueba enlace por DNI con dos marcaciones sintéticas de un colaborador existente a fecha vigente. Conserva trazabilidad de fila y revierte cargas/marcaciones al terminar. No confirma jornadas. En CI normal, se omite la prueba con archivo privado/DB y se ejecutan las pruebas sintéticas de parser.

Comando local de verificación: Vitest con ambos parámetros apuntando al archivo aportado y al módulo pg disponible en el entorno. No guardar credenciales ni el archivo privado en fixtures versionados.
