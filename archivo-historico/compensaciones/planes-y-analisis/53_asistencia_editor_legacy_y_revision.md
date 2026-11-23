# Asistencia: editor compacto y revisión

## Ajuste de interfaz del 9/10/2026

Por solicitud del usuario, el editor queda con los mismos campos básicos de la captura legacy. Se quitaron Motivo, Más opciones, Estado del día, Observación y texto explicativo. Guardar sigue creando una solicitud para revisión: se envía una descripción automática de edición, sin atribuir un motivo personal al solicitante. Los valores anteriores y pedidos permanecen en el historial existente. Observación no se envía, por lo que se conserva la existente. El estado se deriva de las horas cuando cambian; las tres justificaciones siguen independientes. Sin cambios SQL ni de permisos.

Verificado por DOM abriendo Andrea (10/10) sin guardar ni modificar datos. Captura: archivo-historico/outputs/asistencia-editor-qa/modal-legacy-simple.jpg. Nuevas pruebas de componente cubren campos visibles, guardado sin motivo manual, conservación de observación y error del servidor. Esta sección sustituye las referencias a campos avanzados del diseño anterior descrito abajo.

Fecha local: 8 de octubre de 2026. Solo desarrollo.

## Cambios

- Editor compacto inspirado en la captura legacy: persona, fecha y DNI de referencia; entrada y salida; ingreso, salida y día justificados.
- Motivo obligatorio para trazabilidad. Estado y observaciones avanzadas en sección desplegable.
- Las justificaciones se guardan por separado. No se infieren exoneraciones monetarias ni reglas de planilla.
- Bandeja de solicitudes paginada, con actual, cambio pedido y solicitante. Ya no se limita a cinco registros.
- Solo administrador puede resolver solicitudes de otro usuario. Se conserva el bloqueo de autoaprobación.
- Los errores RPC se convierten en mensajes legibles. La consulta fallida muestra una alerta persistente.
- SQL aplicado a desarrollo: tres columnas booleanas en jornada y en su historial; reemplazo de las tres funciones de solicitudes. No se ejecutaron DROP.

## DOM autenticado

1. Se cerró la sesión de administrador y se ingresó con jefe_lince mediante el formulario.
2. Se detectó que el acceso al menú no equivalía a permisos de compensaciones: no existía registro en tb_compensacion_acceso.
3. Con confirmación expresa del usuario se habilitó únicamente ASISTENCIA, SEDE Lince, consultar/registrar/editar. Aprobar/revisar/pagar/cerrar/configurar permanecen deshabilitados. No se cambiaron roles ni credenciales.
4. Jefatura consulta 12 jornadas de seis personas de Lince; no se muestran las jornadas de Sur.
5. Desde Editar se creó una solicitud de prueba para Laura, 10/10/2026: salida 18:06 a 18:00 y salida justificada.
6. Se verificó la solicitud pendiente en la bandeja, con Danna como solicitante; la jornada original conserva salida 18:06. Aprobar y Rechazar están deshabilitados para jefatura.
7. Se ingresó como johnsmendoza (Administrador) mediante el formulario autocompletado, sin extraer credenciales. Se aprobó por DOM la solicitud 7 de Laura: salida 18:00, salida justificada y cero minutos extra. Consulta posterior confirma solicitante 15, revisor 1, versión 2 y salida anterior 18:06 conservada en valores_actuales.
8. Se volvió a ingresar como jefe_lince y se creó una solicitud ficticia de rechazo para Franco (10/10): salida pedida 17:00; la jornada sigue 09:00 a 18:00 y jefatura no puede resolver.
9. Con las credenciales aportadas por el usuario se ingresó como administrador@atk.com. Se detectó tb_usuario.id=20 activo con rol Administrador pero auth_user_id nulo. Tras confirmación explícita se vinculó únicamente ese usuario con la cuenta Auth del correo exacto, comprobando que no estuviera vinculada a otra persona. Sin cambios de rol ni contraseña.
10. La misma sesión consultó correctamente tras actualizar. Se rechazó por DOM la solicitud 12 de Franco; backend confirma estado RECHAZADA, solicitante 15, revisor 20 y versión de jornada 1 intacta. Salida original 18:00 conservada. La solicitud dejó la bandeja pendiente.
11. Se deja la sesión administrador iniciada. Permanecen dos solicitudes anteriores de prueba (Junior y Matías), no resueltas en este recorrido.
12. Durante el filtro se detectaron filas vacías por AnimatePresence en modo wait aplicado a múltiples filas. Se cambió a sync en DataTable, se añadió prueba de regresión de reemplazo de resultados y se comprobó por DOM que las filas de Laura vuelven a mostrarse. Captura final: archivo-historico/outputs/asistencia-editor-qa/resultado-aprobado.jpg.

Capturas: archivo-historico/outputs/asistencia-editor-qa/modal-jefatura.jpg y solicitud-jefatura.jpg.

## Verificación

- TypeScript sin errores.
- Suite de asistencia con pruebas de tiempos, cambios de estado, justificaciones y mensajes de acceso denegado.
- Prueba integral de backend ampliada para solicitud por jefe de sede y aprobación por administrador, dentro de transacción con rollback.
- La prueba de lectura del archivo original depende de su variable de entorno y puede quedar omitida.
- Reejecución del 8/10: 53 pruebas pasaron, 2 omitidas. Incluye backend con rollback; no equivale a aprobación por DOM.

## Pendiente

- Aprobación y rechazo por DOM completados en desarrollo, con separación entre solicitante y revisor.
- Confirmar con cliente el efecto económico de ingreso/salida/día justificados antes de modificar descuentos o pagos.
