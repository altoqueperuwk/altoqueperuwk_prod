# 4. Reglas financieras y cierre de caja

## Comisiones y transferencia

En `03.operacion_proceso_y_excel.sql`,
f_get_tb_operacion_calculo_comision_servicio aplica comisión mínima si depósito
es menor al mínimo configurado; de lo contrario porcentaje/100 por depósito.
Suma comisión extra positiva, redondea a dos decimales y limita transferencia
a GREATEST(depósito-comisión,0). Otras funciones añaden gasto bancario de ingreso,
salida, ITF, IGV/mínimos y distinción interbancaria. No confundir comisión bruta,
gasto del banco, ganancia neta y capital devuelto.

La regla se busca por servicio, banco, comunidad y tipo de depósito, activa.
f_get_tb_operacion_comision_efectivizacion_cliente puede aplicar configuración
recurrente de cliente: no asumir que toda comisión viene únicamente de la tabla
de reglas. Contratos y cálculos exactos figuran en las fichas SQL del inventario.

## KPI actual y presentación

`use-bancaria-kpis.ts` tiene USE_OPERACIONES_KPI_V2=true. El KPI vivo utiliza
f_get_tb_ruta_operacion_kpi_operaciones_v2 con ruta, empresa, cuenta y caja;
el histórico combina cierres/snapshots y lectores específicos. Las ganancias
especiales se distinguen para scotiabank:5:33, scotiabank:8:7 y banbif:7:16.
SafetyPay utiliza una RPC propia y un circuito diferenciado.

En `saldo-banco.ts`: Saldo Banco = caja inicial + ingresos + recaudación disponible
− salidas. En ocho cuentas configuradas por clave empresa:banco:cuenta, la
recaudación disponible para esta fórmula es cero; Caja Recaudación permanece
visible. Son 5:3:33, 8:3:7, 7:4:16, 5:2:4, 6:2:5, 4:2:3, 11:2:12 y 12:2:14.
Esto explica por qué sumar la columna de un datatable no necesariamente reproduce
el KPI. Validar mismo período, ruta y cuenta y distinguir caja viva de indicador.

En el SQL local v2 las comisiones de deuda cobradas se identifican por movimiento
PAGO_DEUDA_COMISION y cuenta receptora. El principal retornado no debe leerse como
ganancia. No extender esa conclusión a todos los lectores históricos: contrastar
cada definición y su snapshot. La igualdad de KPI vivo e histórico no se presume.

## Retenciones y horarios

Fuente: `12.recaudacion_cortes_abonos.sql`,
f_get_tb_recaudacion_fecha_liberacion. Valida una lista explícita de cuentas,
convierte fecha_deposito a America/Lima y calcula corte. En las cinco cuentas
BCP listadas usa 00:00; un depósito cae en el siguiente corte de calendario.
En las cuentas Scotiabank/BanBif incluidas usa 21:00: antes de corte pertenece
al corte de ese día, a partir de corte al siguiente. El límite exacto es `<`,
por lo que 21:00:00 ya cae en el día siguiente.

La función devuelve dias_habiles_abono=0 y flag_liberacion_automatica=false en
esta rama hardcodeada. Una fecha calculada de liberación no demuestra una tarea
automática ejecutándose. Hay funciones de liberación, configuración y scheduling:
su existencia en SQL no prueba instalación ni vigencia de cron en el servidor.
La fecha original de depósito y la fecha de carga deben conservarse separadas.

No generalizar estas reglas a todo BCP, Scotiabank o BanBif por su nombre: las
excepciones dependen de empresa y cuenta. Seguridad, retención operativa y
exclusión de recaudación del Saldo Banco son conceptos diferentes.

## Cierre: período, atribución y snapshots

Fuente: `05.ruta_operacion_y_cajas.sql`,
f_post_tb_caja_operativa_cierre y f_sync_tb_operacion_cierre_atribucion_v2.
El cierre toma caja con FOR UPDATE NOWAIT y devuelve CIERRE_EN_PROCESO ante
contención. Registra snapshot en tb_caja_operativa_cierre y avanza fecha_apertura;
el código trata de evitar cierre repetido sin actividad nueva. No es un simple
SELECT del día calendario ni equivale a borrar pendientes.

La atribución separa ingreso/depósito de salida/pago. En ingreso filtra empresa y
cuenta, fecha_registro desde apertura, no Eliminado, y excluye etapas BANCO.
En salida intervienen empresa/cuenta, fecha_pagado, estado y tipo de flujo.
Los predicados completos, incluidos derivados y retorno/directo, están en el
inventario SQL; no sustituirlos por un único id_caja_cierre IS NULL.

Un pendiente de días previos puede seguir abierto; una operación depositada ayer
y registrada hoy puede aportar al ciclo actual; una salida posterior puede caer
en otro cierre. Hay que comparar cobertura temporal de ambos archivos bancarios
con los ciclos de cada cuenta antes de calificar diferencias.

## Reporte histórico

`reporte-cierre-caja.service.ts`, getReporteCierreHistorico, recupera en paralelo
bandeja unificada, deuda, movimientos, KPI de cierre, gastos y ganancias especiales;
añade SafetyPay solo en esa ruta. Pasa fecha de cierre y contexto de caja/cuenta.
La UI de reporte reutiliza BancariaOperationalTabs con Unificado y Pago Deuda.
Los exportadores construyen PDF/Excel/ZIP; no son la fuente primaria de verdad.

La transformación toReportEfectivizacionRow distingue derivados enviados y
atendidos, usa depósito − transferencia − gastos como ganancia y pone cero para
flujos directos/retorno. getPaidTableRows incluye pagados para efectivización;
en deuda concatena pagados y pendientes. Por tanto, una tabla del reporte y su
descarga pueden aplicar inclusiones distintas: auditar la transformación usada.

El lector de cierres también recalcula algunos acumulados desde movimientos
asociados al cierre. No asumir que todo campo histórico proviene exclusivamente
de kpi_snapshot ni que el reporte sea inmune a cambios de funciones posteriores.

## Contención

Match, pago, transferencia y cierre actualizan filas compartidas de caja aunque
dos usuarios trabajen operaciones distintas. Esto es compatible con el modelo
transaccional y explica conflictos 55P03. Helpers de familia/cajas y reintentos
acotados reducen conflictos; no certifican ausencia de contención. No cambiar
timeouts, terminar sesiones ni ejecutar pagos como parte de este levantamiento.
