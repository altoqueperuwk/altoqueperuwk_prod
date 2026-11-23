# Patch backend ATC: Clientes Nuevos / TikTok

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

PDF12 y decisiones actuales prevalecen sobre ESQUEMA9/Legacy. SQL115 agrega corrección/expediente/descargo y cuota diaria manual. Jefatura usa tres rutas directas; no reincorporar auditoría anterior ni penalidades como menús propios.

Cualquier afirmación de instalación/producción pertenece a la entrega original y a su evidencia. No se consultó el ambiente en esta revisión.

Guía de reemplazo: [compensaciones-estado-vigente.md](compensaciones-estado-vigente.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_get_compensacion_cliente_nuevo_validar | [55.compensaciones_clientes_nuevos_atc.sql:34](../backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql) |
| f_get_compensacion_clientes_nuevos | [100.compensaciones_captaciones_conceptos_referidos.sql:226](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |
| f_get_compensacion_tiktok_clientes | [100.compensaciones_captaciones_conceptos_referidos.sql:344](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |
| f_patch_compensacion_cliente_nuevo | [92.compensaciones_marketing_campanas_capturas.sql:786](../backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) |
| f_post_compensacion_cliente_nuevo | [92.compensaciones_marketing_campanas_capturas.sql:718](../backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) |
| f_post_compensacion_tiktok_cuota_resolver | [58.compensaciones_tiktok_clientes_seguimiento.sql:94](../backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql) |
| f_private_compensacion_cliente_nuevo_operacion_estado | [57.compensaciones_cliente_nuevo_operacion_final.sql:3](../backend_implementacion/57.compensaciones_cliente_nuevo_operacion_final.sql) |
| f_private_compensacion_liquidacion_simular | [100.compensaciones_captaciones_conceptos_referidos.sql:422](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |
| f_private_compensacion_tiktok_clientes | [89.compensaciones_pagos_actividad_detecciones.sql:456](../backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) |
| f_private_compensacion_tiktok_detalles | [100.compensaciones_captaciones_conceptos_referidos.sql:400](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/atc-clientes-nuevos-patch-20261101.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
