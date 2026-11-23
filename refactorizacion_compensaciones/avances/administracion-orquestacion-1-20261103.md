# Administración — Bloque 1: Accesos y Visión Global

Fecha de negocio: 03/11/2026, Lima. Instalado en desarrollo; producción pendiente.

## Resultado

- Menú con nombres compartidos entre roles y permisos exactos. Administrador sin flag superadmin ya no hereda destinos por coincidencia del nombre de un permiso.
- Centro de Trabajo administrativo con búsqueda y cards por tarea, únicamente para rutas asignadas. Incluye Control de Pagos como vista del mismo recurso Dashboard.
- Dashboard global independiente del resumen personal: Sede, Rol, Periodo, paginación remota 20/50/100 y enlaces al módulo autorizado.
- KPI de eventos pendientes, correcciones, liquidaciones pendientes y casos propios que requieren otro revisor. Un módulo sin permiso muestra «— / Módulo sin acceso asignado» y no entrega sus casos.
- Sin importe salarial ni bono propio del Administrador. Una consecuencia no multiplica el conteo del expediente. El alta LIVE automática en seguimiento no se trata como aprobación manual.
- Carga/error sin ceros ficticios ni resultados de consultas antiguas; cabeceras separadas, iconos y tooltip conforme a `compensaciones-ui`.

## SQL y Entorno

Archivo `backend/backend_implementacion/94.compensaciones_administracion_accesos_dashboard.sql`:

- `f_get_compensacion_administracion_panel`: RPC autenticada, Administración activa, Dashboard asignado y filtros validados; lectura sin mutaciones.
- `f_get_tb_navegacion_x_usuario`: rama de asignación exacta para rol administrativo sin superadmin; preserva las ramas de otros roles y el flag superadmin existente.

No hay tablas nuevas, ALTER ni DROP ejecutado. La consulta DROP final es informativa. No se cambiaron permisos reales, tarifas, periodos, pagos ni eventos reales.

Instalación comprobada en proyecto de desarrollo `ouehhtlrcvcixurgonrb`. Evidencia transaccional: `../ejecuciones/administracion-bloque-1-sql94-2026-11-04T04-17-20-989Z/resultado.json`. Hash SHA256 SQL94: `929054de074c02c7e13e118aff70c8f0de32deb1365a41bd699c5d36f38b62be`.

## Verificación

- Tres grupos SQL aprobados: denegación a roles 2–6, filtros/paginación y autoría, retiro de acceso sin filtración indirecta. Fixtures y cambios sintéticos de permisos revertidos antes de instalar.
- 27 pruebas dirigidas de Administración y despacho de rutas aprobadas. Navegación/Centro y permisos se verifican también en la regresión de Compensaciones.
- Regresión completa de Compensaciones: 1100 pruebas aprobadas, 14 omitidas y cero fallidas; reporte `../ejecuciones/administracion-bloque-1-sql94-2026-11-04T04-17-20-989Z/frontend-vitest.json`.
- TypeScript y compilación Vite comprobados. Vite informa el tamaño elevado del bundle actual.
- DOM con cuenta `administrador`: Centro con 11 destinos asignados; búsqueda «tarjetas» devuelve solo su card. No se aprobó ni registró ningún caso durante esta lectura.
- Octubre mostró 12 eventos pendientes y una corrección, agrupados en ocho filas. Sede Sur + ATC mostró una calificación. Son datos observados, no valores fijos del panel.
- Móvil 390×844 sin desborde del documento: ancho visible y scroll de 390px. Tema claro del Centro y oscuro del Dashboard revisados; viewport y tema original restaurados.
- La cuenta no tiene Sueldos asignado. No se habilitó de forma implícita por su rol.

Capturas: [Centro claro](../../archivo-historico/refactorizacion_compensaciones/capturas/administracion-bloque-1-20261103/centro-claro.png) y [Dashboard oscuro](../../archivo-historico/refactorizacion_compensaciones/capturas/administracion-bloque-1-20261103/dashboard-oscuro.png).

## Siguiente Entrega

Bloque 2: Personal y Reglas. Después: Registros y Bonos; Incidencias y Auditoría; Sueldos y Cierre. Este bloque no acredita la implementación completa del rol. Ver [plan de cinco bloques](../../archivo-historico/compensaciones/plan-implementacion-20261031/roles/administracion-cinco-bloques.md).
