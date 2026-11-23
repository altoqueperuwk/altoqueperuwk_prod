# Control

## Reportes de penalidad

Flujo entre sedes para reportar errores de Atención al cliente y solicitar decisión de la sede responsable. Tiene indicadores de recibidos pendientes, enviados pendientes, aprobados y rechazados. Las pestañas son Recibidos, Enviados, Nuevo reporte e Historial. La lista admite filtros de cliente/DNI/trabajador, mes, sede, estado, trabajador y tiempo; columnas visibles: cliente, trabajador, penalidad, motivo, remitente, estado y fecha. Se inspeccionó el formulario de Nuevo reporte sin enviarlo.

## Auditoría de pagos

Bandeja de errores reportados por Pagos que requieren decisión de la jefatura de sede. Muestra pendientes, aprobadas, regla de bono por reportar y descuento aplicable. Tabla por asesor, error reportado, remitente, jefa responsable, estado y fecha, con búsqueda y filtro mensual. Las solicitudes aprobadas se describen como aplicadas al cierre.

## Cierre mensual

Permite elegir mes, actualizar la información y descargar PDF. Resume estado abierto/cerrado, sueldos, comisiones, referidos y total general; presenta pendientes antes de cerrar y un resumen de dinero. El detalle congelable muestra colaborador, cargo, sueldo, bono, descuentos, comisión, referidos y estado de pagos. El control “Cerrar mes” puede quedar bloqueado hasta completar pagos; no se intentó cerrar el mes.

## Archivo mensual

Vista de consulta fuera del flujo diario. El texto actual pide cargar un **JSON archivado del mes** generado desde “Archivar y limpiar mes” y luego ofrece visualizarlo. No se observó soporte explícito para Excel en esta pantalla; no se cargó archivo.

## Alertas

Centro de alertas para clientes que requieren atención. Incluye selección de mes, tarjetas para registros y llamadas pendientes, avisos de urgencia por antigüedad, categorías de día 6/expirados/duplicados y tabla de registros con información de operación y responsable. Las tarjetas orientan a las colas correspondientes; no se abrió ni modificó ningún registro.

## Flujo funcional y dependencias

### Reportes de penalidad

- Recibidos sirve para resolver reportes dirigidos a la sede activa; Enviados permite seguir los casos emitidos por el equipo; Historial conserva los ya resueltos; Nuevo reporte inicia un caso entre sedes.
- Para crear el reporte se seleccionan sede destino, trabajador de esa sede y categoría de penalidad, y se registran DNI/nombre del cliente y contexto/evidencia en texto. El formulario bloquea el envío mientras falten requisitos.
- El flujo tiene al menos dos lados (emisor y sede responsable). Los indicadores separan lo que espera decisión de lo enviado que queda bloqueado hasta recibir respuesta. Aprobar/Rechazar implica una decisión de personal y potencial efecto en descuentos; no se ejecutó.

### Auditoría de pagos

- La vista está dirigida a errores reportados por el área de Pagos que la jefatura responsable debe decidir. Búsqueda por asesor/motivo/reportante y selector de mes acotan la cola.
- Los KPI distinguen solicitudes pendientes/aprobadas y explicitan incentivo al reportante y descuento asociado al error. En la beta, la aprobación generará movimientos vinculados para reportante e infractor; cualquier corrección se realizará mediante reversa o ajuste compensatorio, sin eliminar el evento original.

### Cierre mensual

- El usuario elige un mes, actualiza el cálculo y puede descargar un PDF del resumen. Antes del cierre se muestran por separado pendientes de registros, referidos, solicitudes de asistencia, sueldos sin marcar pagados y comisiones sin marcar pagadas.
- El resumen financiero desglosa bonos incluidos, descuentos/penalidades y total a pagar. La tabla de detalle por persona separa sueldo, bono, descuento, comisión y referidos y conserva estados de pago.
- El cierre puede estar bloqueado si los sueldos y comisiones no están marcados como pagados. Cerrar mes es una operación crítica: congela el periodo y el detalle, y no se accionó. El bloqueo mostrado es condición de interfaz, no una validación de backend comprobada.

### Archivo mensual

- No es un archivo de carga genérica ni un Excel de operaciones: pide un archivo JSON previamente generado desde “Archivar y limpiar mes”. Al seleccionarlo, la finalidad visible es recuperar/visualizar un periodo fuera del flujo diario.
- Para la beta, el JSON tendrá versión de esquema, validación previa y mensajes de error por incompatibilidad. Su carga será exclusivamente de lectura para visualizar un snapshot archivado y nunca restaurará ni sobrescribirá datos vivos.

### Alertas

- Selector mensual con contadores de registros y llamadas pendientes, un aviso de urgencia y pestañas de registros próximos al vencimiento (Día 6), expirados y duplicados.
- La tabla identifica cliente, DNI, responsable, fecha de registro, antigüedad, modalidad y plataforma. El propósito es priorizar revisión dentro del plazo de efectivización; la captura muestra que el aviso destaca el día previo al vencimiento de siete días.
- Las pestañas cambian el conjunto listado. Para la beta, Alertas será un centro de seguimiento de solo lectura con enlaces a la bandeja filtrada correspondiente; no corregirá ni efectivizará registros directamente.

## Cautela funcional

Reportes de penalidad y Auditoría de pagos son flujos de aprobación; Cierre mensual consolida resultados y archiva un periodo. Son distintos niveles del proceso, aunque comparten pendientes y efectos económicos. No asumir que aprobar en una bandeja marca automáticamente el pago o cierra el mes.

Capturas: [Penalidades recibidos](../archivo-historico/levantamiento_web_legacy/capturas/13_penalidad_top.png), [formulario de nuevo reporte](../archivo-historico/levantamiento_web_legacy/capturas/13_penalidad_nuevo_reporte.png), [Auditoría de pagos](../archivo-historico/levantamiento_web_legacy/capturas/14_auditoria_pagos_top.png), [Cierre mensual superior](../archivo-historico/levantamiento_web_legacy/capturas/15_cierre_mensual_top.png), [Cierre mensual inferior e historial](../archivo-historico/levantamiento_web_legacy/capturas/15_cierre_mensual_bottom.png), [Archivo mensual](../archivo-historico/levantamiento_web_legacy/capturas/16_archivo_mensual_top.png), [Alertas superior](../archivo-historico/levantamiento_web_legacy/capturas/17_alertas_top.png), [Alertas inferior](../archivo-historico/levantamiento_web_legacy/capturas/17_alertas_bottom.png).

## Brechas frente a ESQUEMA 9

- Penalidades y Auditoría de pagos cubren aprobaciones básicas, pero no apelación, anonimato, autoaprobación, reversa ni adjuntos de evidencia visibles.
- El cierre bloquea por pendientes y pagos, pero no muestra la doble aprobación del periodo ni un diff formal de reapertura.
- No se observan las sanciones de fraude, porcentajes 30/60/90%, saldo de pérdida crítica ni cuotas de descuento entre meses.
- Archivo mensual depende de JSON manual; falta una navegación integrada y segura de snapshots/versiones del cierre.

Detalle: [Comparación funcional con ESQUEMA 9](08_comparacion_con_esquema_9.md).
