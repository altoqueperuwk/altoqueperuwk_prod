# Link Pago — Eliminación y entrega a develop/main

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

Link Pago conserva su gestión asistida y no tiene caja/cierre propios del flujo bancario. La eliminación usa su RPC/precondiciones y no concede permiso genérico para borrar cualquier operación pagada. Una entrega Git histórica no certifica el estado remoto actual.

Las capturas, importes de ejemplo y pruebas anteriores no certifican el estado actual de una base ni amplían permisos.

Guía de reemplazo: [POS y Link Pago](04_operaciones_efectivizacion_asistida.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_get_tb_operacion_retencion_hardcodeada | [03.operacion_proceso_y_excel.sql:1479](../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| f_patch_tb_operacion_proceso_eliminar | [03.operacion_proceso_y_excel.sql:874](../backend_implementacion/03.operacion_proceso_y_excel.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/41_linkpago_eliminacion_y_entrega_git.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
