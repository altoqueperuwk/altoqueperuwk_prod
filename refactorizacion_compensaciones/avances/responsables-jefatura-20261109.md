# Responsable en Registrar Reporte — 09/11/2026

## Causa reproducida

Con el Jefe de Sede actual, la RPC f_get_tb_compensacion_incidencia_catalogo devolvía reportante propio y responsables=[] pese a existir colaboradores con asignación vigente en la sede. El helper f_private_compensacion_equipo_visible de SQL82 seguía exigiendo tb_compensacion_equipo_liderazgo. React Aria no abría la lista vacía y el formulario no explicaba el motivo. La revisión visual anterior no detectó esa interacción; las pruebas anteriores usaban catálogos poblados y no cubrían esta inconsistencia de servidor.

## Corrección

SQL109 reemplaza únicamente ese helper privado para el equipo operativo. Usa las asignaciones activas vigentes de la misma sede, seleccionando primero la última por fecha e ID. Conserva el filtro adicional para otros perfiles y el contrato incluir_propio. Para terceros comprueba jefe/cargo vigentes, contexto de sede, usuarios y colaboradores activos, fechas de ingreso/cese; excluye administración, otros jefes, asignaciones/cargos inactivos y otras sedes. Una relación manual antigua no amplía el alcance. No modifica tablas, asignaciones ni el cálculo financiero de liderazgo.

IncidenciaPopup mantiene como opciones únicamente los responsables entregados por el servidor y excluye al reportante. Si no quedan candidatos, deshabilita selector/Borrador/Guardar y muestra una explicación. No agrega usuarios locales ni utiliza una lista global como respaldo.

## Pruebas y alcance

- 54 pruebas frontend aprobadas en formulario, página y servicio de incidencias, guard de Jefatura y Colaboradores. Nuevos casos: abrir opciones autorizadas, excluir al reportante, cargar penalidades al seleccionar, catálogo vacío y catálogo con solo el propio actor.
- scripts/responsables-jefatura-development.cjs: 13 comprobaciones aprobadas. Reproduce el rechazo con helper antiguo y tabla manual vacía; comprueba el nuevo resultado y casos de otra sede, inactivos, cese, futuro, traslado, cambio de cargo, propio, contexto incoherente y relación manual inválida. Prueba RPC reales de catálogo y Colaboradores bajo authenticated; verifica rechazo de otra sede y helper privado. Fixtures y sustituciones de prueba siempre en ROLLBACK.
- El caso real devuelve 8 responsables; seleccionar uno permite cargar 7 penalidades en el catálogo. No se registraron reportes ni se aplicaron sanciones.
- npm run build correcto, con advertencia habitual de tamaño del bundle.

Instalado solo en desarrollo mediante node scripts/responsables-jefatura-development.cjs --apply, después de comparar el cuerpo instalado con SQL82/109. El script acepta COMPENSACION_TEST_DOCUMENTO para dirigir el fixture sin guardar identidad en el código y COMPENSACION_PG_MODULE para reutilizar la dependencia pg. Recibo y respaldo de la función previa: ejecuciones/responsables-jefatura-2026-11-09T13-46-06-699Z. Producción pendiente de SQL109. La consulta DROP final es informativa; no se ejecutó DROP ni ALTER TABLE.

Captura UI: tmp/auditoria-responsables-corregido-20261109.png. El cambio corrige visibilidad operativa compartida por las RPC que usan el helper; no cambia sus autorizaciones ni la revisión independiente del reporte.
