# Auditoría de Facturación — SQL67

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
| f_get_compensacion_facturacion_auditoria | [87.compensaciones_facturacion_bonos_consolidacion.sql:1447](../backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql) |
| f_get_compensacion_facturacion_auditoria_contexto | [67.compensaciones_facturacion_auditoria.sql:41](../backend_implementacion/67.compensaciones_facturacion_auditoria.sql) |
| f_get_compensacion_facturacion_auditoria_operaciones | [67.compensaciones_facturacion_auditoria.sql:82](../backend_implementacion/67.compensaciones_facturacion_auditoria.sql) |
| f_post_compensacion_facturacion_auditoria_guardar | [86.compensaciones_facturacion_auditoria_operativa.sql:418](../backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql) |
| f_post_compensacion_facturacion_auditoria_resolver | [97.compensaciones_administracion_incidencias_auditoria.sql:2216](../backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) |
| f_private_compensacion_facturacion_auditoria_bloquear | [97.compensaciones_administracion_incidencias_auditoria.sql:2191](../backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql) |
| f_private_compensacion_facturacion_auditoria_codigo | [67.compensaciones_facturacion_auditoria.sql:36](../backend_implementacion/67.compensaciones_facturacion_auditoria.sql) |
| f_private_compensacion_facturacion_auditoria_contexto | [67.compensaciones_facturacion_auditoria.sql:6](../backend_implementacion/67.compensaciones_facturacion_auditoria.sql) |
| f_private_compensacion_facturacion_auditoria_detalles | [87.compensaciones_facturacion_bonos_consolidacion.sql:186](../backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql) |
| f_private_compensacion_facturacion_auditoria_operacion | [86.compensaciones_facturacion_auditoria_operativa.sql:9](../backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/facturacion-auditoria-contratos.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
