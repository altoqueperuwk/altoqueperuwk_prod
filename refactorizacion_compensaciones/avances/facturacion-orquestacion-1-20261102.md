# Facturación: Bloque 1 — Accesos y Resultados Propios

Fecha local: 02/11/2026. Desarrollo. No acredita producción.

## Resultado

- **Dashboard:** `/compensaciones/resumen` presenta los resultados propios mediante `BonosDescuentosContent`. Conserva filtros, estados y separación entre seguimiento y liquidación aprobada/pagada del motor existente. La configuración de tarifas deja de ser la pantalla principal de resultados.
- **Responsabilidades:** acceso secundario dentro del Dashboard, usando la misma ruta con `?vista=responsabilidades`, sin un nuevo permiso ni una nueva opción de menú. Conserva las referencias configuradas y tareas del rol. El hook compartido limita la espera, cancela respuestas obsoletas por identidad/periodo y refresca consultas al recuperar foco y cada minuto.
- **Centro de Trabajo:** recupera Colaboradores, que ya estaba permitido en el menú pero se ocultaba junto con los accesos de supervisión. La card mantiene el mismo nombre y ruta, aclara que muestra la ficha propia y aparece en Consultar Resultados. Uniforme/Indisciplina como tareas de jefatura siguen excluidos.
- **Menú:** conserva nombres, iconos y agrupación transversal; no se añaden permisos por nombre de usuario o banco. El servidor ya restringía las opciones de Facturación y no fue necesario reinstalar SQL68 ni otros parches antiguos.
- **Asistencia:** se comprobó la vista personal existente, sin selector de otras personas, carga de archivos ni acciones administrativas. Se mantiene el flujo de solicitud y resolución independiente; la revisión operativa de pagos no otorga jefatura laboral.

## Verificación de Servidor

Script reproducible: `scripts/facturacion-bloque-1-development.cjs`. Solo desarrollo; sin opción de despliegue ni cambios de definiciones SQL.

Reporte ampliado: `ejecuciones/facturacion-bloque-1-2026-11-03T00-44-14-643Z/resultado.json` (marca UTC; fecha local 02/11/2026).

Siete escenarios aprobados:

1. Navegación propia asignada; no Sueldos, configuración, cierres ni Liderazgo. La identidad no puede solicitar la navegación de Administración.
2. Dashboard de seguimiento y liquidado del actor; conceptos ajenos rechazados. Responsabilidades identifica al colaborador autenticado.
3. Las RPC administrativas de Sueldos rechazan la consulta global y el intento de consultar el salario de otro colaborador.
4. Colaboradores devuelve únicamente la ficha propia.
5. Asistencia devuelve únicamente las jornadas propias y rechaza filtros por otro colaborador.
6. Solicitud propia de corrección disponible; autoaprobación, solicitud ajena y consulta de cargas administrativas rechazadas.
7. Inactivar el usuario bloquea las consultas aunque la sesión anterior permanezca abierta.

Las jornadas, solicitudes y cambios de estado de prueba se revierten. No se guardaron permisos, equipos, tarifas, liquidaciones ni pagos. No hubo modificaciones `.sql` ni migraciones pendientes de este bloque.

## Verificación de Frontend

- Regresión completa de Compensaciones: **977 aprobadas, 14 omitidas, cero fallos**. Reporte: `tmp/facturacion-bloque-1-regression.json`.
- Verificación focalizada inicial: 75 aprobadas, cero fallos. Reporte: `tmp/facturacion-bloque-1-targeted.json`. La prueba adicional de cambio de identidad se ejecutó y aprobó en la regresión completa.
- Las pruebas cubren entrada al Dashboard propio, vista separada de Responsabilidades, descarte de respuestas de otro usuario, card de ficha propia, exclusión de supervisión laboral y vista personal de Asistencia.
- TypeScript y compilación Vite aprobados. Persiste el aviso existente por tamaño de chunks; no se presenta como un fallo de compilación.

## Límites y Continuación

- Bloque 2 pendiente: revisión de las fuentes operativas, detección, regularización y trazabilidad. No declarar ese bloque cerrado por la existencia de implementaciones previas.
- Bloque 3 pendiente: consolidación de bonos/descuentos y pruebas integrales de sus flujos.
- Revisión visual autenticada pendiente: se intentó abrir la pestaña existente y la herramienta devolvió `browser.user is unavailable`. No se cambiaron credenciales ni la sesión del usuario. Pruebas de componentes no equivalen a DOM, móvil o validación de ambos temas.
- Se conservan las precisiones económicas del plan del rol: criterio de omisión/regularización, con/sin solución, primer hecho y recurrencia de uniforme/indisciplina, entre otras. No se fijaron reglas financieras por inferencia para completar este bloque.
