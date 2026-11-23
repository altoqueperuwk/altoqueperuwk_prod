# Incidente de carga de producción — 19/10/2026

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

El incidente pertenece a carga/operación y consultas complementarias, no al catálogo económico de Compensaciones. Importación, transacciones y reintentos se verifican en los contratos actuales de Operaciones. El resumen de recordatorios citado tiene implementación en SQL36 y no demuestra por sí solo que la incidencia continúe vigente.

Las capturas, importes de ejemplo y pruebas anteriores no certifican el estado actual de una base ni amplían permisos.

Guías de reemplazo: [Operaciones bancarias](03_operaciones_efectivizacion_bancaria.md) y [Seguimientos/recordatorios](seguimientos-estado-vigente.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_get_tb_operacion_recordatorio_resumen | [36.recordatorios_operaciones_pendientes.sql:382](../backend_implementacion/36.recordatorios_operaciones_pendientes.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/42_incidente_produccion_2026_10_19.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
