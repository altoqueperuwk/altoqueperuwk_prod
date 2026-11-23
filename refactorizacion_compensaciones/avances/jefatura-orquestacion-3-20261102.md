# Jefatura: Bloque 3 — Bonos y Resultados Propios

Fecha: 02/11/2026. Implementado en desarrollo. No acredita despliegue en producción ni aprobación de políticas económicas pendientes.

## Cambios

- **Dashboard:** la entrada de Resumen presenta los resultados económicos propios mediante el Dashboard personal existente. No suma las comisiones del equipo al supervisor. La vista `?vista=responsabilidades` conserva las tareas y referencias configuradas, separadas de los importes obtenidos. Centro de Trabajo conserva los accesos autorizados.
- **Liderazgo:** seguimiento y cálculo confirmado usan el mismo equipo ATC explícito, con vigencia mensual y laboral. Compartir sede no asigna personas. Se conserva el mes fuente anterior y la tarifa por unidad del motor existente; no se resolvió por inferencia una nueva política de monto global. La vista diaria sigue siendo provisional y muestra persona, causa y fecha. Una incidencia pendiente no confirma pérdida; una confirmada afecta el aporte de esa persona. El cálculo no equivale a pago.
- **Innovación:** Jefatura registra su propuesta propia usando el mismo RPC atómico e idempotente que ATC. La fecha exige asignación de Jefatura vigente. Borrador/envío conservan identidad; un reintento no duplica el evento ni su revisión. Guardar no aprueba ni paga. Administración no puede suplantar al solicitante mediante este RPC y el solicitante no puede aprobar su caso. Se conserva la validación independiente de implementación/evidencia económica existente.
- **TikTok Live:** se conserva captura privada al registrar cliente nuevo y conversión por operación pagada dentro de 168 horas. Consultas, agregados y lectura de capturas aplican equipo explícito a la fecha del registro. El propio cliente sigue bajo su registrador. La cuota manual ya estaba retirada en SQL58; no se reintrodujo ni se simuló una integración externa. Una reversa retira la habilitación del seguimiento.
- **Meta SafetyPay:** se conserva la meta conjunta de sede y la política vigente del 100% con revisión de descuido de chats; no se añaden cuotas de mensajes, respuestas, margen ni filtrado. Se verificó solicitud propia pendiente, consulta del resultado, rechazo de duplicado y bloqueo de autoaprobación. El formulario de operaciones y sus permisos de pendiente siguen compartiendo el motor instalado en el bloque 2.
- **Responsabilidades:** los contadores de equipo y correcciones usan miembros explícitos. Las revisiones excluyen registros propios, creados por el jefe o con el jefe como responsable.

## Servidor y Evidencia

SQL85 contiene seis funciones actualizadas, permisos explícitos de los RPC afectados y la consulta generadora de DROP al final. No contiene ALTER TABLE, DROP COLUMN, cambios de tarifas, nuevas relaciones reales de equipo ni pagos.

- Instalación de desarrollo: `ejecuciones/jefatura-bloque-3-sql85-2026-11-02T21-29-46-213Z/resultado.json`. Preflight aprobado antes de instalar; definiciones/ACL previas respaldadas en la misma carpeta.
- Verificación ampliada: `ejecuciones/jefatura-bloque-3-sql85-2026-11-02T21-32-21-723Z/resultado.json`: diez escenarios aprobados, mismo SHA256 de SQL85, todos los fixtures revertidos. El caso ampliado distingue uniforme pendiente frente a confirmado, sin crear una política de descuento.
- Reproducible: `scripts/jefatura-bloque-3-development.cjs`. Sin argumentos prueba y revierte; `--apply` instala solo las funciones después del preflight en el destino fijado de desarrollo.
- Las capturas de prueba son metadatos sintéticos de Storage dentro de la transacción. Esto verifica autorización en PostgreSQL, no acredita una subida de bytes ni una prueba por navegador.

## Verificación de Frontend

- Regresión final de Compensaciones: **973 aprobadas, 14 omitidas, cero fallos**. Reporte: `tmp/jefatura-bloque-3-regression-final.json`.
- Verificación focalizada de Innovación, Liderazgo, TikTok y las entradas de Jefatura/Facturación: **57 aprobadas, cero fallos**. Reporte: `tmp/jefatura-bloque-3-targeted.json`.
- El primer pase amplio detectó una dependencia de Router añadida a todos los perfiles y fallos transitorios bajo carga. Se aisló el uso de parámetros a la entrada de Jefatura; los casos afectados y el pase completo final quedaron aprobados. No se aumentaron timeouts ni se omitieron pruebas para obtener ese resultado.
- TypeScript y compilación Vite aprobados después del ajuste final. Persiste el aviso existente de tamaño de chunks.

## Límites para Cierre

1. Administración debe confirmar equipos reales y vigencias. No se rellenaron por coincidencia de sede ni con fixtures.
2. Continúan las precisiones económicas abiertas del plan del rol: primer hecho/recurrencia y cronología de uniforme/indisciplina, política final de Liderazgo y adjudicación mensual. No se modificó SQL65 ni se certificó su política histórica.
3. Pancake sigue sin fuente disponible; no se fabricó una integración. La evidencia manual no representa una sincronización.
4. La revisión autenticada por DOM, teclado, móvil y temas permanece pendiente: el navegador integrado no está disponible (`browser.user is unavailable`). Pruebas de componentes y RPC no equivalen a revisión visual.
5. Producción no fue modificada. El despliegue y las decisiones económicas requieren su cierre correspondiente.
