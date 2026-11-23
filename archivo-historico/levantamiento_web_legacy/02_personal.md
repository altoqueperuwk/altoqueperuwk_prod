# Personal

## Asistencia

Encabezado “Control de Asistencia”, fecha de última actualización y resumen del archivo local importado (nombre, fecha de importación, horario base y tolerancia). La vista presenta pestañas Resumen e Historial.

En Resumen se observan solicitudes pendientes de asistencia con selección múltiple y acciones para aprobar/rechazar individualmente o aprobar/eliminar seleccionadas. Debajo hay indicadores de integrantes detectados, tardanzas, faltas de salida, faltas de entrada y días completos.

La tabla “Asistencia por día” ofrece filtros de mes, nombre o DNI, área, personal y rango de fechas; permite subir Excel y editar una fila. Las columnas visibles describen fecha, persona, entrada, estado de entrada, salida, estado de salida, tardanza, minutos extra y estado del día. La carga Excel es el origen declarado de las marcaciones; no se probaron archivos ni importaciones en producción.

## Sueldos

La pantalla explica el pago separado entre sueldo por asistencia/tardanzas/horas extra y comisiones/bonos/otras variables. Se elige el mes visible y se muestra si está abierto.

La tabla de pagos estimados cuenta con búsqueda por persona, filtros de área y personal, formato de exportación, descarga, pago masivo de pendientes, borrado del mes, actualización y acceso al detalle por persona. Columnas observadas: persona, cargo/jornada, días pagables, tardanzas, penalidades, minutos extra, sueldo, comisiones, total y estado del pago. El pago masivo y el borrado son acciones de producción y no se ejecutaron.

## Colaboradores

Listado en tarjetas individuales, no una tabla compacta. La ficha agrupa:

- Identidad del colaborador y área.
- Información laboral: cargo, área, sede actual y usuario del sistema.
- Compensación: sueldo mensual, penalidad mínima por tardanza y bono de puntualidad.
- Jornada/modalidad part-time y cuentas de depósito.
- Acciones visibles para registrar renuncia, inactivar y ver/editar.

La cabecera incluye búsqueda, filtros de área/estado/personal, crear usuario y actualizar. Se inspeccionó el formulario Ver/Editar sin guardar cambios; no se ejecutaron acciones laborales.

## Calificaciones

Resumen de calificaciones visibles, pendientes de aprobación, aprobadas y ganancia aprobada. Incluye una configuración de validez con requisitos opcionales de DNI, comentario y asesor; ranking por aprobaciones y distribución por estrellas.

La bandeja permite filtrar por asesor/DNI/comentario, equipo, estrellas, estado, periodo y mes. Sus filas muestran fecha, asesor, sede, estrellas, DNI, comentario, estado y ganancia, con acciones de edición, aprobación o rechazo. No se guardaron cambios ni se aprobaron registros.

## Flujo funcional y reglas visibles

### Asistencia

1. El administrador consulta el archivo de marcaciones actualmente asociado, su fecha de importación, el horario base y la tolerancia.
2. Revisa las solicitudes de corrección de asistencia. Cada solicitud puede aprobarse o rechazarse; la selección múltiple permite actuar sobre un conjunto. La opción de eliminar seleccionadas es destructiva y no se debe confundir con aprobar.
3. Usa las tarjetas para localizar tardanzas, faltas de entrada/salida y jornadas completas.
4. En la tabla diaria filtra por mes, persona/DNI, área, personal y fechas; puede subir un Excel o abrir la edición de una marcación.
5. La edición individual reúne fecha/persona, DNI, entrada y salida, más indicadores de ingreso justificado, salida justificada y día justificado. Guardar produciría una modificación; no se activó.
6. La pestaña Historial ofrece una vista separada de cambios/periodos previos. La beta conservará fecha, persona, valores anterior/nuevo, motivo, autor y estado sin eliminación física.

La interfaz legacy vincula el estado de la jornada con horas marcadas, tardanza, minutos extra y presencia de entrada/salida. Esta observación describe únicamente lo visible; la fórmula que implementará la beta está cerrada en [Decisiones cerradas para la beta](10_decisiones_cerradas_beta.md).

En la tabla se usan estados visuales como “A tiempo”, “Tarde”, “Sin salida”, “Falta entrada”, “Falta salida” y “Completo”. El resumen diferencia falta de entrada de falta de salida, de modo que una marcación incompleta no debe colapsarse en un único estado de “ausente”. El archivo importado puede representar muchas jornadas agrupadas por colaborador; no equivale a un alta manual por día.

### Sueldos

- La vista se consulta por mes visible y avisa si está abierto. La bandeja principal filtra por persona, área y población de personal; ofrece formato de descarga y exportación.
- La fila desglosa días pagables, tardanzas, penalidades, minutos extra, sueldo calculado, comisiones, total y estado de pago. Algunas filas muestran etiquetas de sueldo pendiente/primer sueldo y un estado separado para comisiones; los pagos se controlan por componente.
- Ver detalle abre un resumen por persona con bonos, descuentos y variables, además de acciones para editar bonos, quitar bono mensual, marcar sueldo pagado y marcar comisiones pagadas. Son escrituras financieras y no se ejecutaron.
- El detalle desglosa sueldo por horas normales y extra, tardanzas, salida anticipada, penalidades aprobadas, minutos tarde y días sin pago; la comisión se divide en fuentes (registros validados, puntualidad, bonos, tarjetas erróneas, llamadas, calificaciones y referidos). Incluye secciones plegables de descuentos y detalle de comisiones, tabla de cálculo día por día y total del mes.
- La segunda tabla corresponde a gratificaciones y expone ingreso, sueldo base, variable promedio, meses equivalentes, horas de sistema, gratificación base, régimen MYPE y total estimado. La descarga y el botón de pago masivo/borrado del mes requieren confirmación operacional antes de replicarse.

### Colaboradores

- La ficha tipo tarjeta agrupa datos personales de sistema, vínculo de usuario, cargo/área/sede, sueldo y variables, jornada, modalidad parcial y cuentas de depósito.
- En Ver/Editar el modal se desplaza verticalmente. Además de los campos de la tarjeta, permite vincular un usuario existente, ajustar acceso/rol, gestionar fecha de ingreso y fecha desde la que computa la cuenta, y mantener varias cuentas bancarias. Un historial por persona puede cargarse bajo demanda.
- La lista permite crear usuario, buscar, filtrar por área/estado/tipo de personal y actualizar. Registrar renuncia e inactivar son acciones con efecto laboral; no se probaron.

### Calificaciones

- Los indicadores resumen cantidad visible, pendiente, aprobada y ganancia aprobada; los gráficos resumen ranking por asesor y distribución por estrellas.
- La configuración de validez determina qué respuestas (DNI, comentario y asesor) deben estar completas para que una calificación con la puntuación indicada sea elegible al pago. El botón Guardar configuración afecta reglas globales y no se accionó.
- En la bandeja se combinan filtros por asesor/DNI/comentario, equipo, estrellas, estado, periodo y mes. Las filas pendientes presentan Editar, Aprobar y Rechazar; las decisiones impactan el estado y la ganancia, por lo que no se ejecutaron.

Capturas: [Asistencia superior](../archivo-historico/levantamiento_web_legacy/capturas/03_asistencia_top.png), [Asistencia inferior](../archivo-historico/levantamiento_web_legacy/capturas/03_asistencia_bottom.png), [edición de asistencia](../archivo-historico/levantamiento_web_legacy/capturas/02_asistencia_modal_edicion.png), [tabla de asistencia desplazada](../archivo-historico/levantamiento_web_legacy/capturas/02_asistencia_tabla_derecha.png), [Sueldos superior](../archivo-historico/levantamiento_web_legacy/capturas/04_sueldos_top.png), [Sueldos inferior](../archivo-historico/levantamiento_web_legacy/capturas/04_sueldos_bottom.png), [detalle de sueldo](../archivo-historico/levantamiento_web_legacy/capturas/04_sueldos_modal_detalle.png), [detalle de sueldo desplazado](../archivo-historico/levantamiento_web_legacy/capturas/04_sueldos_modal_detalle_scroll.png), [Colaboradores superior](../archivo-historico/levantamiento_web_legacy/capturas/05_colaboradores_top.png), [edición de colaborador desplazada](../archivo-historico/levantamiento_web_legacy/capturas/05_colaboradores_modal_edicion_scroll.png), [Calificaciones superior](../archivo-historico/levantamiento_web_legacy/capturas/06_calificaciones_top.png), [Calificaciones inferior](../archivo-historico/levantamiento_web_legacy/capturas/06_calificaciones_bottom.png).

## Brechas frente a ESQUEMA 9

- Asistencia calcula tardanza y extras, pero no presenta incidencias de uniforme/indisciplina que puedan hacer perder el bono mensual.
- Colaboradores soporta cargo, jornada y cuentas, pero no cartera bancaria asignada, calendario semanal, modalidad remota sin marcación ni cambios de puesto/sede con vigencia.
- El detalle de sueldo es amplio, aunque no muestra qué versión de regla produjo cada importe ni adjunta la evidencia origen.
- No se observó apelación/descargo, anulación del 100% de comisiones por fraude, penalidad porcentual 30/60/90%, ni descuento crítico fraccionado entre meses.
- Calificaciones aprueba estrellas y ganancia, pero no muestra todas las condiciones comerciales exigidas por el esquema para considerar una atención presencial pagable.

Detalle: [Comparación funcional con ESQUEMA 9](08_comparacion_con_esquema_9.md).
