# Sistema y reportes

## Administracion

Configuración central que alimenta sueldos, reportes, comisiones y vistas de colaboradores. En una página larga se agrupan parámetros generales de pago, bonos de jefatura/Safetypay, reglas de tarjetas comerciales, metas por sede, valores por cargo y penalidades de Atención al cliente. Las columnas visibles por cargo incluyen sueldo base, penalidad por tardanza, bono de puntualidad y bono por cuadre. No se cambiaron parámetros.

La pantalla también presenta controles de contraseña para administrador; no se interactuó con ellos. La réplica conservará la distinción visual entre grupos funcionales y explicará el efecto de cada valor dentro del patrón actual de una sola pantalla agrupada.

## Grupos por DNI

Administración de agrupaciones mediante tarjetas con nombre del grupo, DNI del jefe y DNIs miembros. Permite agregar/quitar grupos y guardar. La ayuda en pantalla indica que un DNI pertenece a un único grupo y que las calificaciones continúan asociándose por nombre. No se editaron grupos.

## Historial de cambios

Auditoría de los últimos cambios con actualización manual. Columnas observadas: fecha, usuario, módulo, acción, detalle y sede. Es una vista de trazabilidad, no una configuración de negocio; el levantamiento registra su existencia sin copiar eventos ni datos personales.

## Reportes

Generación de PDF con tipo de reporte (general financiero o por colaborador), mes y sede. Presenta los totales como campos de solo lectura y botón de descarga. Debajo muestra indicadores de clientes nuevos, efectivización, productividad, puntualidad y asistencia, distribuciones gráficas y resúmenes por sede y colaborador. No se descargó ningún reporte.

## Funcionalidad detallada

### Administración

Es la matriz de reglas de la que dependen pantallas de Personal, Operaciones, liquidaciones y reportes. Está organizada como una página única larga, no como un asistente:

1. **Parámetros generales de pago:** valores unitarios para registro válido, llamada aprobada, calificación aprobada y tarjeta errónea aprobada.
2. **Bonos de jefatura y SafetyPay:** incentivos por aprobar calificaciones, validar operaciones y aprobar penalidades; mínimo compartido de SafetyPay, bolsa compartida y bono de jefatura.
3. **Tarjetas comerciales:** porcentaje de comisión, comisión mínima y umbral de monto asociado a esa comisión.
4. **Metas SafetyPay por sede:** objetivo mensual para cada sede, usado en las tarjetas de progreso y reglas de bono compartido.
5. **Valores por cargo:** sueldo base, costo de tardanza por minuto, bono de puntualidad por defecto y bono por cuadre; la nota aclara que el valor individual editado de una persona no se pisa por el valor de referencia del cargo.
6. **Penalidades de Atención al cliente:** catálogo de conceptos con clave interna visible, monto y descripción. El texto indica que los nuevos reportes toman el monto vigente, mientras los reportes existentes conservan el importe original.
7. **Contraseña del administrador:** cambio separado con contraseña actual, nueva y confirmación.

Hay un control Guardar parámetros asociado a los cambios de configuración. No se modificaron parámetros ni contraseña. La beta usará como semillas únicamente los valores cerrados en `10_decisiones_cerradas_beta.md`; los demás valores visibles en capturas se conservan solo como evidencia visual.

### Grupos por DNI

- La pantalla conserva grupos con nombre, DNI del responsable y lista de DNIs miembros; permite quitar un grupo, agregar uno y guardar el conjunto.
- La ayuda indica unicidad de DNI entre grupos y aclara que las calificaciones continúan asociadas por nombre. Para la beta se tratará como agrupación organizativa para asignaciones/resúmenes, no como autenticación ni reemplazo de roles.
- El formulario acepta varios DNI en una misma lista. La beta exigirá DNI existente en `tb_usuario`, impedirá que un DNI pertenezca a más de un grupo vigente y mostrará el conflicto antes de guardar.

### Historial de cambios

- Muestra hasta los últimos 150 cambios en una tabla de fecha, usuario, módulo, acción, detalle y sede, con actualización manual.
- Es consulta de auditoría; los detalles pueden contener identidad o contexto de la operación. No copiar eventos literales, ni tratar esta pantalla como configuración de negocio.

### Reportes

- El selector Tipo de reporte cambia entre General financiero y Por colaborador. Mes y sede acotan el periodo y ámbito del PDF; los totales calculados son campos de solo lectura. La pantalla identifica si el mes está abierto.
- El reporte reúne datos de sueldo, comisiones, descuentos y total pagable con indicadores operativos: clientes nuevos, proporción efectivizada dentro de siete días, productividad/calificaciones, puntualidad y asistencia acumulada.
- La sección analítica presenta distribuciones de pagos, relación registro frente a operación y productividad por sede, seguidas de una tabla resumen por sede, tabla de productividad individual y resumen financiero por colaborador.
- Descargar reporte PDF es una salida de la vista; no se descargó durante el levantamiento. Para la beta, el puntaje será informativo y no afectará pagos; gráficos y tablas utilizarán la misma fuente consolidada de liquidación.

Capturas: [Administración superior](../archivo-historico/levantamiento_web_legacy/capturas/18_administracion_top.png), [Administración inferior](../archivo-historico/levantamiento_web_legacy/capturas/18_administracion_bottom.png), [Grupos por DNI](../archivo-historico/levantamiento_web_legacy/capturas/19_grupos_por_dni_top.png), [Historial de cambios](../archivo-historico/levantamiento_web_legacy/capturas/20_historial_cambios_top.png), [Reportes superior](../archivo-historico/levantamiento_web_legacy/capturas/21_reportes_top.png), [Reportes inferior](../archivo-historico/levantamiento_web_legacy/capturas/21_reportes_bottom.png).

## Brechas frente a ESQUEMA 9

- Administración configura montos simples, pero no vigencia, fórmula, condición, evidencia, aprobador, incompatibilidad o población elegible de una regla.
- El catálogo visible de penalidades es menor que el esquema: no incluye indisciplina, errores de Facturación, cierre diario, vouchers, descuadre, fraude ni porcentajes escalonados.
- Valores por cargo no incorpora cartera bancaria, descanso semanal, modalidad remota ni políticas especiales del área de Pagos.
- Historial registra acciones, pero no expone en columnas separadas valor anterior, valor nuevo, motivo y aprobación.
- Reportes consolida resultados, pero no permite reconciliar cada total con el concepto/versionado/evidencia que lo produjo.

Detalle: [Comparación funcional con ESQUEMA 9](08_comparacion_con_esquema_9.md).
