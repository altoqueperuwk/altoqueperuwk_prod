# Desacoplamiento del pago y el resumen KPI — desarrollo

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

Bandejas por ruta/empresa/cuenta/caja; importación y duplicidad en servidor; retención por combinaciones de cuenta y fecha de depósito. Reintentos solo para whitelist55P03; no para un resultado de red incierto.

Las capturas, importes de ejemplo y pruebas anteriores no certifican el estado actual de una base ni amplían permisos.

Guía de reemplazo: [03_operaciones_efectivizacion_bancaria.md](03_operaciones_efectivizacion_bancaria.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_apply_tb_operacion_caja_delta | [05.ruta_operacion_y_cajas.sql:6135](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_kpi | [05.ruta_operacion_y_cajas.sql:592](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_kpi_operaciones_v2 | [05.ruta_operacion_y_cajas.sql:7893](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_patch_tb_operacion_proceso_pagado_lote | [03.operacion_proceso_y_excel.sql:3461](../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| f_post_tb_operacion_caja | [05.ruta_operacion_y_cajas.sql:5762](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_post_tb_operacion_caja_desde_proceso | [05.ruta_operacion_y_cajas.sql:6334](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_sync_tb_caja_operativa_despues_movimiento | [05.ruta_operacion_y_cajas.sql:5703](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_sync_tb_ruta_operacion_kpi_caja | [05.ruta_operacion_y_cajas.sql:2109](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_sync_tb_ruta_operacion_kpi_operacion | [05.ruta_operacion_y_cajas.sql:1862](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/72_desacoplamiento_pagos_resumen_kpi.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
