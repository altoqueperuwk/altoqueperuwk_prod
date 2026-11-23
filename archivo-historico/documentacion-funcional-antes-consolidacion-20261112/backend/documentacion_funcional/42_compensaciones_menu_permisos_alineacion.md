# Alineación de navegación y permisos de Compensaciones

## Estado

- Aplicado y validado en desarrollo el 16/10/2026. Producción pendiente.
- Ejecutor: `refactorizacion_compensaciones/scripts/alinear-menu-permisos.cjs`, que exige `DATABASE_ENVIRONMENT=development` mediante el conector existente.
- Primera migración confirmada: `refactorizacion_compensaciones/ejecuciones/menu-permisos-2026-10-16T20-38-47-087Z`. Su respaldo conserva el catálogo anterior a la separación.
- Versión final: `refactorizacion_compensaciones/ejecuciones/menu-permisos-2026-10-16T20-45-48-731Z`.
- Cada ejecución guarda `respaldo.json`, `resultado.json` con hashes y `despliegue.sql` autocontenido. Los respaldos incluyen permisos e historial; mantenerlos privados.
- Verificación: 34 pruebas de interfaz, una prueba integral adicional contra PostgreSQL con rollback, ocho comprobaciones del ejecutor y `npm run build` aprobados.
- Verificación DOM en localhost: modal de Atención al Cliente con las nuevas categorías, etiquetas breves y opciones individuales. La inspección del navegador no guardó asignaciones.
- Evidencia visual: `archivo-historico/output/menu-permisos/permisos-alineados.png`.

## Qué se alinea

El catálogo `tb_permiso_menu` actualmente representa Compensaciones como un solo nodo con pantallas directas. La navegación del frontend promueve siete categorías a menús principales. La migración las registra como raíces del árbol de permisos, con las pantallas como hojas:

- Vista general
- Personal
- Gestión comercial
- Innovación y redes
- Control
- Liquidaciones
- Gestión de bonos
- Otras actividades, solo si existe un tipo activo sin clasificación definida

Se crean hojas para las rutas operativas que hoy se muestran en el sidebar, incluidas las categorías de evidencias y los tipos de bono `OTRO` activos (excepto `META_AREA`, que el frontend no presenta como bono manual).

## Conservación de acceso

- Las hojas preexistentes se actualizan por ruta, conservando sus IDs.
- Las asignaciones activas a `/compensaciones/evidencias` se copian a las hojas de sus pantallas equivalentes; ese permiso antes expandía dichas opciones en el sidebar.
- Las asignaciones activas a la ruta genérica `/compensaciones/otros-bonos`, si existen, se copian a los tipos activos correspondientes.
- Las asignaciones originales no se borran. La ruta genérica y el antiguo contenedor se desactivan, dejando sus filas e historial.
- No se otorgan permisos a quien no tuviera previamente el acceso general equivalente.
- La RPC de navegación cambia de coincidencia por nombre a coincidencia por ID para evitar que nombres repetidos autoricen accidentalmente otra opción.
- No se crean permisos predeterminados por cargo/rol. La asignación continúa bajo control del administrador y sus permisos explícitos por usuario.
- Reejecutar la migración no vuelve a copiar el permiso histórico de Evidencias una vez retirado su contenedor. Las revocaciones posteriores se conservan.

## Comportamiento por ruta

- Sidebar y selector utilizan el mismo catálogo activo. El frontend dejó de inventar accesos de evidencias y bonos a partir de una opción genérica.
- Cada tipo de bono tiene una hoja propia. Los nombres y el orden coinciden con el menú actual.
- Marcar un grupo selecciona sus hojas; guardar envía únicamente IDs de hojas activas.
- La pantalla no permite guardar mientras carga el árbol o si falló su consulta. Solo se marcan asignaciones activas.
- Las rutas de Compensaciones se verifican antes de montar la pantalla, incluso al pegar una URL. Un permiso de `/compensaciones/otros-bonos` no autoriza sus subrutas.
- La navegación se vuelve a consultar al regresar el foco a la aplicación y al guardar permisos del usuario de la sesión. Las RPC comprueban el permiso vigente en cada llamada.
- El backend verifica las rutas de Referidos, Llamadas, Calificaciones, Tarjetas y cada bono por separado. El tipo almacenado en el evento decide el permiso necesario para modificarlo.
- `Todos los registros` permite consultar la bandeja conjunta; no concede por sí solo permiso de registro o revisión de cada tipo.
- El catálogo compartido de evidencias y su contexto solo facilitan datos de formulario. No autorizan las consultas o modificaciones de las pantallas específicas.
- Los selectores de beneficiarios exponen únicamente ID, nombre y documento dentro del alcance propio/sede/global. Registrar un bono no requiere habilitar la ficha completa de Colaboradores.
- Las capacidades y el alcance siguen dependiendo del perfil. Referidos conserva la aprobación exclusiva del administrador. No se cambiaron reglas económicas.
- Los tres métodos de asignación de permisos verifican actor y sesión; un asesor no puede autoasignarse permisos mediante RPC. La delegación ya existente para el jefe se limita a las cuatro rutas operativas y a asesores de su sede; los accesos de Compensaciones los administra el administrador.

## Procedimiento para aplicar

1. Confirmar que el destino sea desarrollo y respaldar `tb_permiso_menu`, `tb_permiso_usuario` y sus tablas de historial.
2. Revisar si ya existe un menú principal con los nombres usados por las nuevas categorías. El script aborta si detecta una categoría que contenga opciones de otro módulo.
3. Ejecutar el `despliegue.sql` de la versión final con `ON_ERROR_STOP` habilitado. Incluye únicamente las funciones afectadas de 01, 20, 27, 28, 35 y 37–40, la migración 41, validación SQL y recarga de PostgREST, todo en una transacción. Ejecutar 41 aisladamente no actualiza las comprobaciones granulares de las RPC.
4. Ejecutar `21.validar_compensaciones_menu_permisos.sql` y comprobar el árbol resultante para los perfiles de Atención al Cliente, Jefe de Tienda y Administrador.
5. Solo después de validar desarrollo, calendarizar la misma migración para producción y registrar fecha, responsable y resultado. No ejecutar directamente en producción desde esta sesión.

Para repetir la comprobación en desarrollo:

```powershell
# El módulo pg se instala fuera del proyecto para no alterar sus dependencias.
node refactorizacion_compensaciones/scripts/alinear-menu-permisos.cjs "$env:TEMP/altoque-menu-pg/node_modules/pg"
# Sin --apply se revierten todos los cambios. Con --apply se confirma tras validar.
```

Las pruebas del ejecutor usan los usuarios de desarrollo 20 (administrador), 15 (jefe) y 24 (asesor), con modificaciones de asignaciones dentro de un savepoint que siempre se revierte. La prueba integral adicional cubre también el usuario 30.

No se añadieron tablas, ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados. Las consultas finales de firmas DROP son inventario de despliegue, no ejecutan eliminaciones.

## Reversión

La migración conserva los registros anteriores, pero mueve rutas y copia asignaciones. No se recomienda una reversión automática: restaurar el respaldo de catálogo/permisos o preparar un script inverso revisado con los IDs reales del entorno. Las copias de asignación usan `ON CONFLICT DO NOTHING`, por lo que no deben borrarse sin comparar el estado previo.

## Resumen SQL por archivo y función

[01.core_catalogos_permisos.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql)
- f_post_tb_permiso_usuario
- f_patch_tb_permiso_usuario
- f_put_tb_permiso_usuario_lote

Las tres funciones exigen sesión y un actor autorizado. La delegación del jefe se limita a sus asesores y rutas operativas. El guardado por lote valida hojas activas y serializa cambios del usuario destino.

[20.compensaciones_seguridad_personal_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql)
- f_private_compensacion_contexto
- f_private_compensacion_evento_contexto

La primera comprueba permisos por pantalla y por código de bono. La segunda determina el permiso desde el tipo persistido del evento y permite consultar detalles desde la bandeja conjunta. Conservan capacidades y alcance del perfil.

[27.compensaciones_evidencias_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql)
- f_private_compensacion_evento_validar_alcance
- f_get_compensacion_evidencia_colaboradores
- f_get_tb_compensacion_evento_tipo
- f_get_tb_compensacion_evento
- f_post_tb_compensacion_evento
- f_get_compensacion_llamada_contexto
- f_post_compensacion_llamada
- f_post_compensacion_tarjeta_tercero
- f_get_compensacion_calificaciones

Validación de alcance, consulta y registro exigen el permiso de su tipo o categoría. Se agrega un selector mínimo de colaboradores con alcance propio/sede/global. Tipos y contexto común se consultan con autorización de catálogo; llamadas, tarjetas y calificaciones verifican su pantalla correspondiente.

[28.compensaciones_referidos_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/28.compensaciones_referidos_funciones.sql)
- f_private_compensacion_referido_confirmar
- f_get_tb_compensacion_referido
- f_post_tb_compensacion_referido
- f_post_compensacion_referido

Confirmación, consulta y ambas vías de registro utilizan el recurso REFERIDOS. Se conserva la aprobación exclusiva del administrador.

[35.compensaciones_calificaciones_publicas.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/35.compensaciones_calificaciones_publicas.sql)
- f_get_compensacion_calificacion_asesores
- f_post_compensacion_calificacion_enlace

La selección de asesores y la generación administrativa de enlaces verifican CALIFICACIONES. No se modifican tablas ni el envío público.

[37.compensaciones_llamadas_roles.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/37.compensaciones_llamadas_roles.sql)
- f_private_compensacion_llamada_contexto

Verifica LLAMADAS, conservando restricciones por rol y sede.

[38.compensaciones_referidos_operaciones_consulta.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/38.compensaciones_referidos_operaciones_consulta.sql)
- f_get_compensacion_referido_contexto
- f_get_compensacion_referido_operaciones
- f_post_compensacion_referido_declaracion

Contexto, consulta de operaciones y declaración verifican REFERIDOS.

[39.compensaciones_referidos_reversion.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/39.compensaciones_referidos_reversion.sql)
- f_post_compensacion_referido_revertir

La reversión verifica REFERIDOS y conserva sus restricciones administrativas y financieras.

[40.compensaciones_puntualidad_automatica.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/40.compensaciones_puntualidad_automatica.sql)
- f_get_compensacion_puntualidad

Comprueba el permiso específico BONO:BONO_PUNTUALIDAD; el cálculo automático no cambia.

[41.compensaciones_menu_permisos_alineacion.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/41.compensaciones_menu_permisos_alineacion.sql)
- f_get_tb_navegacion_x_usuario

Devuelve el árbol autorizado por IDs y maneja usuarios inexistentes. La migración reorganiza el catálogo, conserva IDs y asignaciones, aplica etiquetas y orden del menú y evita restaurar accesos revocados al repetirse. Desactiva el contenedor antiguo y la ruta genérica; no borra filas. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados. Todos los archivos SQL mantienen su consulta final de inventario DROP FUNCTION.
