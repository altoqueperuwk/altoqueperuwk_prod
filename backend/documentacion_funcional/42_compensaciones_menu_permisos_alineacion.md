# Alineación de navegación y permisos de Compensaciones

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
| f_get_compensacion_calificacion_asesores | [35.compensaciones_calificaciones_publicas.sql:38](../backend_implementacion/35.compensaciones_calificaciones_publicas.sql) |
| f_get_compensacion_calificaciones | [89.compensaciones_pagos_actividad_detecciones.sql:621](../backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) |
| f_get_compensacion_evidencia_colaboradores | [84.compensaciones_jefatura_supervision_comercial.sql:135](../backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) |
| f_get_compensacion_llamada_contexto | [27.compensaciones_evidencias_funciones.sql:1741](../backend_implementacion/27.compensaciones_evidencias_funciones.sql) |
| f_get_compensacion_puntualidad | [40.compensaciones_puntualidad_automatica.sql:5](../backend_implementacion/40.compensaciones_puntualidad_automatica.sql) |
| f_get_compensacion_referido_contexto | [84.compensaciones_jefatura_supervision_comercial.sql:819](../backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) |
| f_get_compensacion_referido_operaciones | [84.compensaciones_jefatura_supervision_comercial.sql:885](../backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) |
| f_get_tb_compensacion_evento | [84.compensaciones_jefatura_supervision_comercial.sql:155](../backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) |
| f_get_tb_compensacion_evento_tipo | [92.compensaciones_marketing_campanas_capturas.sql:516](../backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) |
| f_get_tb_compensacion_referido | [100.compensaciones_captaciones_conceptos_referidos.sql:1631](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |
| f_get_tb_navegacion_x_usuario | [95.compensaciones_administracion_personal_reglas.sql:2](../backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) |
| f_patch_tb_permiso_usuario | [01.core_catalogos_permisos.sql:1678](../backend_implementacion/01.core_catalogos_permisos.sql) |
| f_post_compensacion_calificacion_enlace | [35.compensaciones_calificaciones_publicas.sql:62](../backend_implementacion/35.compensaciones_calificaciones_publicas.sql) |
| f_post_compensacion_llamada | [27.compensaciones_evidencias_funciones.sql:1776](../backend_implementacion/27.compensaciones_evidencias_funciones.sql) |
| f_post_compensacion_referido | [28.compensaciones_referidos_funciones.sql:490](../backend_implementacion/28.compensaciones_referidos_funciones.sql) |
| f_post_compensacion_referido_declaracion | [100.compensaciones_captaciones_conceptos_referidos.sql:1577](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |
| f_post_compensacion_referido_revertir | [39.compensaciones_referidos_reversion.sql:3](../backend_implementacion/39.compensaciones_referidos_reversion.sql) |
| f_post_compensacion_tarjeta_tercero | [27.compensaciones_evidencias_funciones.sql:1827](../backend_implementacion/27.compensaciones_evidencias_funciones.sql) |
| f_post_tb_compensacion_evento | [84.compensaciones_jefatura_supervision_comercial.sql:426](../backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) |
| f_post_tb_compensacion_referido | [100.compensaciones_captaciones_conceptos_referidos.sql:1474](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |
| f_post_tb_permiso_usuario | [01.core_catalogos_permisos.sql:1588](../backend_implementacion/01.core_catalogos_permisos.sql) |
| f_private_compensacion_contexto | [113.compensaciones_hallazgos_rutas_directas.sql:52](../backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql) |
| f_private_compensacion_evento_contexto | [92.compensaciones_marketing_campanas_capturas.sql:461](../backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) |
| f_private_compensacion_evento_validar_alcance | [96.compensaciones_administracion_registros_revision.sql:356](../backend_implementacion/96.compensaciones_administracion_registros_revision.sql) |
| f_private_compensacion_llamada_contexto | [37.compensaciones_llamadas_roles.sql:3](../backend_implementacion/37.compensaciones_llamadas_roles.sql) |
| f_private_compensacion_referido_confirmar | [100.compensaciones_captaciones_conceptos_referidos.sql:2007](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |
| f_put_tb_permiso_usuario_lote | [01.core_catalogos_permisos.sql:1793](../backend_implementacion/01.core_catalogos_permisos.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/42_compensaciones_menu_permisos_alineacion.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
