[20.compensaciones_seguridad_personal_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql)
- f_private_compensacion_contexto
- f_private_compensacion_evento_contexto
Restringe las rutas y acciones del rol Facturación a su alcance propio; conserva la administración y los perfiles ATC/Jefatura. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; las consultas DROP finales solo enumeran firmas.

[29.compensaciones_incidencias_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/29.compensaciones_incidencias_funciones.sql)
- f_private_compensacion_incidencia_validar_alcance
- f_get_tb_compensacion_incidencia_catalogo
- f_post_tb_compensacion_incidencia
- f_post_tb_compensacion_incidencia_resolver
- f_get_tb_compensacion_incidencia
Separa las auditorías especializadas, impide autoaprobación y no asigna el premio general de reportante a Facturación. Integra el descuento cronológico de uniforme/indisciplina y devuelve el importe real. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; las consultas DROP finales solo enumeran firmas.

[30.compensaciones_preliquidacion_funciones.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql)
- f_private_compensacion_liquidacion_simular
Integra una sola vez las auditorías aprobadas y recalcula uniforme/indisciplina de Facturación; conserva el motor de Jefatura. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; las consultas DROP finales solo enumeran firmas.

[59.compensaciones_mis_bonos_descuentos.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql)
- f_private_compensacion_mis_bonos_catalogo
- f_private_compensacion_mis_bonos_datos
Añade los diez conceptos personales del rol Facturación y su cargo vigente, sin ampliar el alcance a terceros ni cambiar tarifas. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; las consultas DROP finales solo enumeran firmas.

[66.compensaciones_facturacion.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/66.compensaciones_facturacion.sql)
- f_private_compensacion_facturacion_ruta_permitida
- f_get_compensacion_facturacion
Incorpora la política de rutas y el panel personal basado en asignación y configuración efectiva. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; las consultas DROP finales solo enumeran firmas.

[67.compensaciones_facturacion_auditoria.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/67.compensaciones_facturacion_auditoria.sql)
- f_private_compensacion_facturacion_auditoria_contexto
- f_private_compensacion_facturacion_auditoria_codigo
- f_get_compensacion_facturacion_auditoria_contexto
- f_private_compensacion_facturacion_auditoria_operacion
- f_get_compensacion_facturacion_auditoria_operaciones
- f_private_compensacion_facturacion_auditoria_bloquear
- f_post_compensacion_facturacion_auditoria_guardar
- f_get_compensacion_facturacion_auditoria
- f_post_compensacion_facturacion_auditoria_resolver
- f_private_compensacion_facturacion_auditoria_detalles
Registra y consulta hallazgos propios, vincula operaciones reales y reserva la resolución a Administración independiente. Conserva evidencia, tarifa e historial; evita recompensas duplicadas. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; las consultas DROP finales solo enumeran firmas.

[68.compensaciones_facturacion_permisos.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/68.compensaciones_facturacion_permisos.sql)
Migración idempotente de permisos existentes: habilita opciones correspondientes y desactiva las ajenas al perfil. Conserva permisos operativos y excepciones administrativas. No redefine funciones. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; las consultas DROP finales solo enumeran firmas.

[69.compensaciones_facturacion_descuentos.sql](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/69.compensaciones_facturacion_descuentos.sql)
- f_private_compensacion_facturacion_descuento_incidente
Calcula el descuento desde la penalidad registrada: primer hecho sin multa, uniforme diario único y pérdida previa del bono. Función privada sin escrituras. No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado; las consultas DROP finales solo enumeran firmas.

