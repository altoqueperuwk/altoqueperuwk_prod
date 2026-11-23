# SafetyPay: Meta y Chats de Jefatura

Regla aprobada: **100% de meta mensual + ausencia de descuido de chats confirmada**.

- No evaluar cuotas de mensajes/respuestas, tolerancia de 10–15 mensajes ni «filtrado».
- Mantener el importe configurado, revisión independiente, evidencia, comentario y un bono por mes.
- Un reporte de abandono pendiente mantiene **En Revisión**; no anula el evento.
- Abandono confirmado: **No Aplica**. Rechazado/anulado/borrador: no bloquea.
- Los hechos se atribuyen a la sede responsable y mes registrado de la incidencia. Se consideran los tipos existentes ATC_ABANDONO_CHAT y JEFE_ABANDONO_SOLIDARIO; no se infiere descuido desde texto libre u otros errores.
- La declaración del revisor también debe cubrir hechos externos al registro. No existe aquí lectura automática de conversaciones de Pancake.
- El panel distingue meta pendiente, revisión de chats pendiente, habilitado, en revisión y no aplica.
- Si aparece una incidencia después de la aprobación, se retiene/excluye el bono todavía no liquidado al simular. Se conserva el estado y el historial del evento; no se modifica una liquidación ya pagada.

## Instalación y Verificación

Orden: helper de SQL70; funciones afectadas de SQL27, SQL30 y SQL53. No ejecutar archivos completos para instalar solo estas funciones.

Ejecutor: refactorizacion_compensaciones/scripts/meta-sede-chats-development.cjs. Por defecto verifica y revierte. Para aplicar en desarrollo exige --apply --verified-report <report.json> de una ejecución aprobada con fuentes idénticas. Guarda definiciones y ACL previas; revierte los datos y permisos temporales de prueba.

La firma RPC existente conserva los parámetros antiguos de cuota/calidad como opcionales ignorados por compatibilidad. El frontend envía únicamente la confirmación de chats; no simula haber cumplido las condiciones retiradas.

Sin cambios de tablas, tarifas, accesos de producción ni registros económicos históricos.

## Solicitar Revisión y Consultar Resultado

Los dos botones están dentro del panel Meta Sede:

- Solicitar Revisión del Bono abre un modal con motivo obligatorio y enlace HTTPS de sustento opcional. Usa el mes del panel y el beneficiario autenticado; no solicita seleccionar personas.
- Solicitar crea y envía el evento existente en una sola transacción. Impide solicitudes duplicadas en curso y conserva la revisión independiente.
- Resultado abre un modal con solicitudes propias del mes, motivo, estado y respuesta real del revisor, con fecha y paginación.
- Después de enviar se abre Resultado. Un mes sin solicitudes muestra un estado vacío; un error de consulta permite reintentar.

SQL71 incorpora f_post_compensacion_meta_sede_revision y f_get_compensacion_meta_sede_revisiones. Su ejecutor de desarrollo es meta-sede-revision-development.cjs: verifica con rollback por defecto; aplicar requiere un informe previo aprobado y las mismas fuentes.
