# Retiro de Incidencias para Atención al Cliente

Decisión del usuario: 19/10/2026, America/Lima. ATC no gestiona auditorías ni penalidades desde una bandeja administrativa. Sus descuentos aprobados se mantienen en Mi sueldo. Esta decisión sustituye el acceso a Incidencias propuesto en los documentos 54–59; no redistribuye funciones entre Facturación, Jefatura y Pagos.

## Alcance

- Frontend: retirar `/compensaciones/incidencias` de `advisorRoutes`. El sidebar y el guard comparten esa política: menú oculto y URL directa denegada, incluso con permisos en caché.
- Backend: retirar la ruta de `f_private_compensacion_atc_ruta_permitida` en 01. El contexto existente de 20 ya valida esa política y bloquea consultas y acciones de Incidencias para ATC. El validador de permisos existente impide volver a asignarla.
- SQL 49 desactiva exclusivamente asignaciones ATC de esa ruta, sin eliminar filas ni historia. Es idempotente y exige contexto administrativo. No modifica reportes, importes, descuentos, sueldos ni permisos de otros perfiles.
- No se cambia la ruta para administrador u otros perfiles que ya la tienen autorizada. No se conceden accesos nuevos a Facturación.
- No se corrigen en esta tarea las vulnerabilidades de usuarios/permisos detectadas en la auditoría anterior; siguen siendo pendientes independientes.

## Despliegue

Usar `refactorizacion_compensaciones/scripts/atc-retirar-incidencias-development.cjs` con la ruta del módulo pg como primer argumento. El helper exige `DATABASE_ENVIRONMENT=development`. Sin flags revierte; con `--apply-development` confirma después de las verificaciones. Respalda la política y permisos afectados y genera un despliegue acotado.

Producción: pendiente de ejecución explícita. Respaldar función/permisos; establecer contexto del administrador autorizado; aplicar SOLO la definición actualizada de `f_private_compensacion_atc_ruta_permitida(text)` del archivo 01 y después el archivo 49, en una transacción. No ejecutar 01 completo ni migraciones generales para este cambio. Recargar esquema y navegación. No ejecutar los DROP generados por la consulta de inventario: son una referencia, no parte del despliegue.

Aplicado en desarrollo el 19/10/2026: 2 asignaciones desactivadas. Ejecución y respaldo: `refactorizacion_compensaciones/ejecuciones/atc-retirar-incidencias-2026-10-19T05-03-06-164Z/`. Esa carpeta contiene `resultado.json`, `respaldo.json` y `despliegue.sql`. No se aplicó en producción. Verificación previa con ROLLBACK y posterior aplicación con las mismas comprobaciones satisfactorias. Frontend: 49 tests correctos en 4 archivos.

## Verificación

Pruebas: frontend/SQL con lista coincidente, guard con permisos antiguos, continuidad de otros perfiles, RPC instaladas de catálogo/listado denegadas para Ivonne y Nicolle antes de limpiar permisos, consulta de sueldo conservada, asignación individual/lote denegadas, migración idempotente y comparación de permisos no afectados y descuentos antes/después.
