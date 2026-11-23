# Atención al Cliente: conceptos, consultas y trazabilidad

23/10/2026. Implementación en desarrollo. Producción sin cambios.

## Entrega

- Los diez menús de bonos/comisiones usan los nombres solicitados del esquema ATC. La personalización solo se aplica al rol ATC; administración conserva sus nombres. Los enlaces largos de Compensaciones admiten varias líneas sin altura máxima ni truncamiento.
- Tardanza es una consulta propia independiente, derivada del permiso ya existente de Puntualidad. Muestra fecha, entrada programada/real y minutos desde el cálculo actual de asistencia.
- Los siete descuentos se consultan por separado desde el menú que ya contiene Mi sueldo. Son vistas de lectura del propio responsable, con mes y paginación. No se habilita Incidencias ni se conceden permisos administrativos. Se excluyen borradores y solo se muestra importe cuando está aprobado/liquidado.
- Bono Colaborador del mes tiene dos tablas personales con paginación independiente: atenciones respaldadas por operaciones y respuestas por estrellas. No expone ranking ajeno ni elige ganador. La validación administrativa y las dos modalidades económicas existentes no cambian.
- Seguridad tarjeta, Atención Presencial Calificada, Referido y TikTok Live permiten completar operación y conversación desde su detalle/historial mientras estén pendientes/borrador. Registro Nuevo y efectivización solicita la conversación al vincular la atención. Operaciones pagadas: Efectivización, POS, Link Pago y Pago de deuda.
- La operación y su DNI se verifican contra la fuente operativa vigente. Se preservan las referencias de otro evento/cliente, las operaciones ya vinculadas y los períodos cerrados. El enlace HTTPS a Pancake se guarda como evidencia aportada por el usuario; **no hay una integración API que certifique la conversación o su contenido**.
- Aprobar esos bonos ATC exige operación pagada del cliente y referencia de conversación. Las aprobaciones anteriores no se recalculan ni se modifican retroactivamente. Los pendientes históricos sin trazabilidad deben completarla antes de aprobación.
- Vincular una operación no cambia tarifas, no crea una segunda comisión y no amplía la elegibilidad económica del Referido. Sus restricciones previas y validación administrativa siguen aplicándose, aunque la evidencia operativa admita los cuatro servicios.
- Consultas nuevas: tablas compactas, encabezados en mayúsculas/minúsculas, celdas pequeñas, mes con MonthPicker y DNI sin pill. Consultas de sueldo e incidencias administrativas existentes conservadas.

## Backend y despliegue

Solo se instaló `f_private_compensacion_atencion_operacion` de 44, las cinco funciones de 52 y `f_post_tb_compensacion_evento_resolver` de 27. Sin ALTER TABLE, DROP COLUMN, modificaciones de cuentas o permisos, premios, sueldos ni pagos reales. No ejecutar archivos completos 27/44 para esta actualización.

Ejecutor: `scripts/atc-conceptos-development.cjs`. Exige destino development, prueba dentro de BEGIN/ROLLBACK y solo instala con `--apply-development`. Genera respaldo de definiciones/ACL en `ejecuciones/atc-conceptos-backup-*` y notifica recarga de esquema de PostgREST. No modifica funciones de Operaciones.

Los SELECT finales de los SQL generan sentencias DROP informativas; el ejecutor no las ejecuta.

## Verificación

- Suite dirigida de siete archivos: 90 pruebas correctas. Incluye consultas nuevas, dos tablas/paginación, menú derivado de permisos, ATC sin administración, vinculación en UI y estados inmutables; regresiones de sueldo, otros bonos, referidos y atenciones.
- Otras tres suites de calificaciones, servicio de evidencias e historial del referido: 30 pruebas correctas.
- TypeScript y build correctos. Vite advierte bundles grandes; no es un fallo de compilación.
- PostgreSQL: 14 consultas personales (dos ATC × siete descuentos), allowlist, límites de paginación, operación inexistente, URL no HTTPS, rechazo de aprobación sin evidencia, vinculación positiva, idempotencia, conversación inmutable, estado rechazado, DNI con contrato de Referido, aislamiento entre cuentas y ACL. Eventos sintéticos revertidos; no se aprobó un evento real ni se modificó una operación real.
- Servidor Vite activo en 127.0.0.1:5173.
- **DOM/capturas no verificados**: el acceso del navegador fue rechazado por la política de herramientas de esta sesión. No se recurrió a otro navegador ni a mecanismos alternativos para eludir el bloqueo. Queda pendiente revisar visualmente con una sesión ATC autorizada.

## Límites

No se certifica paridad económica completa con el PDF ni integración automática con Pancake. La selección mensual puede seguir pendiente de asistencia/validación administrativa. No se reabrieron sueldos cerrados ni se alteraron decisiones económicas de personas.
