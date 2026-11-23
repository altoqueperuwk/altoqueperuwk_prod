[20.compensaciones_seguridad_personal_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql)
- f_private_compensacion_contexto
- f_private_compensacion_evento_contexto
Contexto de Jefatura por sede, resumen propio y revisión de asistencia. Excluye administración de sueldos/configuración y tipos ajenos al cargo.

[26.compensaciones_asistencia_correcciones_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/26.compensaciones_asistencia_correcciones_funciones.sql)
- f_get_tb_asistencia_solicitud
- f_post_tb_asistencia_solicitud_resolver
Listado con capacidad real de resolución y aprobación de correcciones del ATC de su sede; rechaza correcciones propias y solicitudes creadas por el revisor.

[27.compensaciones_evidencias_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql)
- f_private_compensacion_evento_validar_alcance
- f_get_compensacion_evidencia_colaboradores
- f_post_tb_compensacion_evento
- f_post_tb_compensacion_evento_resolver
Valida alcance y autoría, incorpora identidad mínima a opciones, reserva bonos personales al propio jefe y evita alta manual del registro presencial automático. La resolución valida operación elegible de calificaciones y tope conjunto meta/innovación.

[29.compensaciones_incidencias_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql)
- f_private_compensacion_incidencia_validar_alcance
- f_get_tb_compensacion_incidencia_catalogo
- f_get_tb_compensacion_incidencia
- f_post_tb_compensacion_incidencia
- f_post_tb_compensacion_incidencia_resolver
Acota catálogo, listado, registro y revisión a la sede/ATC. Reportante propio y responsables autorizados. El resolver conserva descargo y revisión independiente; serializa hechos, calcula uniforme/indisciplina y confirma errores del cuadro para el cálculo mensual.

[30.compensaciones_preliquidacion_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql)
- f_private_compensacion_liquidacion_simular
Integra registro presencial y escala de errores del cuadro; recalcula cronología de uniforme/indisciplina en preliquidación sin modificar snapshots oficiales. TikTok automático deja de bloquear como evento genérico; una conversión de Jefatura sin revisión de cuota tiene bloqueo específico.

[35.compensaciones_calificaciones_publicas.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql)
- f_private_compensacion_calificacion_propia
Permite QR propio a colaboradores activos con cargo Jefe de Tienda, conservando el flujo ATC.

[44.compensaciones_atenciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/44.compensaciones_atenciones.sql)
- f_private_compensacion_atencion_contexto
Habilita clientes nuevos propios para Jefatura con cargo/asignación válida; mantiene consulta administrativa.

[48.compensaciones_safetypay_registro_atc.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/48.compensaciones_safetypay_registro_atc.sql)
- f_private_compensacion_safetypay_usuario
Amplía registro SafetyPay a Jefatura con asignación vigente, dentro de su sede.

[53.compensaciones_safetypay_panel_sede.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/53.compensaciones_safetypay_panel_sede.sql)
- f_private_compensacion_atc_safetypay_filas
- f_get_compensacion_atc_safetypay_panel
Filas y panel SafetyPay aceptan alcance de sede para Jefatura y conservan el alcance propio ATC.

[55.compensaciones_clientes_nuevos_atc.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/55.compensaciones_clientes_nuevos_atc.sql)
- f_private_compensacion_cliente_nuevo_usuario
El helper de identidad admite Jefatura activa y enlazada al colaborador; conserva validación, edición, creador y plazo de siete días de sus consumidores.

[58.compensaciones_tiktok_clientes_seguimiento.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/58.compensaciones_tiktok_clientes_seguimiento.sql)
- f_private_compensacion_tiktok_clientes
- f_get_compensacion_tiktok_cuota
- f_post_compensacion_tiktok_cuota_resolver
El cálculo TikTok de Jefatura requiere conversión pagada y cuota de sede confirmada. Las dos RPC nuevas consultan y registran revisión administrativa con evidencia/comentario, actor y fecha; no aprueban dinero ni alteran la tarifa. ATC conserva su conversión.

[59.compensaciones_mis_bonos_descuentos.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql)
- f_private_compensacion_mis_bonos_catalogo
- f_private_compensacion_mis_bonos_datos
- f_get_compensacion_mis_bonos_descuentos
- f_get_compensacion_mis_bonos_descuentos_detalle
Catálogo de 18 conceptos del Jefe mediante sobrecarga privada, fuentes separadas de presencial/estrellas, auditoría y descuentos. Consultas y detalle exclusivamente propios con proyección de datos mínima; ATC conserva su catálogo anterior.

[62.compensaciones_calificaciones_operaciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql)
- f_get_compensacion_calificacion_operaciones
La consulta permite al jefe guardar operaciones sólo en sus propias respuestas pendientes; las respuestas del equipo son de consulta para este enlace.

[63.compensaciones_jefatura.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/63.compensaciones_jefatura.sql)
- f_private_compensacion_jefatura_ruta_permitida
- f_private_compensacion_jefatura_registro_presencial
- f_get_compensacion_jefatura
Política de rutas de Jefatura, registro presencial automático sin duplicidad histórica y panel de responsabilidades por sede. Usa la configuración efectiva por fecha del motor existente y avisa cuando sólo existe un borrador sin fuente efectiva/publicada.

[64.compensaciones_jefatura_permisos.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/64.compensaciones_jefatura_permisos.sql)
Bloque DO, sin funciones nuevas. Agrega panel, clientes nuevos, auditoría y resumen propio a jefes que ya tenían Compensaciones y retira opciones incompatibles. Usa las funciones de permisos con historial; no modifica permisos ATC.

[65.compensaciones_jefatura_descuentos.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/65.compensaciones_jefatura_descuentos.sql)
- f_private_compensacion_jefatura_descuento_incidente
- f_private_compensacion_jefatura_cuadro
Helpers privados: primera falta que retira puntualidad sin multa duplicada, hechos posteriores, uniforme único por día y escala mensual configurada sobre comisiones. Deduplica ajustes manuales identificados expresamente como errores del cuadro.

Sin ALTER TABLE, DROP COLUMN ni ejecución de DROP FUNCTION en esta entrega. Se incluyen consultas finales de inventario de firmas afectadas. Funciones y permisos aplicados sólo en desarrollo; fixtures revertidos, matrices y registros económicos permanentes conservados.
