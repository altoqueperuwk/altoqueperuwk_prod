# ATC — Orquestación 3 de 3

Fecha: 02/11/2026. Implementación local y SQL81 instalado **solo en desarrollo**. Este informe distingue cierre de desarrollo, pruebas y aceptación pendiente. [Plan del rol](../../archivo-historico/compensaciones/plan-implementacion-20261031/roles/01-atencion-al-cliente.md) · [Tres bloques](../../archivo-historico/compensaciones/plan-implementacion-20261031/roles/atc-tres-bloques.md).

## Referidos

- Se conserva declaración propia, validación posterior y trazabilidad sobre el mismo caso. Se confirma ID del referido e ID del evento antes de mostrar éxito.
- Se conserva la clave ante fallo de transporte/reintento. Una respuesta posterior al desmontaje no limpia el formulario ni notifica a la sesión siguiente.
- Se retiró la comisión estimada fija `0.004` del formulario. Muestra monto declarado y comisión pendiente de validación; el importe real proviene del servidor/configuración.
- El aviso de cliente inexistente indica registrarlo primero en Registro de Clientes, conforme al requisito actual de la RPC. El servidor continúa siendo la validación final.
- Prueba real de desarrollo: cliente inexistente rechazado, declaración y reintento únicos, autoaprobación denegada, historial ajeno denegado, revisión administrativa con operación elegible y conversación vinculadas, doble aprobación rechazada y reversión con historial. Todo terminó en ROLLBACK.
- Guardar no aprueba; validar no significa desembolsar Sueldos. La conversación de Pancake puede aportarse como vínculo manual: no equivale a integrar su API.

## Llamadas y Tarjetas Erróneas

- Esperan identidad antes de consultar. Cambiar usuario, perfil o tarea reinicia registros, permisos, formulario y detalle seleccionado.
- Actualizar vuelve a consultar permisos de captura y permite recuperarse de un fallo sin recargar la sesión.
- Capturas y sustento no confirman éxito ante una respuesta vacía/incompleta. Respuestas de formularios desmontados no notifican ni actualizan la sesión posterior.
- Se preservan claves idempotentes, evidencia HTTPS, consulta propia, validación de DNI/operación y revisión por tercero. El intento de tarjeta bloqueado puede tener sustento sin operación; las notas no sustituyen evidencia.
- Guardar mantiene etiqueta corta e icono Untitled UI, con el mismo patrón de paneles, filtros, tabla compacta y acciones con tooltip aprobado.
- Pruebas reales de registro con evidencia y reintento único ejecutadas con RPC autenticadas. Pruebas PostgreSQL en memoria verifican atomicidad, permisos, evidencia inválida, operación ambigua/ajena/eliminada y períodos cerrados.

## Propuesta de Innovación

- Formulario propio conserva Usuario, Título, Descripción y Fecha, sin reintroducir enlace de evidencia. Borrador/Guardar mantienen distribución compacta.
- Nueva RPC `f_post_compensacion_atc_innovacion_registrar`: atribuye al ATC autenticado; no recibe un beneficiario alternativo. Título y descripción obligatorios, fecha sin hora manual y hora calculada en Lima.
- Alta y envío en una transacción. La clave por usuario evita crear dos propuestas ante una respuesta perdida; igual clave con otro contenido se rechaza. Borrador puede enviarse conservando su evento.
- El frontend conserva campos y clave ante error; no encadena un alta y un envío de resultado incierto. Los otros perfiles mantienen su flujo existente.
- No aprueba, implementa ni liquida el beneficio. Se mantienen la revisión administrativa y la comprobación de implementación del contrato 77.
- SQL81 no modifica tablas, tarifas, roles ni menús. Instala una función pública autenticada; el contexto existente exige permiso y colaborador vigentes.

## Verificación

- `npm run build`: correcto; persiste advertencia de tamaño de chunks de Vite sin bloqueo.
- Regresión conjunta de Compensaciones y Atención: **963 pruebas aprobadas, 14 omitidas y 0 fallidas**, sobre 130 archivos evaluados. Reporte completo en `tmp/atc-bloque-3-vitest-final.json` y resumen durable en `avances/atc-bloque-3-pruebas-resumen.json`. Las pruebas omitidas no se cuentan como aprobadas.
- 27 pruebas PostgreSQL en memoria aprobadas: 17 de trazabilidad de contacto/tarjeta y 10 de Innovación/revisión/implementación/motor.
- 17 escenarios con PostgreSQL real de desarrollo, fixtures revertidos: 6 de SQL81, 6 de Referidos y 5 de trazabilidad/Pancake/ranking. La prueba del ranking consulta contratos; no adjudica premios.
- SQL81 probado primero con ROLLBACK y después instalado en desarrollo, con respaldo de definición/ACL previa. Producción no modificada.
- Comprobación posterior de ACL en desarrollo: función instalada, `authenticated` con EXECUTE y `anon` sin EXECUTE.
- La inspección del navegador no pudo completarse: el conector devolvió que su API de usuario no estaba disponible, aunque inventariaba la pestaña. No se cambió de cuenta ni se afirma validación DOM de ATC.

## Evidencias

- `ejecuciones/atc-bloque-3-sql81-2026-11-02T17-53-49-874Z/` — prueba revertida.
- `ejecuciones/atc-bloque-3-sql81-2026-11-02T17-58-30-254Z/` — instalación en desarrollo, fixtures revertidos.
- `ejecuciones/ATC-TRAZABILIDAD-INTEGRATION-2026-11-02T17-56-49-817Z/` — cinco escenarios reales.
- `ejecuciones/atc-referidos-integracion-2026-11-02T18-01-23-403Z/` — seis escenarios reales de Referidos.
- Script reproducible: `scripts/atc-bloque-3-development.cjs` (sin `--apply` revierte la instalación de prueba; con `--apply` instala exclusivamente SQL81 después de probarlo).

## Qué Falta para Aceptación Total

1. Sesión ATC real en navegador: recorrido de opciones, teclado, anchos móvil/laptop y ambos temas. Las pruebas de componentes/RPC no sustituyen esta aceptación.
2. Fuente real de Pancake, adjudicación y decisiones económicas aún abiertas en el plan; no fabricar resultados ni considerar un vínculo de evidencia como una integración.
3. Preflight, instalación y verificación propios de producción; el cierre de los tres bloques corresponde al desarrollo, no a despliegue productivo.
