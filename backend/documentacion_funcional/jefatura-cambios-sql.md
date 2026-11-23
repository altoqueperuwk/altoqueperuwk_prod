# jefatura-cambios-sql.md

**Naturaleza:** antecedente/entrega/propuesta con vigencia delimitada; ruta conservada para trazabilidad.

Corte: 12/11/2026, America/Lima. Contraste de código local; no se ejecutó SQL, no se consultó una base ni se certificó producción durante esta revisión documental.

## Estado actual del área

PDF12 y decisiones actuales prevalecen sobre ESQUEMA9/Legacy. SQL115 agrega corrección/expediente/descargo y cuota diaria manual. Jefatura usa tres rutas directas; no reincorporar auditoría anterior ni penalidades como menús propios.

El equipo operativo y el seguimiento diario no sustituyen la base confirmada del mes anterior. Las consecuencias económicas se deciden individualmente por Administración; descargo propio desde Dashboard.

Guía de reemplazo: [compensaciones-estado-vigente.md](compensaciones-estado-vigente.md). Para validar acciones o despliegue, usar [verificación vigente](verificacion-y-despliegue-vigentes.md).

## Contratos citados y fuentes actuales

Ubicaciones candidatas extraídas por nombre del SQL local; no equivalen a firma/ACL instalada. Sobre cargas y helpers revisar también el índice completo.

| Nombre citado | Definición candidata local |
| --- | --- |
| f_get_compensacion_atc_safetypay_panel | [53.compensaciones_safetypay_panel_sede.sql:89](../backend_implementacion/53.compensaciones_safetypay_panel_sede.sql) |
| f_get_compensacion_calificacion_operaciones | [89.compensaciones_pagos_actividad_detecciones.sql:425](../backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) |
| f_get_compensacion_evidencia_colaboradores | [84.compensaciones_jefatura_supervision_comercial.sql:135](../backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) |
| f_get_compensacion_jefatura | [85.compensaciones_jefatura_bonos_propios.sql:308](../backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql) |
| f_get_compensacion_mis_bonos_descuentos | [87.compensaciones_facturacion_bonos_consolidacion.sql:1382](../backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql) |
| f_get_compensacion_mis_bonos_descuentos_detalle | [76.compensaciones_dashboard_filtros.sql:230](../backend_implementacion/76.compensaciones_dashboard_filtros.sql) |
| f_get_compensacion_tiktok_cuota | [58.compensaciones_tiktok_clientes_seguimiento.sql:76](../backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql) |
| f_get_tb_asistencia_solicitud | [95.compensaciones_administracion_personal_reglas.sql:841](../backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) |
| f_get_tb_compensacion_incidencia | [110.compensaciones_jefatura_alcance_pdf.sql:815](../backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql) |
| f_get_tb_compensacion_incidencia_catalogo | [110.compensaciones_jefatura_alcance_pdf.sql:307](../backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql) |
| f_post_compensacion_tiktok_cuota_resolver | [58.compensaciones_tiktok_clientes_seguimiento.sql:94](../backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql) |
| f_post_tb_asistencia_solicitud_resolver | [95.compensaciones_administracion_personal_reglas.sql:582](../backend_implementacion/95.compensaciones_administracion_personal_reglas.sql) |
| f_post_tb_compensacion_evento | [84.compensaciones_jefatura_supervision_comercial.sql:426](../backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) |
| f_post_tb_compensacion_evento_resolver | [103.compensaciones_revision_directa.sql:5](../backend_implementacion/103.compensaciones_revision_directa.sql) |
| f_post_tb_compensacion_incidencia | [110.compensaciones_jefatura_alcance_pdf.sql:446](../backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql) |
| f_post_tb_compensacion_incidencia_resolver | [115.compensaciones_jefatura_seguimiento_expediente.sql:169](../backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql) |
| f_private_compensacion_atc_safetypay_filas | [84.compensaciones_jefatura_supervision_comercial.sql:1065](../backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql) |
| f_private_compensacion_atencion_contexto | [89.compensaciones_pagos_actividad_detecciones.sql:239](../backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) |
| f_private_compensacion_calificacion_propia | [89.compensaciones_pagos_actividad_detecciones.sql:532](../backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) |
| f_private_compensacion_cliente_nuevo_usuario | [92.compensaciones_marketing_campanas_capturas.sql:650](../backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) |
| f_private_compensacion_contexto | [113.compensaciones_hallazgos_rutas_directas.sql:52](../backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql) |
| f_private_compensacion_evento_contexto | [92.compensaciones_marketing_campanas_capturas.sql:461](../backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql) |
| f_private_compensacion_evento_validar_alcance | [96.compensaciones_administracion_registros_revision.sql:356](../backend_implementacion/96.compensaciones_administracion_registros_revision.sql) |
| f_private_compensacion_incidencia_validar_alcance | [110.compensaciones_jefatura_alcance_pdf.sql:694](../backend_implementacion/110.compensaciones_jefatura_alcance_pdf.sql) |
| f_private_compensacion_jefatura_cuadro | [65.compensaciones_jefatura_descuentos.sql:73](../backend_implementacion/65.compensaciones_jefatura_descuentos.sql) |
| f_private_compensacion_jefatura_descuento_incidente | [65.compensaciones_jefatura_descuentos.sql:8](../backend_implementacion/65.compensaciones_jefatura_descuentos.sql) |
| f_private_compensacion_jefatura_registro_presencial | [63.compensaciones_jefatura.sql:16](../backend_implementacion/63.compensaciones_jefatura.sql) |
| f_private_compensacion_jefatura_ruta_permitida | [113.compensaciones_hallazgos_rutas_directas.sql:37](../backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql) |
| f_private_compensacion_liquidacion_simular | [100.compensaciones_captaciones_conceptos_referidos.sql:422](../backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql) |
| f_private_compensacion_mis_bonos_catalogo | [101.compensaciones_nombres_conceptos.sql:37](../backend_implementacion/101.compensaciones_nombres_conceptos.sql) |
| f_private_compensacion_mis_bonos_datos | [108.compensaciones_dashboard_tardanza.sql:5](../backend_implementacion/108.compensaciones_dashboard_tardanza.sql) |
| f_private_compensacion_safetypay_usuario | [48.compensaciones_safetypay_registro_atc.sql:3](../backend_implementacion/48.compensaciones_safetypay_registro_atc.sql) |
| f_private_compensacion_tiktok_clientes | [89.compensaciones_pagos_actividad_detecciones.sql:456](../backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql) |

## Registro de origen

Se preservó el contenido completo anterior en [copia Markdown de consolidación](../../archivo-historico/documentacion-funcional-antes-consolidacion-20261112/backend/documentacion_funcional/jefatura-cambios-sql.md). No leer ese respaldo por defecto; abrir únicamente para un caso histórico concreto.
Las pruebas, instalaciones y resultados que describía pertenecen a su fecha y alcance. Esta actualización no los reejecuta ni los presenta como aceptación económica o producción actuales.
