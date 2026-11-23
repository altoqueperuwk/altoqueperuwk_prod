# Evidencias: accesos directos como el legacy

Fecha: 6 de octubre de 2026.

## Alcance cerrado en este bloque

Se sustituyen las tarjetas/botones de navegación de Evidencias por seis enlaces en el menú lateral de Compensaciones. Cada ruta abre su formulario y tabla con el filtro de categoría ya aplicado. No se duplican servicios, registros ni cálculos.

| Menú | Ruta | Categoría backend |
| --- | --- | --- |
| Calificaciones | `/compensaciones/calificaciones` | `CALIFICACION` |
| Llamadas | `/compensaciones/llamadas` | `LLAMADA` |
| Tarjetas erróneas | `/compensaciones/tarjetas-erroneas` | `TARJETA_TERCERO` |
| Referidos | `/compensaciones/referidos` | `REFERIDO` |
| Otros bonos | `/compensaciones/otros-bonos` | `OTRO` |
| Todos los registros | `/compensaciones/evidencias` | Todas |

Referidos conserva exclusivamente consulta/revisión de comisiones vinculadas; no habilita alta manual. Todos los registros conserva la acción Nueva evidencia. Limpiar no cambia la categoría propia de una pantalla.

La ruta anterior de Evidencias sigue funcionando. Los títulos y breadcrumbs usan nombres cortos. Cambiar de ruta reinicia filtros, detalles y formulario; las respuestas pendientes de la pantalla anterior no reemplazan la nueva consulta.

## Backend, permisos y migración

No requiere SQL, DDL, nuevas RPC ni ejecución en producción. Las seis vistas consultan el servicio actual de Evidencias, que sigue validando el recurso `EVIDENCIAS`, sus acciones y el alcance propio/sede/global.

El frontend expande el acceso `/compensaciones/evidencias` recibido en la navegación de sesión. Si ese acceso no está presente, no añade los seis enlaces. No se asignan permisos adicionales ni se cambia el recurso a nivel de base de datos. Los enlaces no son una nueva barrera de seguridad: la autorización de datos permanece en las RPC existentes.

Para el despliegue basta publicar el frontend. Se mantiene sin cambios `35.compensaciones_navegacion.sql`; en administración de permisos el recurso original continúa siendo Evidencias. No deben crearse cinco permisos adicionales solo para esta separación visual. Si más adelante se requieren autorizaciones distintas por categoría, será un bloque independiente con validación backend, no solo ocultación de enlaces.

## Verificación

- `npx vitest run src/features/compensaciones/evidencias`: 39 pruebas aprobadas en cinco archivos.
- `npx tsc -p tsconfig.app.json --noEmit --incremental`: sin errores.
- Sin `npm run build`.
- DOM autenticado: seis rutas accesibles; menú con los seis enlaces, sin tarjetas de selección dentro de las pantallas.
- Formularios específicos comprobados en Llamadas, Calificaciones, Tarjetas erróneas y Otros bonos.
- Referidos sin alta manual; vista consolidada compatible con la URL anterior.
- Pruebas de limpieza de filtros, respuestas obsoletas, menú sin permiso, expansión idempotente y preservación de otros módulos.
- No se guardaron ni modificaron registros durante la revisión DOM.

Captura: `capturas/menus-evidencias-2026-10-06/llamadas.jpg`.

## Pendientes, sin declarar paridad completa

SafetyPay queda expresamente para el último bloque por indicación del usuario. No se modificaron sus rutas, formularios, atribución ni cálculos.

Esta entrega cierra la separación de Evidencias, no la reorganización completa del legacy. Continúan fuera de este bloque la separación de tareas de Control, cualquier pantalla legacy que aún no tenga equivalente y la aceptación con el usuario. La revisión DOM de esta entrega no sustituye pruebas con filas pobladas, envío/aprobación ni una nueva pasada móvil.
