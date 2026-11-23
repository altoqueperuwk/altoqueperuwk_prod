# Configuración simple — primer bloque

Fecha: 2026-10-04. Alcance: guardado transaccional y selección determinista del plan de negocio. No es todavía la sustitución completa del modelo versionado.

## Implementación

- SQL 22: nueva `f_post_compensacion_parametros_guardar(bigint,jsonb)`. Requiere CONFIGURACION/CONFIGURAR y versión BORRADOR del plan `PLAN_COMPENSACIONES_GENERAL`. Rechaza otro plan, versiones publicadas, claves desconocidas, repetidos, importes negativos, porcentajes mayores de 100 y minutos inválidos.
- Lote de campos: tipo, id, valor anterior y valor nuevo. Los valores anteriores se comparan bajo bloqueo para evitar sobrescritura de campos visibles cambiados por otro administrador. No detecta un ciclo A→B→A ni cambios de otros campos no enviados; no equivale todavía a una revisión global por timestamp.
- Usa las funciones patch existentes, conservando sus validaciones y triggers de historial. No permite editar fórmulas ni JSON desde la pantalla operativa. Sin cambios reales no genera nuevas actualizaciones.
- Un error revierte toda la solicitud SQL. No se capturan errores para continuar guardando otras filas.
- Frontend: una sola RPC para todos los campos modificados; conserva los cambios locales ante un error y muestra el mensaje real del backend.
- La selección inicial solo considera el plan de negocio: un único borrador o, si no existe borrador, una única versión publicada vigente. Las ambigüedades no se resuelven por orden de llegada. No se selecciona un plan ficticio por defecto.

## Mapa temporal y dependencias pendientes

| Grupo | Fuente actual | Aplicación actual / limitación |
|---|---|---|
| Importes por actividad/cargo | tb_compensacion_regla | El motor sigue seleccionando versiones publicadas por vigencia. Guardar un borrador no activa sus tarifas. |
| Metas | tb_compensacion_meta_sede | Asociadas a versión/sede/mes; este bloque conserva esa relación. |
| Penalidades | tb_compensacion_penalidad_tipo | Conserva importes de incidencias ya registradas; el lote edita únicamente el catálogo del borrador. |
| Horarios y minutos | tb_compensacion_jornada | Catálogo compartido, no snapshot universal. Cambiarlo no debe presentarse como actualización exclusivamente futura; revisar consumidores antes de reemplazar la política temporal. |
| Sueldo personal y asignaciones | tb_compensacion_asignacion | No modificados por esta entrega. |
| Pagos y cierres | Liquidaciones/cierres existentes | No publicados, recalculados ni modificados por esta entrega. |

Por seguridad, se mantienen por ahora el estado borrador y el acceso avanzado existente. No ocultarlos y declarar “configuración actual” mientras los cálculos dependan de otra fuente. Siguiente bloque: parámetros efectivos/snapshots por concepto y compatibilidad de consumidores, antes de retirar publicación manual. Tampoco se elimina ningún plan, tabla o historial en esta entrega.

## Despliegue de desarrollo

Se extrajo únicamente la definición nueva del SQL 22, con REVOKE/GRANT y recarga de esquema PostgREST. No se ejecutó el archivo completo ni sus semillas. Dependencias existentes: tablas del 17, seguridad/jornadas del 20 y funciones de metas/penalidades del 23.

Script reproducible:

```powershell
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-01.cjs <ruta_pg>
node refactorizacion_compensaciones/scripts/aplicar-configuracion-simple-01.cjs <ruta_pg> --apply-development
```

Lee el destino de desarrollo autorizado en `.env.example` mediante el helper existente, sin imprimir credenciales. Se niega a sobrescribir una definición existente diferente. El primer modo valida DDL y pruebas pero revierte; el segundo conserva solo el DDL después de revertir todos los cambios de datos de las pruebas.

- Validación previa: `ejecuciones/CONFIG-SIMPLE-01-2026-10-04T11-37-39-118Z/resultado.json`, rollback.
- Aplicación: `ejecuciones/CONFIG-SIMPLE-01-2026-10-04T11-38-21-359Z/resultado.json`, commit con 12 comprobaciones.
- Respaldo y rollback: misma carpeta, `baseline.json` y `rollback.sql`. La función era nueva; el rollback retira solamente esa función, sin CASCADE. Revertir también el consumidor frontend antes de retirar la RPC.

Comprobaciones PostgreSQL: ACL anon/authenticated, lote vacío, mismo valor, duplicados, valor negativo, referencia anterior distinta, tipo desconocido, rollback de lote con una meta válida seguida de regla inexistente, meta conservada, guardado múltiple dentro de savepoint y rechazo sin autenticación. No es prueba de dos sesiones simultáneas ni de pago/cierre integral.

## Producción

Pendiente de autorización y preflight. Verificar código/estado del plan de negocio, firmas de dependencias, permisos y diferencias de implementación. Respaldar la definición/ACL del destino, aplicar solo la nueva función y permisos dentro de una transacción, recargar PostgREST y desplegar después el consumidor frontend. Nunca usar el respaldo de desarrollo para restaurar producción. No ejecutar semillas de desarrollo.

Sin ALTER TABLE, DROP COLUMN, cambios a tb_usuario o transferencias. La consulta de DROP al final del SQL es un generador de sentencias, no elimina funciones durante la aplicación.
