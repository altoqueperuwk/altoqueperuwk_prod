# Calificaciones: bandeja propia y validez

Fecha: 7 de octubre de 2026. Desarrollo exclusivamente.

## Resultado de este bloque

La ruta `/compensaciones/calificaciones` deja de presentar el formulario genérico de evidencias. Presenta respuestas, requisitos de validez, ranking de aprobadas, distribución de estrellas, filtros y revisión por fila, conservando Untitled UI.

La consulta se limita al tipo `CALIFICACION_PRESENCIAL`. No mezcla el bono mensual por calificaciones ni Atención/registro presencial, aunque el catálogo los tenga en la misma categoría. Esos eventos continúan disponibles en la consulta general; no se eliminan ni migran aquí.

Todos los registros permanece aplazado por consulta al cliente. SafetyPay también permanece para el final. No se modifica Referidos ni Control en este bloque.

## Pantalla

- Cuatro indicadores: calificaciones visibles, pendientes, aprobadas y ganancia aprobada.
- Requisitos: DNI, comentario y asesor obligatorio. Edición solo con permiso `CONFIGURACION/CONFIGURAR`; sin permiso son de solo lectura.
- Ranking de los diez asesores con más aprobadas, incluyendo liquidadas. Empates ordenados por nombre e identificador, sin mostrar PK.
- Distribución de 1–5 estrellas, incluyendo categorías con cero respuestas.
- Búsqueda por asesor, DNI o comentario; filtros de asesor, estrellas, estado y mes. Consulta directa con debounce y paginación de servidor.
- Tabla: fecha, asesor, sede, estrellas, DNI, comentario, estado, ganancia aprobada y acciones.
- “No válidas” es un filtro derivado, no un nuevo estado persistido. Una respuesta pendiente puede ser no válida; esto no la convierte automáticamente en rechazada.
- Las filas no válidas para bono no ofrecen aprobación directa. Rechazar exige motivo; el backend también valida la aprobación desde cualquier otra ruta o detalle.
- Los resultados, ranking y distribución respetan los mismos filtros, antes de paginar. No se calculan a partir de la página visible ni de las primeras 200 filas.
- No hay alta manual, edición de respuestas ni conexión simulada a hojas externas en esta pantalla.

## Origen de respuestas: límite importante

El legacy describe respuestas conectadas a formularios/hojas por asesor. En el código inspeccionado no se encontró una integración equivalente. La nueva bandeja muestra eventos existentes en nuestra base de datos y lo indica expresamente.

No se copian respuestas de producción ni se inventan credenciales, webhooks o una fuente externa. La importación/sincronización sigue pendiente de identificar la fuente autorizada y su formato/identificador estable. No se declara Calificaciones funcionalmente equivalente al legacy hasta resolver esa entrada de datos y probarla.

Los eventos de este tipo conservan su relación operativa existente: no se retiró `requiere_operacion`, referencias de cliente ni validaciones de envío. Desactivar DNI obligatorio en validez no elimina los requisitos estructurales del flujo de captura existente. El asesor siempre debe resolverse a un colaborador para pagar; una respuesta anónima no genera una asignación ficticia.

## Reglas y efecto histórico

Por inferencia del texto productivo, únicamente 4 o 5 estrellas pueden aprobarse para bono. El importe no se fija en S/2: continúa usando la tarifa capturada y el cálculo existente. S/2 es la tarifa del fixture.

La política se guarda dentro de `tb_compensacion_evento_tipo.configuracion.validez_calificacion` para `CALIFICACION_PRESENCIAL`, sin cambiar la estructura de tablas. La RPC permite modificar únicamente tres booleanos; conserva el resto del JSON y registra usuario/fecha de actualización.

`f_private_compensacion_evento_tarifa_registro` captura la política junto a la tarifa. Cambios posteriores afectan a nuevos registros, no a los anteriores. Las calificaciones antiguas sin captura usan la política de compatibilidad: DNI obligatorio, comentario/asesor opcionales y 4 o 5 estrellas; para aprobar sigue siendo obligatorio identificar beneficiario. No se rellenan snapshots históricos ni se recalculan importes ya aprobados/liquidados.

Esta comprobación puede bloquear la aprobación de una respuesta antigua pendiente que antes no validaba estrellas. Es una corrección deliberada para impedir pagos sin los requisitos observados; no supone alterar pagos históricos.

El guardado de requisitos es inmediato para nuevas capturas, no una programación de tarifas. No se introducen versiones de matriz visibles.

## Seguridad y contratos

SQL 27, funciones nuevas:

- `f_private_compensacion_calificacion_valida(jsonb,text,bigint,jsonb)`: validación pura; sin ejecución pública.
- `f_put_compensacion_calificacion_validez(boolean,boolean,boolean)`: exige permiso de configuración y los tres booleanos no nulos.
- `f_get_compensacion_calificaciones(varchar,bigint,integer,varchar,date,date,integer,integer)`: exige consulta de Evidencias, aplica alcance GLOBAL/SEDE/PROPIO antes de construir listas de asesores, agregados y página. Página limitada a 100 filas, orden estable por fecha/id.

Funciones existentes actualizadas:

- `f_private_compensacion_evento_tarifa_registro`: captura requisitos del tipo sin recibirlos del navegador.
- `f_post_tb_compensacion_evento_resolver`: bloquea aprobación de `CALIFICACION_PRESENCIAL` no válida, manteniendo autoaprobación prohibida, permisos, cierres, deduplicación y tarifa capturada.

No hay nuevo endpoint de importación, cambio de roles, acceso a producción ni modificaciones en Operaciones.

## Despliegue y reversión

1. Respaldar/revisar definiciones y ACL de producción. Revisar especialmente respuestas pendientes antiguas antes de activar el nuevo bloqueo.
2. Confirmar catálogos del tipo/concepto y funciones previas de seguridad, creación y revisión.
3. Crear primero el helper privado de validez; después actualizar captura de tarifa y resolución. Crear las dos RPC públicas.
4. Revocar PUBLIC/anon; helpers privados también revocan authenticated. Conceder authenticated solo a las RPC públicas. Recargar caché PostgREST.
5. Publicar frontend tras backend; verificar perfiles GLOBAL/SEDE/PROPIO y configuración en solo lectura.

Se aplicaron selectivamente estas cinco definiciones en desarrollo, no el SQL 27 completo. El runner `scripts/calificaciones-legacy.cjs <ruta_pg> --apply` utiliza el helper que solo permite la conexión marcada development. Sin `--apply`, ejecuta pruebas sobre las definiciones existentes.

Sin ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutados. La consulta generadora DROP al final de SQL 27 incorpora estas funciones y conserva las afectadas por bloques anteriores. No ejecutar sus resultados automáticamente.

Para reversión, conservar datos y snapshots. Restaurar conjuntamente las definiciones/ACL respaldadas y el frontend anterior; no borrar políticas, respuestas ni revisiones para esconder incompatibilidades.

## Validación y límites

- 71 pruebas frontend en ocho archivos de Evidencias: bandeja propia, filtros, paginación, requisitos, lectura sin permisos, errores, descarte de respuestas obsoletas y ausencia de aprobación directa para no válidas; incluye regresiones de Llamadas y Tarjetas.
- TypeScript sin errores. No se ejecutó `npm run build`.
- 55 comprobaciones backend incluyendo fixture común, 205 respuestas y paginación de 11 páginas, ranking/distribución completos, exclusión del bono mensual, captura de políticas, compatibilidad histórica, aprobación 4/5, bloqueo de 3 estrellas, autorización de configuración, rol authenticated y denegación a anon, aislamiento PROPIO en respuestas/ranking/asesores.
- Pruebas bajo rollback: las 205 respuestas, políticas, permisos y roles temporales no permanecen en desarrollo. No se envió ningún formulario desde el navegador.
- Evidencia backend: `ejecuciones/calificaciones-legacy-2026-10-07T15-18-19-423Z/resultado.json`.
- DOM autenticado local a 1280 × 720: indicadores, requisitos, ranking/distribución vacíos, filtros y encabezados comprobados. [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/calificaciones-2026-10-07/calificaciones-top.jpg).

La lista del mes actual estaba vacía. No se certifican filas pobladas mediante DOM, modo oscuro, móvil, edición de respuestas ni sincronización externa. La cobertura de alcance SEDE replica la consulta previa y debe ampliarse con fixtures específicos de sedes antes de una aceptación integral.

La configuración conserva usuario/fecha de última modificación, pero no añade un historial de cada cambio de requisitos; los eventos sí retienen su política capturada.
