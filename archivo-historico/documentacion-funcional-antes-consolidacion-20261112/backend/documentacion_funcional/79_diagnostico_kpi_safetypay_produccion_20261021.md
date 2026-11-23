# Diagnóstico SafetyPay en Interbank — producción, 21/10/2026

Solo lectura: no se modificaron funciones, cierres, operaciones ni frontend; sin compilación ni push. Se guardaron definiciones y contribuciones en `archivo-historico/outputs/safetypay-kpi-prod-20261021/` (no publicar datos indiscriminadamente).

## Consumidor

La empresa SafetyPay de /operaciones/interbank tiene ruta operativa safetypay. `useBancariaSafetyPayKpi` consume `f_get_tb_ruta_operacion_kpi_safetypay`, no el KPI V2 general. Parámetros actuales: caja 23, empresa 14, cuenta 24, cierre NULL (Sin Cierre de Caja).

La llamada productiva reprodujo exactamente la captura: recaudación 557244; ganancias 3172.26; salidas 544883.14; gastos 9188.60; 306 transferencias; pendiente 0. La tabla persistida tb_caja_operativa está en cero.

## Evidencia causal

Último cierre SafetyPay: ID 960, 20/10/2026 22:30:00.215 America/Lima (21/10 03:30 UTC). La apertura vigente de caja coincide con ese instante. No hay registros comerciales nuevos, pagos posteriores ni movimientos de caja posteriores a esa apertura.

Los 306 contribuyentes del KPI corresponden a registros entre el 27/08 y el 12/09/2026. Todos son derivados, tienen id_caja_cierre NO NULL, id_caja_cierre_ingreso NULL y son anteriores a la apertura vigente. Sus sumas explican íntegramente los importes incorrectos; no son operaciones nuevas.

El filtro productivo de la CTE operaciones para cierre NULL es:

```sql
op.id_caja_cierre_ingreso IS NULL
AND (op.id_caja_cierre IS NULL OR COALESCE(op.flag_derivado, false) = true)
```

La excepción de derivados permite que estas filas históricas pasen aunque tengan cierre global/de salida. Además, `caja` no selecciona fecha_apertura y no hay un límite de apertura vigente en esa rama. Todas las métricas comparten ese universo, de ahí que se inflen juntas recaudación, ganancias, salidas, gastos, total_transferencia y empresas_derivadas. No es caché del navegador ni saldo persistido incorrectamente reseteado.

Ejemplo verificado por ID: operación 10509, ingreso registrado el 27/08, derivada a Interbank, pagada, cierre global/salida 214 e ingreso sin ID de cierre. Sigue aportando al KPI vigente por la excepción OR flag_derivado.

## Diferencia con la bandeja

La RPC de bandeja unificada vigente devuelve nueve operaciones pendientes, IDs 70070–70078. Son del 20/10, con ingreso ya incluido en cierre 960 y salida aún sin cierre. Suman depósitos 18610 y transferencias pendientes 18215. No pertenecen a los 306 pagados que infla el KPI.

Es correcto que esas nueve operaciones puedan seguir operables: el ingreso ya fue cerrado pero la transferencia sigue pendiente. No deben volverse a sumar como recaudación nueva ni desaparecer al corregir el KPI. El pendiente de transferencia mostrado en cero también merece corrección por esta separación de piernas financieras.

## Corrección propuesta (estado inicial del diagnóstico)

Modificar únicamente el lector `f_get_tb_ruta_operacion_kpi_safetypay`, en `05.ruta_operacion_y_cajas.sql`, separando universos:

1. Recaudación/gasto de ingreso/ganancia del ciclo de ingreso: respetar cierre de ingreso y apertura vigente, contemplando filas legacy cuyo ID de cierre de ingreso quedó NULL. No permitir que ser derivada reabra un ingreso histórico.
2. Salidas/gasto de salida/transferencias y empresas derivadas: respetar la pierna de salida y su fecha de pago/cierre, sin perder pagos nuevos de ingresos anteriores.
3. Pendientes: incluir operaciones aún transferibles aunque su ingreso esté cerrado; no aplicar un filtro único fecha_registro >= apertura a todas las métricas.
4. Historial: conservar lo cerrado en su periodo/snapshot y validar cierres múltiples/reaperturas. No asignar todo el histórico al cierre 960 ni borrar filas para cuadrar el KPI.

En la captura actual, sin actividad después de la apertura, recaudación/salidas/gastos/ganancia del ciclo nuevo deben ser cero. Las nueve solicitudes arrastradas mantienen pendiente de transferencia por 18215 conforme a las filas leídas; esta regla debe verificarse con el comportamiento previsto del negocio antes de desplegar.

Validar: sin actividad tras cierre; nuevos ingresos; pago posterior de una pendiente con ingreso cerrado; derivación antes/después del cierre; vista histórica y ausencia de doble conteo. No necesita cambiar firma de RPC ni datos financieros para corregir la lectura. El lector específico de SafetyPay no fue una de las seis funciones del release de concurrencia anterior.

## Implementación autorizada y aplicada — 21/10/2026

Se compiló únicamente `public.f_get_tb_ruta_operacion_kpi_safetypay(bigint,bigint,bigint,bigint)` primero en desarrollo y después en producción. No se modificó frontend ni otras funciones, tablas, movimientos o estados. No se ejecutaron DROP FUNCTION ni ALTER TABLE. Se conserva OID, firma, retorno JSON, propietario, permisos y configuración de la función. La consulta generadora de DROP al final del archivo SQL es informativa; no fue ejecutada.

El ingreso actual exige fecha_registro >= fecha_apertura e ingreso sin cierre. La excepción para derivados ya no admite registros anteriores a la apertura. Las salidas requieren fecha_pagado >= fecha_apertura y salida abierta; en derivados se permite el cierre de destino, que no constituye por sí mismo un cierre de SafetyPay. Los pendientes sin cierre global continúan incluidos aunque el ingreso ya tenga cierre. Ganancias conserva su fórmula comercial previa y se atribuye al ciclo del ingreso, sin reabrir ganancias antiguas cuando se paga una pendiente arrastrada.

La rama histórica se conserva sin cambios funcionales (incluido su fallback de fecha existente): se compararon los 50 cierres de SafetyPay de producción antes/después, todos idénticos. Esto verifica ausencia de regresión, no una nueva certificación de posibles solapamientos históricos preexistentes.

Desarrollo: nueve pruebas aisladas con tablas temporales y rollback: ingreso nuevo pendiente, pendiente arrastrada con ingreso cerrado, pago nuevo de ingreso anterior, derivado legacy cerrado, derivado nuevo con cierre de destino, ingreso nuevo pagado, eliminado, retenido y límite exacto de apertura. Todas correctas. El KPI real de desarrollo permaneció idéntico (recaudación 500, salidas 470, gastos 23.60, ganancias 6.40). No hay cierres históricos SafetyPay en desarrollo; esa regresión se verificó con los 50 cierres reales de producción en una transacción consistente.

Resultado productivo verificado al compilar:

| Indicador | Antes | Después |
|---|---:|---:|
| Caja recaudación | 557244.00 | 0.00 |
| Salidas | 544883.14 | 0.00 |
| Gastos operacionales | 9188.60 | 0.00 |
| Ganancias | 3172.26 | 0.00 |
| Pendiente transferencia | 0.00 | 18215.00 |
| Total transferencia | 306 | 0 |

Las empresas derivadas del ciclo actual quedan vacías. Los nueve pendientes siguen registrados y operables; no se eliminó ni recreó ningún registro. No se hicieron pruebas de pago reales ni DOM en producción en esta entrega. Se notificó recarga de schema a PostgREST. Git commit/push no solicitado en esta implementación y no realizado.

Evidencias y restauración de la definición anterior (no ejecutada): `archivo-historico/outputs/safetypay-kpi-release-20261021/{development,production}/` contiene `validation.json`, `deployed.json`, `before.json`, `applied.sql` y `rollback.sql`. Script acotado: `scripts/safetypay-kpi-release.cjs`.
