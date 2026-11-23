# Conciliación Bancaria — alcance del piloto

**Reportes → Conciliación Bancaria** será una opción exclusiva para administración. Ruta propuesta: `/reportes/conciliacion-bancaria`. El primer formato habilitado será SafetyPay y el primer flujo será Efectivización TC pagada y asociada al cierre de ingreso elegido. El resultado es una consulta de conciliación para el operador. El piloto compara en memoria el archivo cargado con las filas autorizadas del cierre.

## Pantalla

1. Mostrar el selector de fecha de cierre en la parte superior, centrado. Habilitar después banco y empresa, siguiendo el estilo de Cierre de Caja.
2. Cargar las operaciones al seleccionar la empresa. Si existen varios cierres, pedir elegir uno mostrando cuenta y hora. Usar el ID de cierre para consultar las filas.
3. Habilitar **Cargar Excel** después de resolver y cargar el cierre. Mostrar archivo, fecha o rango del archivo, filas consideradas y resultado.
4. Mostrar **Operaciones del cierre** con sus importes actuales y la nueva columna **Validación**. En **Operaciones no encontradas**, mostrar filas válidas del archivo sin candidato dentro del cierre e identificar la fila de origen. Mostrar las filas inválidas en el resumen de carga con su motivo.
5. Al cambiar cierre o reemplazar el archivo, invalidar el resultado anterior. Conservar los filtros de código y DNI en la tabla. Los filtros cambian la vista, mientras que la validación cubre todo el cierre.

## Regla del check

| Resultado | Condición |
|---|---|
| Sin validar | Todavía no hay archivo validado para ese cierre. |
| ✓ Recaudación validada | Referencia única en ambas fuentes, DNI coincidente e importe bruto exacto a centavos. |
| Sin coincidencia en el XLS | La operación del cierre carece de referencia correspondiente entre las filas válidas del archivo. |
| Requiere revisión | Existe referencia con diferencia de DNI o monto, más de un candidato, referencia repetida o datos incompletos de la operación. |

El check acredita el cruce de la **recaudación**. La transferencia neta al cliente se muestra como contexto. Para verificar esa salida se necesitaría su propio extracto. Las filas con candidato ambiguo o con diferencias quedan en revisión y pueden mostrar sus posibles coincidencias.

## Caso de aceptación

El XLS de ejemplo contiene 26 filas Pagado del 18/11/2026 y sus referencias son únicas. En el cierre SafetyPay del 19/11/2026 se verificaron dos casos visibles:

| Referencia | Monto del XLS y del cierre | Transferencia que muestra el cierre |
|---|---:|---:|
| 280707 | S/ 1,500.00 | S/ 1,470.00 |
| 286298 | S/ 530.00 | S/ 500.00 |

Ambas deben mostrar ✓ en el piloto con sus respectivos DNI. La clasificación de las 26 filas depende de recuperar el cierre completo en desarrollo. Identificadores, fechas y montos de la muestra vienen de `safetypay-2026-11-18 (6).xls` y de la captura de Cierre de Caja.

## Orden de trabajo

1. [Backend](01-plan-backend.md) define el acceso, la consulta y su verificación.
2. [Frontend](02-plan-frontend.md) define el flujo, la lectura del XLS y la validación.
3. La prueba integral compara el cierre completo y revisa visibilidad y acceso con roles distintos.
