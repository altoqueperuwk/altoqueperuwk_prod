# Marketing — Bloque 2

03/11/2026. Implementado e instalado **solo en desarrollo**. Fuente de negocio: ESQUEMA 12, página 7. Frontend conforme a `compensaciones-ui`, con componentes Untitled UI y referencia Atenciones.

## Opciones Disponibles

| Opción | Comportamiento |
| --- | --- |
| Campañas de Marketing | Un acceso, vistas Videos y Clientes Recuperados. Campaña propia con canal, inicio y fecha real de registro del servidor. |
| Videos | Publicación, campaña, métricas, fecha y evidencia. Borrador editable; Guardar envía a revisión. Tres mínimos simultáneos de la configuración histórica: 10 000 vistas, 500 likes y 5 comentarios. |
| Clientes Recuperados | Búsqueda exacta por DNI de operaciones finales pagadas; campaña registrada antes del retorno y más de 60 días desde el pago anterior. Un cliente sin historial previo no es recuperado. |
| Alerta Temprana | Asesor, conversación, error de datos/chat sin respuesta, hora y evidencia. Para chat se comprueban más de 20 minutos al reportar. El registro queda pendiente, sin descuento automático. |
| TikTok Live | Cliente y evidencia al alta; seguimiento compartido de siete días. Marketing no necesita permisos bancarios ni ser quien procesa el pago. |
| Referidos | Declaración propia y vinculación por el flujo existente; condiciones económicas del contrato compartido. |
| Propuesta de Innovación | Registro propio y revisión separada; se conserva el requisito de implementación comprobada para reconocer el importe. |
| Dashboard / Asistencia | Se conservan las dos vistas personales del bloque 1. Centro de Trabajo total: siete accesos, sin duplicar Campañas. |

## Control y Trazabilidad

- Los tres expedientes nuevos usan `tb_compensacion_evento`, referencias y revisiones existentes; la campaña no es otra tabla de pagos.
- Usuario/beneficiario/estado/fecha real se fijan en servidor. Editar solo el borrador propio, conservando su periodo; enviados no se sobrescriben.
- Claves de reintento y hechos duplicados se serializan. Guardar no aprueba. Administración revisa con motivo; no autoaprobación ni cantidad/base elegida por Marketing.
- Tarifas y mínimos se leen de la regla histórica, sin importes fijos en frontend ni modificaciones a tarifas reales.
- Operaciones de recuperación exponen solo los datos necesarios del DNI solicitado y reutilizan el estado final compartido, incluyendo Pago Deuda con comisión final cobrada.
- Tabla de campañas con RLS y sin acceso directo de `anon`/`authenticated`; auxiliares privados sin EXECUTE público. Sin cambios a filas de permisos, asignaciones o cuentas bancarias.
- Filtros/paginación en servidor; alcance propio. Importe no aprobado: Pendiente. DNI antes de Cliente; iconos, tooltips, cabeceras separadas y notas ampliables.

## Instalación y Pruebas

- SQL92 instalado tras revertir datos sintéticos. Hash: `d16475b3f7d00782495413dff13b13f7312a2c5ecadda83f9d03106f06442d4a`.
- Evidencia: [resultado de instalación](../ejecuciones/marketing-bloque-2-sql92-2026-11-03T21-16-52-490Z/resultado.json).
- Cinco grupos transaccionales: permisos/privados, campañas/videos, recuperación, alertas y capturas compartidas. Incluyen duplicados, reintento, autoaprobación, mínimos parciales, 60 días exactos, campaña posterior, chat menor a 20 minutos y lectura ajena. Se revirtieron eventos, clientes, operaciones y metadata de storage sintéticos; hash de permisos intacto.
- Pruebas de interfaz: campos obligatorios, doble clic, respuesta tardía al cambiar vista, revisión con motivo y contrato RPC. Compilación TypeScript y Vite correctas; aviso de tamaño de bundle preexistente.
- Regresión de Compensaciones: **1055 pruebas aprobadas, 14 omitidas, cero fallos** en 134 archivos. Resultado en `tmp/marketing-bloque-2-compensaciones-vitest.json`.
- El comando sin limitar directorios también descubre archivos `node:test` de backend y reproducciones archivadas bajo `outputs`, que no son suites Vitest. Además detectó dos expectativas ajenas a esta entrega: Permisos espera «Puntualidad» en vez de «Puntualidad y Disciplina», y Operaciones espera deshabilitar «Emp. Salida» en POS. No se alteró negocio bancario para satisfacer esa expectativa. El fallo de nombres de Marketing sí se corrigió en su prueba de navegación.
- DOM de Marketing: siete cards, formularios y tablas de Campañas/Recuperaciones/Alertas; móvil 390 px sin desbordamiento de página. Capturas en `capturas/marketing-bloque-2-20261103`.

## Bloque 3 y Límites Pendientes

1. Integración económica integral, revalidación ante reversas y consolidación, coexistencia entre Recuperación/Referido/LIVE y consecuencias enlazadas al asesor por alerta confirmada.
2. Circuito de aviso al jefe y revisión de jefatura no implicada. **Ahora revisa Administración**; guardar la alerta no envía una notificación al jefe.
3. Cronología laboral de uniforme/indisciplina y confirmación del criterio específico de Marketing.
4. Fuente auténtica Pancake/social no disponible. Métricas declaradas requieren evidencia y revisión humana; no se certifican comentarios reales mediante API inexistente.
5. Históricos genéricos previos a `MARKETING_CAPTURA_V1` se conservan; no se migraron ni se declaran certificados. Normalización básica de URL; variantes de una misma publicación necesitan revisión, sin afirmar identificación universal por plataforma.
6. En Videos, la captura de métricas debe corresponder al mes de publicación; no se habilitó certificación retroactiva de métricas de otro mes.

No se registraron campañas ni acusaciones reales para probar el DOM. Producción no modificada.

## Resumen SQL92

Archivo: `backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql`.

| Funciones | Cambio |
| --- | --- |
| `f_private_compensacion_marketing_operacion`, `f_get_compensacion_marketing_operaciones` | Consulta mínima de operaciones finales del DNI solicitado. |
| `f_post_compensacion_marketing_campana` | Campaña propia idempotente, fecha real e historial de atribución inmutable. |
| `f_private_compensacion_marketing_validar` | Comprueba métricas, inactividad, campaña previa, pago final y duración de chat antes de aprobar. |
| `f_post_compensacion_marketing_captura`, `f_get_compensacion_marketing` | Captura, borradores, envío, consulta propia y bandeja administrativa de casos nuevos. |
| `f_private_compensacion_marketing_ruta_permitida`, `f_private_compensacion_contexto` | Habilita seis tipos de captura dentro del permiso asignado, sin gestión administrativa del rol. |
| `f_private_compensacion_evento_contexto`, `f_get_tb_compensacion_evento_tipo` | Evita saltarse la captura especializada; restringe catálogo del rol. |
| `f_post_compensacion_atc_innovacion_registrar` | Admite cargo Marketing para la fecha del registro propio. |
| `f_private_compensacion_cliente_nuevo_usuario`, `f_private_compensacion_marketing_cliente_crear`, `f_post_compensacion_cliente_nuevo`, `f_post_compensacion_tiktok_cliente`, `f_patch_compensacion_cliente_nuevo` | Reutiliza alta LIVE con evidencia y edición elegible; deniega alta general desde Marketing. |
| `f_post_tb_compensacion_evento_resolver` | Revisión independiente con motivo, una unidad y validación tipada. |

CREATE TABLE de campañas y ALTER TABLE para activar RLS inmediatamente debajo. REVOKE/GRANT de funciones y auxiliares; sin DROP ejecutado, sin ALTER de tablas económicas existentes. Consulta DROP final solo enumera las 17 funciones afectadas.
