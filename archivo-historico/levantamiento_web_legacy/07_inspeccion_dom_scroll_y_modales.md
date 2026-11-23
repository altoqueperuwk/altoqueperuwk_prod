# Inspección DOM, scroll y modales

Fecha de inspección: 2026-09-29. Se recorrieron verticalmente las pantallas largas y se probaron los contenedores con desbordamiento horizontal. Las medidas son aproximadas y corresponden al viewport de esta sesión, no a una especificación responsive definitiva.

Captura complementaria del desplazamiento horizontal de la franja del Dashboard: [extremo derecho](../archivo-historico/levantamiento_web_legacy/capturas/01_dashboard_strip_derecha.png).

## Hallazgos por pantalla

| Pantalla | Scroll/DOM observado | Capturas locales |
|---|---|---|
| Dashboard | Contenido vertical de ~2500 px frente a ~890 px visibles. La franja superior de resumen excede el ancho en ~110 px; la tabla de comisiones cabe en el viewport. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/01_dashboard_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/01_dashboard_bottom.png) |
| Estadísticas | Página larga (~7859 px), cinco tablas: comparación por sede, tendencia mensual, detalle diario, resumen por sede y productividad individual. Sin desborde horizontal apreciable. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/02_estadisticas_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/02_estadisticas_bottom.png) |
| Asistencia | Página muy larga (~32 094 px); tabla extensa. El contenedor de la tabla presenta ~38 px de desborde horizontal y la última columna queda parcialmente recortada. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/03_asistencia_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/03_asistencia_bottom.png), [tabla desplazada](../archivo-historico/levantamiento_web_legacy/capturas/02_asistencia_tabla_derecha.png) |
| Sueldos | Página larga (~4045 px), dos tablas: pagos estimados y gratificación. Sin overflow horizontal relevante. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/04_sueldos_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/04_sueldos_bottom.png) |
| Colaboradores | Página larga (~8186 px), tarjetas de colaboradores y tabla administrativa al final. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/05_colaboradores_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/05_colaboradores_bottom.png) |
| Calificaciones | Página de ~1839 px con resumen, gráficos y tabla; sin overflow horizontal relevante. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/06_calificaciones_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/06_calificaciones_bottom.png) |
| Safetypay | Página de ~2625 px; resumen, carga/auditoría y tabla; sin overflow horizontal relevante. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/07_safetypay_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/07_safetypay_bottom.png) |
| Tarjetas comerciales | Página de ~1114 px. La tabla tiene ~350 px de recorrido horizontal; las columnas finales y acciones aparecen al desplazarla. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/08_tarjetas_comerciales_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/08_tarjetas_comerciales_bottom.png), [extremo derecho](../archivo-historico/levantamiento_web_legacy/capturas/08_tarjetas_comerciales_horizontal_right.png) |
| Referidos | Página de ~2063 px; formulario y tabla sin overflow horizontal apreciable. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/09_referidos_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/09_referidos_bottom.png) |
| Llamadas | Página de ~1222 px; formulario y bandeja sin overflow horizontal apreciable. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/10_llamadas_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/10_llamadas_bottom.png) |
| Tarjetas erróneas | Página de ~1460 px; formulario y lista sin overflow horizontal apreciable. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/11_tarjetas_erroneas_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/11_tarjetas_erroneas_bottom.png) |
| Todos los Registros | Página de ~1281 px; el overflow horizontal medido fue ~2 px, funcionalmente cabe en el viewport. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/12_todos_los_registros_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/12_todos_los_registros_bottom.png) |
| Reportes de penalidad | Vista Recibidos cabe en el viewport. Se inspeccionó también la pestaña Nuevo reporte, sin enviar el formulario. | [Recibidos](../archivo-historico/levantamiento_web_legacy/capturas/13_penalidad_top.png), [Nuevo reporte](../archivo-historico/levantamiento_web_legacy/capturas/13_penalidad_nuevo_reporte.png) |
| Auditoría de pagos | Vista observada cabe en el viewport; bandeja sin desborde horizontal. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/14_auditoria_pagos_top.png) |
| Cierre mensual | Contenido de ~2561 px; incluye resumen y detalle tabular, además de una segunda tabla de cierres archivados. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/15_cierre_mensual_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/15_cierre_mensual_bottom.png) |
| Archivo mensual | Vista de carga/consulta que cabe en el viewport. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/16_archivo_mensual_top.png) |
| Alertas | Página de ~1199 px; resumen, categorías y tabla de seguimiento. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/17_alertas_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/17_alertas_bottom.png) |
| Administración | Página de ~1985 px, con matrices de parámetros, cargos y penalidades. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/18_administracion_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/18_administracion_bottom.png) |
| Grupos por DNI | Vista compacta, seis tarjetas/formularios de grupos observados. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/19_grupos_por_dni_top.png) |
| Historial de cambios | Página de ~6347 px con tabla extensa. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/20_historial_cambios_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/20_historial_cambios_bottom.png) |
| Reportes | Página de ~3534 px y tres tablas principales: resumen por sede, productividad por colaborador y resumen financiero por colaborador. | [Superior](../archivo-historico/levantamiento_web_legacy/capturas/21_reportes_top.png), [inferior](../archivo-historico/levantamiento_web_legacy/capturas/21_reportes_bottom.png) |

## Modales y formulario inspeccionados

### Edición de asistencia

El modal observado mide aproximadamente 478 × 481 px y no tiene scroll interno. Agrupa persona, fecha, DNI, hora de entrada/salida y selectores de justificación para ingreso, salida y día. Se abrió una fila existente solo para inspeccionar la estructura y se cerró con **Cancelar**; no se leyeron ni cambiaron los valores.

Captura: [modal de asistencia](../archivo-historico/levantamiento_web_legacy/capturas/02_asistencia_modal_edicion.png).

### Edición de colaborador

El modal mide aproximadamente 1289 × 845 px con ~1171 px de contenido, por lo que requiere scroll vertical. La estructura incluye vinculación a un usuario existente, nombre de sistema, usuario, estado, contraseña opcional, rol de acceso, cargo, sueldo y variables, jornada/modalidad, sede, fechas laborales y varias cuentas de depósito. Se recorrió el contenido y se cerró con **Cancelar**; no se modificaron campos.

Captura del tramo desplazado: [edición de colaborador](../archivo-historico/levantamiento_web_legacy/capturas/05_colaboradores_modal_edicion_scroll.png).

### Detalle de sueldo

El modal de detalle mide aproximadamente 980 × 819 px con ~1175 px de contenido y necesita scroll vertical. Ofrece acciones de edición de bonos, retiro de bono mensual, marcar sueldo pagado y marcar comisiones pagadas. No se ejecutó ninguna de ellas; el modal se cerró con **Cerrar**.

Capturas: [detalle superior](../archivo-historico/levantamiento_web_legacy/capturas/04_sueldos_modal_detalle.png), [detalle desplazado](../archivo-historico/levantamiento_web_legacy/capturas/04_sueldos_modal_detalle_scroll.png).

### Nuevo reporte de penalidad

La pestaña presenta sede destino, trabajador de esa sede, DNI y nombre del cliente, tipo de penalidad y motivo/contexto en texto largo. El botón de envío se mostraba bloqueado en el estado inspeccionado. No se completó ni envió el formulario.

Captura: [formulario de nuevo reporte](../archivo-historico/levantamiento_web_legacy/capturas/13_penalidad_nuevo_reporte.png).

## Notas para la réplica

- No asumir que todos los `overflow-x` deben ocultarse: Tarjetas comerciales requiere scroll horizontal visible/usable; Asistencia tiene un pequeño recorte horizontal verificable.
- En modales extensos, mantener el pie de acciones accesible durante el scroll o facilitar el desplazamiento hasta él sin perder contexto.
- La inspección de formularios fue estructural. No valida reglas de negocio, obligatoriedad real, permisos por rol, cálculos ni persistencia.
- Las capturas son evidencia de producción con posibles datos personales/financieros; permanecen locales y excluidas de Git mediante `capturas/.gitignore`.
