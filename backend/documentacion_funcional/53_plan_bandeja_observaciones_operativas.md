# Plan inicial: recordatorios de operaciones pendientes

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

Seguimientos y recordatorios tienen implementación existente y fuentes distintas de pago. No asumir aislamiento de una consulta global porque el menú sea restringido.

Las capturas, importes de ejemplo y pruebas anteriores no certifican el estado actual de una base ni amplían permisos.

Guía de reemplazo: [seguimientos-estado-vigente.md](seguimientos-estado-vigente.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_get_tb_operacion_recordatorio_bandeja | [36.recordatorios_operaciones_pendientes.sql:411](../backend_implementacion/36.recordatorios_operaciones_pendientes.sql) |
| f_get_tb_operacion_recordatorio_resumen | [36.recordatorios_operaciones_pendientes.sql:382](../backend_implementacion/36.recordatorios_operaciones_pendientes.sql) |
| f_patch_tb_operacion_recordatorio_lectura | [36.recordatorios_operaciones_pendientes.sql:507](../backend_implementacion/36.recordatorios_operaciones_pendientes.sql) |
| f_post_tb_operacion_recordatorio | [36.recordatorios_operaciones_pendientes.sql:251](../backend_implementacion/36.recordatorios_operaciones_pendientes.sql) |

Nombres del antecedente no localizados por extracción actual (pueden ser ejemplos, nombres previos o dependencias externas; no implementarlos automáticamente): f_get_tb_operacion_recordatorio_detalle, f_patch_tb_operacion_recordatorio_anular, f_post_tb_operacion_recordatorio_reconciliar, f_private_cerrar_recordatorios_operacion, f_private_operacion_esta_pendiente.

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/53_plan_bandeja_observaciones_operativas.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
