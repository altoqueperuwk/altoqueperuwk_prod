# Meta de Area = SafetyPay (ATC)

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

PDF12 y decisiones actuales prevalecen sobre ESQUEMA9/Legacy. SQL115 agrega corrección/expediente/descargo y cuota diaria manual. Jefatura usa tres rutas directas; no reincorporar auditoría anterior ni penalidades como menús propios.

Las capturas, importes de ejemplo y pruebas anteriores no certifican el estado actual de una base ni amplían permisos.

Guía de reemplazo: [compensaciones-estado-vigente.md](compensaciones-estado-vigente.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_get_compensacion_atc_safetypay_panel | [53.compensaciones_safetypay_panel_sede.sql:89](../backend_implementacion/53.compensaciones_safetypay_panel_sede.sql) |
| f_patch_tb_operacion_proceso_base | [03.operacion_proceso_y_excel.sql:2241](../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| f_patch_tb_operacion_proceso_eliminar | [03.operacion_proceso_y_excel.sql:874](../backend_implementacion/03.operacion_proceso_y_excel.sql) |
| f_post_compensacion_safetypay_operacion | [48.compensaciones_safetypay_registro_atc.sql:59](../backend_implementacion/48.compensaciones_safetypay_registro_atc.sql) |
| f_private_compensacion_meta_evaluar | [23.compensaciones_metas_excepciones_penalidades_funciones.sql:21](../backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/safetypay-meta-sede-atc.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
