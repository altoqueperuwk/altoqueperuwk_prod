# Plan de rendimiento: BCP, Interbank, Scotiabank, BBVA y BanBif

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

Bandejas por ruta/empresa/cuenta/caja; importación y duplicidad en servidor; retención por combinaciones de cuenta y fecha de depósito. Reintentos solo para whitelist55P03; no para un resultado de red incierto.

Las propuestas y benchmarks de rendimiento corresponden a su corte. Hay implementación de virtualización y mejoras transaccionales; no considerar pendientes todos los pasos del plan ni reejecutar cargas masivas para recuperar contexto.

Guía de reemplazo: [03_operaciones_efectivizacion_bancaria.md](03_operaciones_efectivizacion_bancaria.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_apply_tb_operacion_caja_delta | [05.ruta_operacion_y_cajas.sql:6135](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_caja_operativa_cierre | [05.ruta_operacion_y_cajas.sql:3205](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_cliente | [02.core_clientes_servicios_empresas_reglas.sql:159](../backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql) |
| f_get_tb_estado | [01.core_catalogos_permisos.sql:97](../backend_implementacion/01.core_catalogos_permisos.sql) |
| f_get_tb_operacion_bandeja_badges | [05.ruta_operacion_y_cajas.sql:1884](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_operacion_bandeja_unificada | [10.retenciones_scotiabank_banbif.sql:270](../backend_implementacion/10.retenciones_scotiabank_banbif.sql) |
| f_get_tb_operacion_caja | [05.ruta_operacion_y_cajas.sql:5443](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_operacion_empresa_badges | [05.ruta_operacion_y_cajas.sql:1990](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_operacion_proceso | [03.operacion_proceso_y_excel.sql:650](../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| f_get_tb_operacion_recordatorio_resumen | [36.recordatorios_operaciones_pendientes.sql:382](../backend_implementacion/36.recordatorios_operaciones_pendientes.sql) |
| f_get_tb_operacion_retencion_bandeja | [10.retenciones_scotiabank_banbif.sql:17](../backend_implementacion/10.retenciones_scotiabank_banbif.sql) |
| f_get_tb_operacion_retencion_bandeja_badges | [10.retenciones_scotiabank_banbif.sql:387](../backend_implementacion/10.retenciones_scotiabank_banbif.sql) |
| f_get_tb_operacion_retencion_empresa_badges | [10.retenciones_scotiabank_banbif.sql:549](../backend_implementacion/10.retenciones_scotiabank_banbif.sql) |
| f_get_tb_pago_deuda_bandeja | [04.pago_deuda.sql:906](../backend_implementacion/04.pago_deuda.sql) |
| f_get_tb_pago_deuda_match_flags_lote | [04.pago_deuda.sql:833](../backend_implementacion/04.pago_deuda.sql) |
| f_get_tb_pago_deuda_match_lote | [04.pago_deuda.sql:721](../backend_implementacion/04.pago_deuda.sql) |
| f_get_tb_recaudacion_operacion_info | [12.recaudacion_cortes_abonos.sql:917](../backend_implementacion/12.recaudacion_cortes_abonos.sql) |
| f_get_tb_ruta_operacion_caja | [05.ruta_operacion_y_cajas.sql:54](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_ganancias_efectivizacion_v2 | [05.ruta_operacion_y_cajas.sql:1534](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_gastos_salida_v2 | [05.ruta_operacion_y_cajas.sql:8700](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2 | [05.ruta_operacion_y_cajas.sql:8367](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_kpi_operaciones_v2 | [05.ruta_operacion_y_cajas.sql:7893](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_patch_tb_operacion_proceso_derivacion | [03.operacion_proceso_y_excel.sql:2813](../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| f_patch_tb_operacion_proceso_pagado | [03.operacion_proceso_y_excel.sql:3274](../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| f_patch_tb_operacion_proceso_pagado_lote | [03.operacion_proceso_y_excel.sql:3461](../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| f_patch_tb_pago_deuda_match | [04.pago_deuda.sql:2597](../backend_implementacion/04.pago_deuda.sql) |
| f_patch_tb_pago_deuda_pagado | [04.pago_deuda.sql:2961](../backend_implementacion/04.pago_deuda.sql) |
| f_patch_tb_pago_deuda_salida | [04.pago_deuda.sql:2168](../backend_implementacion/04.pago_deuda.sql) |
| f_post_tb_operacion_caja | [05.ruta_operacion_y_cajas.sql:5762](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_post_tb_operacion_caja_desde_proceso | [05.ruta_operacion_y_cajas.sql:6334](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_post_tb_operacion_proceso_excel | [03.operacion_proceso_y_excel.sql:4640](../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| f_private_operacion_recordatorio_reconciliar | [36.recordatorios_operaciones_pendientes.sql:168](../backend_implementacion/36.recordatorios_operaciones_pendientes.sql) |
| f_sync_tb_pago_deuda_comision_caja | [04.pago_deuda.sql:1143](../backend_implementacion/04.pago_deuda.sql) |
| f_sync_tb_ruta_operacion_kpi_caja | [05.ruta_operacion_y_cajas.sql:2109](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_sync_tb_ruta_operacion_kpi_operacion | [05.ruta_operacion_y_cajas.sql:1862](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/66_plan_rendimiento_rutas_bancarias.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
