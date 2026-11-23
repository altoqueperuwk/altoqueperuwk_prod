# Operaciones

## Safetypay

La pantalla combina un bloque de metas por sede (progreso, monto y porcentaje), un total consolidado y una acción para abrir ajustes de metas. Incluye además una auditoría mensual que compara códigos e importes contra un Excel de transacciones. Más abajo se ve la captura/registro de códigos y una tabla con cliente, código de cliente, tarjeta, banco, código, monto, operación, colaborador, fecha y acciones. Hay controles para subir y descargar Excel y administrar filas; no se usaron.

## Tarjetas comerciales

Formulario de carga manual de operaciones comerciales. Los campos visibles cubren empresa/POS, número de tarjeta, entidad, DNI y datos de contacto del cliente, fecha, gestor, monto, banco, empresa destino y operación. La pantalla calcula/resume operaciones, monto, comisión y depósito; permite exportar Excel y lista registros en una tabla. Es una operación comercial distinta del registro simple de tarjetas erróneas.

## Referidos

Muestra un aviso de elegibilidad de comisión, cantidad de referidos visibles y comisión validada. Formulario: nombre, DNI, monto efectivizado, banco y notas; muestra un cálculo de comisión antes de guardar. La tabla incluye referido, DNI, quién lo subió, banco, monto efectivizado, comisión, estado, fecha de carga y notas, con controles de efectivización/eliminación y filtros por persona/equipo/estado/tiempo/mes. No se registraron ni eliminaron referidos.

## Llamadas

Indicadores de pendientes, aprobadas y rechazadas; formulario de llamada con DNI y nombre del cliente; bandeja con cliente, DNI, quién registró, fecha, comisión y estado. Los pendientes tienen acciones de aprobación/rechazo; hay filtros de búsqueda, estado, periodo y mes. La aprobación puede impactar la comisión del colaborador, por lo que no se accionó.

## Tarjetas erroneas

Registra tarjetas de terceros detectadas. La pantalla indica los estados pendientes/aprobadas/rechazadas y el efecto de aprobar. Formulario con DNI, nombre, fecha detectada, tipo y notas; tabla de tarjetas reportadas con detector, fecha, bono, estado y notas. Cuenta con filtros de búsqueda/estado/tiempo/mes y acciones de aprobación/rechazo. No se creó ningún reporte.

## Todos los Registros

Vista global con búsqueda por DNI o nombre, filtros de equipo/sede/mes/estado y paginación. La tabla observada contiene cliente, DNI, personal de atención, tipo, modalidad, fecha, estado, aprobación, plataforma, fecha de carga y notas; ofrece edición por fila. Para la beta se define como la consulta global de ingresos, operaciones y evidencias, no como una pantalla de métricas.

## Flujo funcional y acciones por opción

### Safetypay

- El bloque mensual muestra el avance frente a metas por sede y consolidado; cada sede presenta progreso y estado visual respecto de su objetivo. Ajustes de metas abre una configuración independiente.
- La auditoría mensual importa el reporte de transacciones y contrasta código de operación/código de cliente y monto. La pantalla describe la carga como un Excel de transacciones; no se subieron archivos ni se comprobó el algoritmo de conciliación.
- La tabla de códigos permite buscar por DNI/tarjeta/operación y filtrar por sede, periodo y mes. Presenta cliente, código de cliente, tarjeta, banco, código, monto, operación, colaborador, fecha y acciones de Editar/Eliminar; pagina resultados y permite Descargar Excel.
- La sección de carga/registro está debajo de las metas y auditoría. Las acciones de guardado, importación o edición no se probaron.

### Tarjetas comerciales

- Módulo descrito como carga manual para administración y jefaturas de sede; permite registrar una operación para contabilidad y exportar el resumen a Excel.
- El formulario captura empresa, POS, número de tarjeta, entidad, DNI, celular, apellidos/nombres, fecha, gestor, hora, código, correo, monto, porcentaje, banco de salida, empresa destino y número de operación. Incluye la casilla “Sin salida de pago”. Comisión y depósito aparecen calculados/mostrados en el formulario, junto con tarjetas de totales del periodo filtrado.
- La lista separada permite buscar por DNI/nombre/operación y filtrar por mes, banco y rango Desde/Hasta. Su tabla supera el ancho disponible: hay que poder desplazarse horizontalmente para consultar datos y acciones finales.
- Guardar registro y Exportar Excel son acciones distintas: el primero crea una operación, el segundo genera un archivo a partir de la vista/lista.

### Referidos

- El formulario exige nombre, DNI, monto efectivizado y banco; notas son opcionales. Antes de guardar presenta un cálculo de monto base y comisión referido.
- La bandeja admite búsqueda por DNI/nombre/usuario, equipo, estado, antigüedad/periodo y mes. Cada fila incluye quién lo registró, banco, monto, comisión, estado, fecha y notas.
- Los estados distinguen validación y pendientes. Agregar efectivización registra un nuevo hito/monto de un referido ya ingresado; se muestra historial/cantidad de efectivizaciones del referido. Eliminar borra un registro. La bandeja pagina resultados. No se accionaron porque cambian la base de pagos.
- El aviso restringe la comisión: no aplica a pagos de tarjeta, tarjetas comerciales ni personas con una comisión distinta del 1%. Para la beta se aplicará 0.40% sobre la primera operación efectivizada elegible bajo tasa general de 1%, atribuida al primer colaborador que registró el referido.

### Llamadas

- El alta captura DNI y nombre del cliente y genera una llamada pendiente de revisión. Los indicadores separan pendientes, aprobadas y rechazadas.
- La bandeja filtra por DNI/cliente/usuario, estado, antigüedad y mes; cada fila muestra quién registró, fecha, comisión y estado. Pendientes tienen Aprobar/Rechazar; al aprobar se refleja una comisión para el colaborador, por lo que la decisión es financiera.
- El texto de la pantalla indica un abono de S/ 0.20 por llamada aprobada. Este será el valor inicial versionado de la beta y podrá cambiar desde Configuración para periodos futuros.

### Tarjetas erróneas

- Permite registrar detección de tarjeta de tercero con DNI/nombre de cliente, fecha, tipo y notas/evidencia contextual. La pantalla presenta los contadores de pendientes, aprobadas y rechazadas.
- La tabla conserva detector, fecha, bono, estado y notas. Aprobar genera el bono descrito en la interfaz; Rechazar resuelve el caso sin otorgarlo. Una fila resuelta no ofrece las mismas acciones que una pendiente.
- En la captura el texto indica S/ 10 al sueldo por aprobación; Administración presenta un parámetro para esta bonificación. Este será el valor inicial versionado para la detección aprobada de una tarjeta de tercero.

### Todos los Registros

- Es un registro global de clientes, no una vista de métricas. Filtra por DNI/nombre, equipo, sede, mes, tipo, aprobación y fechas Desde/Hasta.
- La tabla diferencia tipo (por ejemplo Registro/Operación), modalidad (Virtual/Presencial), progreso/estado, estado de aprobación, plataforma de origen y fecha de carga. Editar abre el mantenimiento individual; no se inspeccionó su formulario ni se guardó nada.
- Las columnas caben casi exactamente en el ancho probado; la captura del extremo derecho confirma la presencia de la acción Editar.

## Dependencias que se ven en la interfaz

Varios flujos de Operaciones alimentan comisiones/bonos y también reaparecen como pendientes o resultados en Sueldos, Cierre mensual y Reportes. En la beta, una aprobación crea una línea trazable en la liquidación abierta; solo pasa a pago después de aprobar la liquidación y nunca modifica un periodo cerrado sin reapertura o ajuste compensatorio.

Capturas: [Safetypay superior](../archivo-historico/levantamiento_web_legacy/capturas/07_safetypay_top.png), [Safetypay inferior](../archivo-historico/levantamiento_web_legacy/capturas/07_safetypay_bottom.png), [Tarjetas comerciales superior](../archivo-historico/levantamiento_web_legacy/capturas/08_tarjetas_comerciales_top.png), [tabla comercial desplazada](../archivo-historico/levantamiento_web_legacy/capturas/08_tarjetas_comerciales_horizontal_right.png), [Referidos superior](../archivo-historico/levantamiento_web_legacy/capturas/09_referidos_top.png), [Referidos inferior](../archivo-historico/levantamiento_web_legacy/capturas/09_referidos_bottom.png), [Llamadas superior](../archivo-historico/levantamiento_web_legacy/capturas/10_llamadas_top.png), [Tarjetas erróneas superior](../archivo-historico/levantamiento_web_legacy/capturas/11_tarjetas_erroneas_top.png), [Todos los Registros superior](../archivo-historico/levantamiento_web_legacy/capturas/12_todos_los_registros_top.png), [Todos los Registros extremo derecho](../archivo-historico/levantamiento_web_legacy/capturas/12_todos_los_registros_horizontal_right.png).

## Brechas frente a ESQUEMA 9

- SafetyPay muestra metas y auditoría, pero no las condiciones de elegibilidad/reparto de la bolsa ni el candado de calidad del jefe.
- Llamadas, calificaciones y reportes se manejarán como evidencias manuales aprobables mientras no exista integración con Pancake; cada alta guardará origen, responsable y referencia externa cuando esté disponible.
- Todos los Registros distingue modalidad/plataforma, pero no liquida explícitamente TikTok Live con tarifa por cargo.
- No existen flujos específicos para innovación, operación extra, recuperación de cliente inactivo o video viral.
- La detección de errores y penalidades no muestra como una sola transacción el bono de quien reporta y el descuento de quien cometió el error.

Detalle: [Comparación funcional con ESQUEMA 9](08_comparacion_con_esquema_9.md).
