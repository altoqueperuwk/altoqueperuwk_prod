# UI Reutilizable — Siete Opciones ATC

Fecha: 06/11/2026. Aplicado en desarrollo; producción no modificada.

## Resultado

- Registro Nuevo, TikTok Live, Atención Calificada, Referidos, Llamadas, Tarjetas Erróneas e Innovación siguen la composición limpia de Llamadas: título sin subtítulo, KPI, captura inline donde corresponda y filtros/tabla.
- Guardar/Cancelar coherentes, Borrador en Innovación y Adjuntar con popup en TikTok y Tarjetas. Identidad propia implícita, sin selector redundante en Innovación.
- Aprobar/rechazar directamente en las rutas que permiten revisión; iconos con tooltip. Se mantienen alcance, impedimento de autoaprobación, estado y versión del servidor. Las notas de Captación siguen en popup independiente.
- Editar conserva formulario breve y eliminación de borrador de Innovación conserva confirmación/anulación. No se agregaron permisos de edición o borrado que el servidor no admite: las pruebas confirman que ATC no edita/anula llamadas mediante las RPC administrativas.
- Detalles de Llamadas, Tarjetas y Atención Calificada compactos: datos pertinentes, adjuntos reales y revisión histórica plegada. Tarjetas conserva su vinculación operativa. Innovación conserva la comprobación de implementación separada de la aprobación.
- Archivos de Tarjetas en bucket privado propio; tamaño y MIME limitados, autorización por registro, metadatos y propietario validados. Evidencia histórica por URL preservada; no se guarda una URL firmada temporal como evidencia permanente.
- Skill `compensaciones-ui` y guía `AGENTS.md` actualizadas con estas decisiones; sin duplicar páginas por rol.

## Verificación

- Ejecución agrupada con dos workers: **204/204 pruebas, 13 archivos, cero omitidas**, resultado `tmp/ui-compensaciones-tests.json`. Se limitó la concurrencia tras detectar saturación y timeouts con la ejecución masiva inicial; no se retiraron aserciones de comportamiento.
- Caso adicional de regresión: una tarjeta con archivo privado no vuelve a solicitar completar evidencia en las acciones.
- TypeScript (`tsc -b`) verificado. Revisiones SQL y servicios: 27 pruebas y verificación PostgreSQL con rollback, documentadas en [backend de revisión directa](revision-directa-archivos-20261106.md).
- [Resultado PostgreSQL](../ejecuciones/revision-directa-2026-11-07T02-54-57-269Z/resultado.json): seis conceptos con aprobar/rechazar sin nota; auditoría, tarifas, versiones, separación de funciones y acceso a archivos comprobados. Instalación confirmada solo en desarrollo.
- Revisión DOM con sesión ATC, datos existentes y navegación sin registros/aprobaciones reales; capturas en `archivo-historico/output/verificaciones/ui-compensaciones-20261106/`. Edición/eliminación de borrador abiertas y canceladas para verificar su presentación.
- Revisión de tema claro/oscuro y ancho móvil de Atención Calificada: documento de 390 px sin desbordamiento horizontal de página. No equivale a una aceptación completa de todas las combinaciones de rol, ancho y datos.

## Instalación posterior y límites

Para llevar el backend a otro entorno se requiere la evolución `REVISION_DIRECTA_103` bajo la tabla del historial en SQL18, seguida de SQL103 y SQL104; no reinstalar los archivos históricos completos. SQL103 aislado no actualiza el CHECK del historial. Ver instrucciones y verificación en el documento backend enlazado.

No se cargaron imágenes personales para probar HTTP Storage: se verificaron contratos de subida en servicios y autorización/metadatos en PostgreSQL con fixtures revertidos. La aceptación de una carga real desde el perfil del usuario puede revisarse al registrar su próximo caso.

Pendiente de validación con el usuario: revisar visualmente las opciones compartidas al entrar con otros roles y publicar únicamente cuando se decida desplegar. Los cambios no sustituyen la aceptación de las reglas económicas de cada concepto.
