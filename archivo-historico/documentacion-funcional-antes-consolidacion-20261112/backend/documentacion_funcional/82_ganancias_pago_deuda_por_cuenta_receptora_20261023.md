# Ganancias: comisión de pago de deuda por cuenta receptora

Fecha: 23/10/2026. Validado y compilado primero en desarrollo y después en producción con autorización. Sin commit/push en esta entrega.

## Problema confirmado

Habita Express–BBVA (empresa 11, cuenta 37, caja 36) mostraba S/23,971.98. El cálculo genérico aplicaba depósito − transferencia − gastos a solicitudes padre de Pago Deuda; al ser nula su transferencia, los capitales S/5,716 y S/9,702 entraban completos como ganancias. Los hijos bancarios aportaban −S/0.70. Además se omitían comisiones de otros bancos solicitados, aunque se hubieran recibido en esa misma caja.

Las 14 solicitudes del 23/10 sumaban S/2,351.90 de comisión: S/2,211.50 pagados y S/140.40 procesados. Los movimientos efectivamente recibidos se distribuían en Habita–BBVA S/924.87, Abitex–BBVA S/1,239.39 y Habita–BCP S/47.24. El banco solicitado y la etiqueta BBVA/Plin no identifican por sí solos a la empresa receptora.

## Alcance implementado

Archivo `backend/backend_implementacion/05.ruta_operacion_y_cajas.sql`:

- `f_get_tb_ruta_operacion_kpi_operaciones_v2`: excluye el servicio Pago Deuda de la fórmula de ganancia por diferencia de principal. Agrega una sola lectura por caja del movimiento `PAGO_DEUDA_COMISION`, tipo INGRESO, ID estado 4 y nombre Pagado, sin cierre y con fecha de registro desde la apertura vigente. Toma `monto_ganancia` del movimiento real, atribuyéndolo por `id_caja`; no filtra por la ruta del banco solicitado.
- `f_get_tb_ruta_operacion_ganancias_efectivizacion_v2`: agrega la misma comisión recibida en el contexto actual para que el lector especial que usa el frontend de Scotiabank y BanBif no reemplace el total por uno sin pago de deuda. Conserva las reglas especiales previas de efectivización y deja idéntica la rama `p_historico=true`.

La comisión incorporada es la ganancia registrada en el movimiento, no el principal ni una nueva estimación por porcentaje. No se vuelve a descontar el gasto bancario desde esta comisión: el resto del tratamiento y presentación de gastos permanece intacto. No se modifica la función de sincronización ni se generan nuevos movimientos.

Cobertura del KPI bancario vigente: BCP, BBVA, Interbank, Scotiabank y BanBif, tanto total de ruta como empresa/cuenta. SafetyPay conserva su lector especializado, separado de este cambio. No hay cambios de frontend ni firmas de request/response.

## Periodos e históricos

No se cambió la regla temporal de efectivización. Su ganancia sigue atribuida por registro desde la apertura vigente; no se transforma el KPI en un filtro por fecha de depósito del datatable.

En Habita–BBVA el KPI corregido es S/9,479.55 = S/8,554.68 de efectivización del ciclo + S/924.87 de comisiones cobradas. Los S/8,554.68 contienen S/8,495.18 con depósito del 23/10 y S/59.50 con depósito del 22/10 registrado el 23/10. Por ello el KPI del ciclo no queda en S/9,420.05, cifra que correspondería a comparar solo los depósitos del día con esas comisiones.

No se recompiló el lector histórico `f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2`, no se reescribieron snapshots ni se modificaron funciones de cierre. La conciliación/corrección retroactiva de ganancias en lectores históricos o procesos de cierre queda fuera de esta entrega y requiere análisis separado; no se afirma que esta modificación certifique esos consumidores.

## Verificación y despliegue

Script acotado: `scripts/debt-commission-gain-release.cjs`.

- Comparación estricta de los cuerpos previos contra la línea base esperada en ambos ambientes; se preservaron modificaciones ajenas.
- Desarrollo: 45 escenarios genéricos sobre tablas temporales para cinco rutas, con comprobaciones adicionales en lectores especiales. Incluyen capital de padre/hijo excluido, comisión válida, procesada, eliminada, cerrada, anterior a apertura, límite exacto de apertura, otra caja, devolución de capital y salida que no es ingreso.
- Comparación de 25 contextos activos empresa/cuenta en cada ambiente. Todos los campos distintos de ganancias permanecieron idénticos, incluyendo recaudación, ingresos, salidas, gastos y pendientes.
- Totales de cinco rutas reconciliados independientemente: ganancia anterior − aportación previa de Pago Deuda por diferencia de principal + comisiones realmente recibidas.
- Lectores especiales de las tres cuentas de Scotiabank/BanBif comprobados en modo actual e histórico; el histórico quedó idéntico.
- Solo dos CREATE OR REPLACE FUNCTION, conservando OID, propietario, privilegios, configuración, argumentos y retorno. Se confirmó el resultado compilado y se releyeron los cuerpos después de COMMIT. Se notificó recarga de esquema a PostgREST.
- Sin ALTER TABLE, DROP FUNCTION, actualización de operaciones, movimientos, saldos o estados. Sin acciones de pago reales ni pruebas DOM en esta entrega.

Resultados productivos al validar:

| Contexto | Antes | Después |
|---|---:|---:|
| Habita–BBVA | 23971.98 | 9479.55 |
| Habita–BCP | 0.00 | 47.24 |
| Total ruta BCP | 7262.26 | 7309.50 |
| Total ruta BBVA | 24081.88 | 10828.84 |
| Total ruta Interbank | 8436.84 | 8436.84 |
| Total ruta Scotiabank | 3799.60 | 3799.60 |
| Total ruta BanBif | 94.45 | 94.45 |

Los totales genéricos y lectores especiales mantienen sus diferencias comerciales preexistentes para efectivización; no son intercambiables. Los importes reflejan una transacción consistente durante la validación y pueden cambiar con nuevas operaciones.

Evidencias y definición anterior para restauración (no ejecutada): `archivo-historico/outputs/debt-commission-gain-20261023/{development,production}/before.json`, `rollback.sql`, `validation.json`, cuerpos SQL aplicados y `deployed.json`. Las consultas de diagnóstico de origen están en `archivo-historico/outputs/habita-bbva-kpi-audit-20261023/`.

## Entrega posterior

Para un futuro commit/push, aislar solo los cambios de estas dos funciones y su consulta generadora de DROP, junto con la documentación pertinente. El archivo SQL local contiene cambios anteriores y ajenos: no publicarlo ni compilarlo completo indiscriminadamente. La consulta generadora al final es informativa, no se ejecutaron los DROP generados. No publicar credenciales ni los artefactos de auditoría.
