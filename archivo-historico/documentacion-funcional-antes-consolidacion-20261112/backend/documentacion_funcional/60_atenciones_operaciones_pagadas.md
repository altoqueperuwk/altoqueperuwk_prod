# Atenciones con operación pagada

## Aclaración vigente del negocio — 18/10/2026

El cliente contacta por Pancake, ATC lo atiende y Pagos desembolsa. Al finalizar, ATC registra manualmente la atención usando una operación ya pagada, creada por cualquier perfil. No se verifica contra Pancake ni se presume que el creador operativo fue el asesor. Se conservan una sola vinculación vigente, consulta propia y liberación administrativa con historial. Una liberación permite que otro asesor registre nuevamente la operación. Las referencias siguientes a rechazo por origen en baterías históricas describen la versión anterior, sustituida por esta regla.

DOM real verificado con ATC Ivonne: búsqueda combinada DNI 75530746 y código 00555701 devuelve la operación pagada por S/ 2,550.00 y muestra «Registrar esta atención». Se dejó el resultado abierto sin registrar la atención. Captura: `C:/Users/Lenovo/AppData/Local/Temp/atenciones-operacion-cualquier-perfil.png`. Build aprobado (advertencia previa de tamaño de bundle).

Aplicado únicamente en desarrollo: `atc-perfil-atenciones-2026-10-19T00-09-35-798Z`, SHA-256 `c4fb827142c9a447adfa9ca8b50728b0638e557737eb16e55d84a35455f40928`. Sin nuevas concesiones de permisos ni cambios estructurales adicionales. 32 comprobaciones backend aprobadas, incluyendo origen otro asesor/administrador, bloqueo de operación reclamada por otro asesor, liberación y posterior registro por un asesor distinto. Fixtures revertidos antes del commit. Frontend/servicio: 10 pruebas aprobadas. No se registraron atenciones reales para completar estas pruebas. Producción pendiente de aplicar las funciones actualizadas de 44, conservando permisos de ejecución y firmas anteriores.

Fecha: 18/10/2026. Implementado y aplicado solo en desarrollo.

## Navegación y acceso

- Gestión comercial → Mis atenciones para ATC; Atenciones para administrador.
- Ruta: /compensaciones/atenciones. Catálogo visible en Sistema → Permisos de usuario; misma política en frontend y backend, ahora con 16 rutas posibles ATC. No concede el resto de rutas.
- Rol 4 con permiso activo: consulta propia, búsqueda de operaciones pagadas disponibles de cualquier origen y registro propio. Administrador: consulta global y liberación; no registra a nombre de otros desde esta pantalla. Otros roles no se habilitan por inferencia.
- El SQL 44 crea el catálogo pero no asigna usuarios. Para verificar desarrollo se otorgó expresamente solo a los usuarios de ejemplo 20, 24 y 30 mediante RPC auditada, usando --grant-test-users. No se copiaron permisos a todo el rol.

## Reglas aplicadas

1. Familias comerciales admitidas: EFECTIVIZACION, POS, PAGO_DEUDA/PAGO_DE_DEUDA normalizadas. Solo estado PAGADO y sin marca de eliminación.
2. Identidad canónica de operación: COALESCE(id_operacion_padre,id), como el modelo actual de derivaciones. Una fila pagada derivada y su padre no generan dos atenciones. Se evalúa la última fila de la familia, no una fila pagada antigua.
3. Atribución manual: el asesor autenticado registra la operación que atendió en Pancake, independientemente del perfil que creó la operación, solicitó o desembolsó el dinero. El usuario operativo NO acredita la atención. Solo operaciones pagadas y sin vinculación vigente; no se modifica el origen, gestor ni datos económicos de la operación. No existe integración con Pancake: la veracidad de la declaración requiere revisión administrativa.
4. Fecha de atención: `tb_operacion_proceso.fecha_deposito_cliente` del archivo en la raíz; si falta en la raíz, la misma columna de la fila derivada efectiva. Nunca fecha_pagado ni fecha_registro. Mes en America/Lima. Si falta en ambas, no se ofrece para registro y la RPC exige corregir el origen. Fecha de registro independiente para auditoría. Una operación del mes anterior pagada/registrada ahora conserva el mes anterior; no se añade un límite que bloquee el registro tardío.
5. Unicidad: índice parcial por raíz para estado VIGENTE. Registro y liberación toman el mismo bloqueo de fila raíz; el registro además bloquea y revalida la fila efectiva pagada. Repetir una solicitud del mismo asesor devuelve la vinculación vigente en vez de duplicarla.
6. Liberación: solo administrador, motivo de 5 a 1000 caracteres, usuario y fecha conservados. La fila pasa a LIBERADA y deja de contabilizar; una nueva vinculación genera otra fila. La tabla muestra el motivo, actor y fecha de liberación.
7. Contadores: solo vinculaciones vigentes cuya operación sigue pagada/no eliminada. Anular o eliminar la operación deja el historial disponible pero excluye la atención del contador.
8. No modifica operaciones ni registra comisiones, premios, pagos o sueldos. El contador mensual de Colaborador del mes ahora toma ATENCIONES_WEB_OPERACIONES_V1, no importación Pancake. Aún no elige ganador ni acredita el bono sin las validaciones económicas correspondientes.

## Cambios SQL y orden de producción

Actualización de fecha maestra aplicada solo en desarrollo: `atc-perfil-atenciones-2026-10-19T00-15-58-218Z`, SHA-256 `44d2eb2a68cb17d1274f93e372d5e7eaeb1a4ca35da0e4803c5cf6d38988dac2`. 37 comprobaciones backend y 10 frontend/servicio aprobadas. Incluye cruce de mes al último segundo local, registro anterior sin trasladarlo al mes de pago, derivada que conserva fecha de raíz y rechazo sin fecha maestra. Fixtures revertidos. No se emitieron bonos ni se modificaron sueldos/cierres.

SQL 44 incluye UPDATE idempotente de atenciones previas cuya operación todavía tiene fecha maestra: corrige fecha_atencion y la fecha de snapshot; conserva fecha_anterior y marca fuente_fecha=FECHA_DEPOSITO_CLIENTE_V1. No altera operaciones ni estructura de tablas. Si la operación fue eliminada o carece de fecha, conserva el historial previo para revisión, sin inventar una fecha. En producción revisar/resguardar las filas afectadas antes de ejecutar la corrección; no recalcula liquidaciones cerradas ni paga ajustes automáticamente.

Validación ampliada posterior con rollback: `atc-perfil-atenciones-2026-10-19T00-17-31-306Z`, 40 comprobaciones aprobadas con el mismo hash SQL. Prueba de migración sobre una atención ficticia con fecha de pago antigua, conservación de fecha_anterior y segunda ejecución idempotente. Build aprobado con advertencia previa de bundle.

- 01.core_catalogos_permisos.sql: actualizar solo f_private_compensacion_atc_ruta_permitida para incluir la nueva ruta.
- 44.compensaciones_atenciones.sql: creación de tb_compensacion_atencion, índice único parcial, RLS y revocación de acceso directo. Las funciones validan identidad/ruta/estado pagado/unicidad; RPC públicas con EXECUTE solo para authenticated; helpers privados sin acceso de cliente.
- El ALTER TABLE habilita RLS y retira las FK de los dos IDs de operación en la misma sección de creación. Es intencional: deben sobrevivir las snapshots y auditoría si el flujo existente elimina un Excel de operaciones. Conservar las FK bloquearía dicho flujo. La existencia/estado se valida en RPC y en cada contador. No se eliminan filas de atenciones ni columnas.
- 43.compensaciones_atc_bonos_seguimiento.sql: instalar la revisión actual después de 44 para activar la fuente mensual propia.
- Todos los archivos afectados terminan con inventario de firmas DROP. Es SELECT informativo; no se ejecutó DROP FUNCTION.
- Producción: dentro de una transacción controlada aplicar helper de 01, luego 44, luego 43. Después el administrador concede la ruta a cada usuario autorizado. No copiar los permisos de las cuentas de prueba a producción. Respaldo previo y revisión de diferencias requeridos.

## Ejecutor y verificación

refactorizacion_compensaciones/scripts/atenciones-development.cjs rechaza cualquier destino que no esté marcado development mediante db-development.cjs. Rollback por defecto; --apply-development instala tras validar. --grant-test-users es una opción separada para las cuentas citadas. Usa bloqueo de despliegue compartido y conserva definición/ACL privada ignorada por Git, despliegue y SHA-256.

Último artefacto aplicado: refactorizacion_compensaciones/ejecuciones/atc-perfil-atenciones-2026-10-18T23-53-31-117Z. 19 comprobaciones aprobadas: búsqueda pagada propia, rechazo de pendiente/ajena, idempotencia, exclusión de ya reclamada, padre/derivada sin duplicación, asesor sin liberación ni tabla directa, aislamiento Ivonne/Nicolle, motivo obligatorio, liberación/nueva vinculación sin perder historia, anulada/eliminada sin contar, contador mensual conciliado, ruta revocada y anon denegado. Todos los datos ficticios de operaciones/atenciones y permisos temporales se revirtieron antes del commit del despliegue.

Las protecciones de concurrencia se implementan con bloqueo e índice único; esta batería acredita reintentos secuenciales y equivalencia padre/derivada, no simula dos sesiones reclamando simultáneamente. Debe incluirse esa prueba de carga en la aceptación de producción.

Frontend: 41 pruebas focalizadas aprobadas; ejecución amplia de Compensaciones: 433 aprobadas y 11 omitidas (suites backend opt-in). Build aprobado, con advertencia de tamaño de bundle existente. Componentes del flujo probados con servicios mock; DOM real de ATC verificó ruta, apertura y campos del formulario sin registrar operaciones reales.

La tabla real queda sin filas artificiales: los fixtures se revirtieron. No se aplicó nada en producción. El porcentaje integral ATC no se eleva solo por añadir esta opción: siguen pendientes la aceptación de todos los flujos manuales, reconocimiento económico mensual, aislamiento completo y conciliación de nómina/comprobante/cierre.

## Ajuste de búsqueda: DNI y código

- Registrar atención permite DNI del cliente, código o ambos. DNI exacto de ocho dígitos; código textual de 3 a 100 caracteres, conservando ceros iniciales. Ambos filtros se combinan con AND, nunca OR.
- La RPC nueva f_get_compensacion_atencion_operaciones(text,text) recibe el filtro ausente como NULL. La firma anterior de un parámetro se conserva como wrapper para no romper consumidores anteriores. EXECUTE solo authenticated y la misma comprobación de sesión/ruta, pago y disponibilidad.
- Se buscan operaciones pagadas disponibles sin restringir por usuario de origen. En derivaciones sin DNI/código/nombre se reutiliza el dato de la raíz, sin cambiar la operación persistida.
- Caso reportado 00555701: existe y está Pagado. La restricción anterior por origen impedía seleccionarla; esa restricción queda retirada por aclaración del negocio. El asesor puede encontrarla y registrarla si sigue libre, sin reasignar su origen operativo.
- Despliegue aplicado solo en desarrollo: atc-perfil-atenciones-2026-10-19T00-04-15-158Z (hora UTC del artefacto; fecha local 18/10). Sin nuevos permisos ni cambios de tablas en este ajuste. 25 comprobaciones de backend aprobadas al aplicar; prueba adicional de fallback padre/derivada ejecutada por separado con rollback.
- Pruebas frontend/servicio: 10 aprobadas (tres modalidades, filtros vacíos/DNI inválido, ceros iniciales, registro y liberación). Build y TypeScript aprobados. No se alteró la atribución de datos existentes para hacer pasar la prueba.
