# Llamadas: registro simple equivalente al legacy

Fecha: 7 de octubre de 2026. Alcance: exclusivamente Llamadas dentro de Compensaciones. SafetyPay sigue reservado para el último bloque.

## Experiencia de uso

- Dos campos: DNI del cliente y Nombre del cliente.
- Una acción: Guardar llamada. No se pide fecha, beneficiario, enlace ni selección de borrador/envío.
- Fecha y colaborador se obtienen en el servidor desde la sesión autenticada. No hay beneficiario por defecto arbitrario.
- Guardar deja la llamada PENDIENTE en una sola transacción; no la aprueba ni paga automáticamente.
- Indicadores: Pendientes, Aprobadas y Rechazadas. Los borradores anteriores no se eliminan: siguen accesibles en Todos los registros y en las consultas sin filtro de estado.
- Tabla: Cliente, DNI, Registrado por/sede, Fecha, Comisión, Estado y Acciones.
- Aprobar directamente para tarifa fija o por unidad; esta última cuenta una llamada. Si la tarifa requiere otros datos, se abre la revisión existente.
- Rechazar solicita motivo. Las acciones respetan por separado APROBAR y REVISAR; no se ofrecen para registros propios ni eventos ya resueltos. La RPC vuelve a validar permisos, alcance, periodo y segregación de funciones.
- Filtros de búsqueda, estado y mes directos, con espera de 250 ms para evitar una consulta por tecla. No hay Consultar/Limpiar en esta pantalla.

## Inferencias adoptadas

El registro sencillo corresponde a `LLAMADA_CONTACTO` y beneficia al colaborador activo del usuario que lo registra. DNI de ocho dígitos y nombre son obligatorios. Si falta la asociación usuario-colaborador o el permiso de registro, se informa y bloquea el formulario; no se crea ni vincula un colaborador automáticamente.

Para igualar el legacy se admite un cliente identificado por DNI/nombre aunque no exista en `tb_cliente`. No se crea un cliente artificial. Se conserva la referencia externa y sus datos snapshot; esta excepción está limitada a `LLAMADA_CONTACTO`. Los otros tipos mantienen la exigencia de cliente vinculado.

El concepto actual exige sustento. La RPC guarda un registro estructurado `REGISTRO_LLAMADA` con documento, nombre, usuario y fecha. No se presenta como audio, archivo externo ni prueba de que la llamada se contestó. El revisor sigue siendo responsable de aprobar/rechazar. El detalle identifica explícitamente este sustento como datos de captura sin adjuntos.

La fecha del servidor y el periodo usan America/Lima. La comisión se toma de la tarifa aplicable capturada al registrar; no se fija S/0.20 en el frontend. Ese valor solo se usa en los fixtures de prueba.

## Backend y migración

Archivo: `backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql`.

1. Actualizar `f_get_tb_compensacion_evento`: búsqueda por nombre/DNI del cliente en datos, y límites de fecha en America/Lima.
2. Actualizar `f_post_tb_compensacion_evento_enviar`: admitir la referencia externa validada exclusivamente para `LLAMADA_CONTACTO`.
3. Crear `f_get_compensacion_llamada_contexto()`: asociación activa y capacidades del actor para la UI, usando EVIDENCIAS/CONSULTAR.
4. Crear `f_post_compensacion_llamada(varchar,varchar,uuid)`: EVIDENCIAS/REGISTRAR, validaciones, beneficiario/fecha de sesión, captura, envío atómico y respuesta idempotente.
5. Aplicar los permisos del archivo: REVOKE a PUBLIC/anon, GRANT EXECUTE a authenticated. Recargar caché de PostgREST.
6. Publicar el frontend después del backend. Si falta la nueva RPC, el formulario falla cerrado, sin permitir un registro incompleto.

La clave UUID del intento se conserva al reintentar con el mismo DNI/nombre. El backend la liga al usuario, serializa por esa clave y reutiliza el evento existente, sin repetir el envío. Una clave usada con datos distintos se rechaza. Llamadas distintas del mismo cliente están permitidas cuando son registros nuevos deliberados; no se impone unicidad por DNI.

No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado. La consulta final genera sugerencias DROP para despliegue controlado; no se ejecutan automáticamente. Conserva además las funciones afectadas por bloques anteriores del mismo archivo.

El runner `scripts/llamadas-simple.cjs <ruta_pg> --apply` solo admite la conexión marcada DEVELOPMENT por el helper existente y despliega selectivamente las cuatro funciones de este bloque. No ejecutar este runner contra producción ni sustituir la configuración para evitar su control de entorno.

Antes de migrar producción, respaldar las definiciones/ACL actuales y revisar el archivo acumulado. Para reversión frontend se puede recuperar la versión previa; no retirar a ciegas la compatibilidad con referencias externas si ya existen nuevas llamadas registradas. Los datos y revisiones deben conservarse.

## Validación cerrada

- 54 pruebas frontend aprobadas en seis archivos de Evidencias.
- TypeScript sin errores; no se ejecutó npm run build.
- 58 comprobaciones backend en desarrollo, incluyendo el fixture común: guardado pendiente, asociación automática, tarifa S/0.20, aprobación por otro usuario, rechazo con motivo, ausencia de autoaprobación, reintento sin duplicación ni revisión repetida, rechazo de cambio de payload, envío fallido sin borrador residual, DNI/nombre inválidos, colaborador inactivo, permisos diferenciados, rol authenticated y denegación real a anon.
- Se comprobó que la referencia externa no habilita Calificaciones, y que la búsqueda encuentra DNI/nombre del cliente.
- Definiciones confirmadas en desarrollo; fixtures y cambios temporales de roles/permisos completamente revertidos.
- Evidencia backend: `ejecuciones/llamadas-simple-2026-10-07T14-34-06-115Z/resultado.json`.
- DOM autenticado y captura: `capturas/llamadas-simple-2026-10-07/llamadas.jpg` y `dom.md`. La sesión de Administrador no tiene colaborador activo asociado; se verificó el aviso y bloqueo, sin alterar esa cuenta.

## Límites

El DOM de la sesión actual no contiene filas de llamadas y no se enviaron formularios desde el navegador. Registro/aprobación/rechazo con datos poblados se verificaron con pruebas de componentes y RPC bajo rollback, no con un recorrido DOM poblado. No se declara una nueva validación móvil ni de concurrencia multi-conexión; sí se verifica el doble clic en frontend y el reintento secuencial idempotente en backend.

Este bloque no simplifica todavía los formularios de Calificaciones, Tarjetas erróneas u Otros bonos ni reorganiza Control. El formulario genérico sigue disponible en Todos los registros para los flujos existentes. Producción y Operaciones permanecen sin cambios.
