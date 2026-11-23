# Propuesta funcional — Dashboard Histórico de Métricas Bancarias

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
| f_get_dashboard_metricas_bancarias_desglose | [13.dashboard_metricas_bancarias.sql:856](../backend_implementacion/13.dashboard_metricas_bancarias.sql) |
| f_get_dashboard_metricas_bancarias_resumen | [13.dashboard_metricas_bancarias.sql:535](../backend_implementacion/13.dashboard_metricas_bancarias.sql) |
| f_get_dashboard_metricas_bancarias_serie | [13.dashboard_metricas_bancarias.sql:766](../backend_implementacion/13.dashboard_metricas_bancarias.sql) |
| f_get_tb_operacion_asistida_kpi | [11.operaciones_asistidas_pos_linkpago.sql:22](../backend_implementacion/11.operaciones_asistidas_pos_linkpago.sql) |
| f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2 | [05.ruta_operacion_y_cajas.sql:8367](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_kpi_operaciones_v2 | [05.ruta_operacion_y_cajas.sql:7893](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |
| f_get_tb_ruta_operacion_kpi_safetypay | [05.ruta_operacion_y_cajas.sql:4317](../backend_implementacion/05.ruta_operacion_y_cajas.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/41_propuesta_dashboard_historicos_estadisticas_bancarias.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
