# Administración — Bloque 2: Personal y Reglas

Fecha de negocio: 03/11/2026, Lima. Instalado exclusivamente en desarrollo. Producción pendiente.

## Alcance

- Personal: filtros de fecha de vigencia, sede, cargo y estado; ficha e historial laboral. Rol técnico y cargo laboral siguen siendo datos distintos.
- Equipos: vista administrativa dentro de Colaboradores, jefe y colaborador explícitos, vigencia mensual y consulta histórica paginada. No se deduce el equipo por compartir sede.
- Cambio de jefe: cierre de la relación anterior al último día del mes previo, conservación del historial e idempotencia de reintentos. Rechazo de ciclos, fechas inválidas, superposiciones, jefe sin cargo activo y efectos sobre periodos/sueldos aprobados.
- Configuración: presentación por secciones, carga/error sin valores anteriores, guardado protegido contra doble envío y cambios concurrentes. Conserva versiones y snapshots efectivos; no fija importes del PDF en frontend.
- Asistencia: se conservan importación, consulta, correcciones y revisión. Administrador no resuelve una corrección de su propia jornada, aunque la haya solicitado un tercero. No se aprueban cambios en periodos aprobados o cerrados.
- Permisos: se corrige la segunda lista de rutas de SQL94 que aún aplicaba el filtro ATC al administrador; el menú ya mostraba categorías administrativas, pero las rutas autorizadas no coincidían. RPC de Personal/Configuración/Asistencia comprueban permiso exacto para el Administrador sin flag superadmin. El flag superadmin existente mantiene su política global.

## SQL95

Archivo `backend/backend_implementacion/95.compensaciones_administracion_personal_reglas.sql`:

| Función | Cambio |
| --- | --- |
| `f_get_tb_navegacion_x_usuario` | Rutas administrativas realmente asignadas, sin filtro ATC residual. |
| `f_private_compensacion_contexto` | Requiere acceso al módulo para Administración sin flag superadmin, en el alcance de este bloque. |
| `f_get_compensacion_personal_catalogos` | Catálogos laborales mínimos desde Colaboradores o Configuración; no exige Configuración para dar de alta una ficha. |
| `f_get_compensacion_equipo_administracion` | Consulta global, filtros por jefe/colaborador/fecha y paginación 20/50/100. |
| `f_put_compensacion_equipo_liderazgo` | Relación explícita, transferencia por vigencia, validación y protección histórica. |
| `f_post_tb_compensacion_asignacion_cambio` | Catálogos activos, asistencia histórica y periodos/sueldos aprobados protegidos. |
| `f_patch_tb_compensacion_colaborador` | Fecha laboral protegida si afecta un periodo aprobado; no reasigna a otro usuario una ficha con historial operativo. |
| `f_get_tb_asistencia_solicitud` | Indicadores de solicitud propia y revisión coherentes con el servidor. |
| `f_post_tb_asistencia_solicitud_resolver` | Revisión independiente y rechazo de aprobación sobre periodo aprobado. |

No hay tablas nuevas, ALTER TABLE ni DROP ejecutado. La consulta DROP final es informativa. No se actualizaron permisos reales ni tarifas, fichas, equipos o decisiones reales.

Proyecto de desarrollo: `ouehhtlrcvcixurgonrb`. Hash SHA256 SQL95: `2011e5fd86efcf0f0bf4ed9edf64df4283e10577a50c56dfc802a20e2feb02ff`.

## Pruebas de Servidor

Evidencia: `../ejecuciones/administracion-bloque-2-sql95-2026-11-04T04-41-33-770Z/resultado.json`.

1. Catálogos/equipos de gestión exclusivos de Administración y paginación válida; roles 2–6 denegados.
2. Retirar el módulo impide las consultas/mutaciones administrativas correspondientes. No se cambian permisos reales.
3. Equipo idempotente, transferencia de jefe, consulta anterior, fechas/cargo/ciclos.
4. Primer mes aprobado protegido al modificar equipo o asignación.
5. Guardar parámetros crea snapshot vigente sin alterar anteriores; referencia obsoleta rechazada; reintento sin duplicar snapshot.
6. Versión publicada no editable y contrato de ficha B2_01 conservado.
7. Jornada propia no aprobable aunque la solicite un tercero; indicadores de revisión y periodo aprobado comprobados.

Todos los datos sintéticos, incluidos usuarios, equipos, parámetros y solicitudes, se revierten antes de instalar el SQL. Las versiones existentes de configuración se reutilizan; no se publicó ni cambió una regla real.

## Frontend

Configuración: 48 pruebas dirigidas aprobadas. Colaboradores/Equipos: 65 pruebas dirigidas aprobadas. TypeScript y compilación Vite comprobados; se conserva el aviso de tamaño del bundle actual.

Regresión de Compensaciones: 1137 aprobadas, 14 omitidas y cero fallidas. Evidencia `../ejecuciones/administracion-bloque-2-sql95-2026-11-04T04-41-33-770Z/frontend-vitest.json`. Tras ajustar la semántica accesible de las dos vistas, otras nueve pruebas del listado y TypeScript/build volvieron a pasar.

DOM con `administrador`, sin guardados reales: listado de 13 colaboradores, configuración de 90 reglas/8 cargos activos/4 metas y revisión móvil 390×844 sin desborde del documento. Esos conteos son datos observados, no valores fijos del frontend. La revisión de Equipos consulta las relaciones existentes y sus fechas; no crea asignaciones nuevas.

Al 03/11/2026 la consulta de Equipos devolvió cero relaciones vigentes. Administración debe registrar las relaciones reales del mes; la entrega no inventa subordinados ni asignaciones. El selector de responsables mostró los tres jefes con cargo vigente disponibles en los datos actuales.

Capturas en `../capturas/administracion-bloque-2-20261103/`: Configuración móvil/claro y Equipos. Los formularios y revisiones económicas se probaron con datos sintéticos transaccionales; la sesión del navegador solo se utilizó para lectura y navegación. Se restauraron tema oscuro y viewport original.

## Continuación

Bloque 3: revisión de Registros y Bonos. Después quedan Incidencias y Auditoría, y Sueldos y Cierre. La entrega de Personal y Reglas no acredita la finalización completa de Administración.
