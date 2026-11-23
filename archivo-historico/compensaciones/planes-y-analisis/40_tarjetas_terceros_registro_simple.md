# Tarjetas erróneas: registro simple

Fecha: 7 de octubre de 2026. Continuación de la auditoría DOM del bloque 39.

## Directriz actual

Todos los registros queda para el final, pendiente de que el usuario consulte su significado al cliente. No se cambia su alcance ni se implementa una consulta global en este bloque. SafetyPay también permanece al final.

Se implementa Tarjetas erróneas en frontend y backend. Calificaciones, Referidos y navegación de Control continúan pendientes; no se consideran cerrados por este cambio.

## Flujo entregado

- DNI y nombre del cliente, fecha detectada, tipo fijo Tarjeta de terceros y notas opcionales.
- Una sola acción: Guardar tarjeta. Creación y envío pendiente en la misma transacción RPC.
- Sin selección manual de beneficiario, hora, borrador o sustento obligatorio adicional.
- Identidad, colaborador activo y permisos resueltos desde la sesión en servidor.
- Tres indicadores: pendientes, aprobadas y rechazadas. Búsqueda, estado y mes directos.
- Tabla: cliente, DNI, detectado por/sede, fecha detectada, bono aprobado, estado, notas y acciones.
- Aprobar/rechazar por fila reutiliza la revisión segura de Llamadas. El rechazo exige motivo; aprobar tarifas no simples abre el detalle. No se permite autoaprobación.
- Se conserva la distinción entre bono pendiente y aprobado: no se presenta un importe previsto como dinero aprobado.

## Backend e inferencias

`f_post_compensacion_tarjeta_tercero(varchar,varchar,date,varchar,uuid)` utiliza el tipo existente `SEGURIDAD_TARJETA`. Captura la tarifa mediante el flujo existente, sin fijar S/10 en la función. S/10 solo es la tarifa del fixture de prueba.

La referencia de cliente puede ser externa con DNI de ocho dígitos y nombre. No crea clientes artificiales ni requiere que el cliente ya tenga una operación. `f_post_tb_compensacion_evento_enviar` admite esta referencia solo para Llamada y Seguridad de tarjeta; los demás tipos conservan la validación previa.

El sustento `REGISTRO_TARJETA_TERCERO` es una declaración estructurada del operador. No representa foto, número de tarjeta, validación bancaria ni prueba externa. El detalle lo explica expresamente y la revisión sigue siendo obligatoria. No se fabrican últimos cuatro dígitos para satisfacer metadatos históricos del catálogo.

La fecha de detección se guarda a medianoche de Lima, con período del mes detectado. La fecha de registro conserva la auditoría del servidor. Por inferencia se rechazan fechas futuras, nombres vacíos/de más de 200 caracteres y notas de más de 2000. Las validaciones de asignación, tarifas y períodos del flujo existente siguen vigentes.

UUID por intento, ligado al usuario y serializado con advisory lock transaccional. Mismo payload y UUID reutilizan el evento; un cambio de DNI, nombre, fecha o notas con esa clave se rechaza. El frontend conserva datos y clave tras error de red y bloquea el doble clic. No se impone unicidad global por DNI: detecciones distintas pueden ser legítimas.

## Migración y reversión

1. Revisar/respaldar las definiciones y ACL de producción antes de publicar; este bloque solo se aplicó a desarrollo.
2. Confirmar que existen el tipo activo `SEGURIDAD_TARJETA`, su concepto/reglas y la RPC de contexto compartida del bloque 38.
3. Actualizar `f_post_tb_compensacion_evento_enviar` y crear `f_post_compensacion_tarjeta_tercero` desde SQL 27.
4. Revocar ejecución a PUBLIC/anon y concederla a authenticated. Actualizar la caché PostgREST.
5. Publicar frontend después del backend. No modificar cuentas para eludir la falta de vínculo a colaborador.

No hay ALTER TABLE, DROP COLUMN ni DROP FUNCTION ejecutado. SQL 27 conserva al final la consulta generadora DROP, incluyendo las funciones afectadas acumuladas. No ejecutar sus resultados automáticamente.

El runner `scripts/tarjetas-simple.cjs <ruta_pg> --apply` usa exclusivamente la conexión marcada como desarrollo por `db-development.cjs`. Las pruebas usan rollback. Sin `--apply`, solo prueba las funciones ya desplegadas.

Para reversión se puede recuperar frontend anterior, manteniendo datos y revisiones. No retirar referencias externas indiscriminadamente cuando ya existan tarjetas capturadas con este flujo.

## Verificación

- 63 pruebas frontend de Evidencias aprobadas en siete archivos.
- TypeScript: sin errores. No se ejecutó `npm run build`.
- 48 comprobaciones backend en desarrollo, incluyendo fixture común: guardado pendiente, identidad/beneficiario automáticos, fecha/notas, reintento idempotente, revisión única, datos inválidos, ausencia de autoaprobación, envío fallido sin borrador residual, colaborador inactivo, permiso denegado, roles authenticated/anon, aprobación con tarifa 10 y rechazo con motivo.
- 58 comprobaciones de regresión backend de Llamadas aprobadas después del cambio de referencias externas.
- Fixtures, permisos y roles temporales revertidos.
- Reporte tarjetas: `ejecuciones/tarjetas-simple-2026-10-07T15-01-05-148Z/resultado.json`.
- Regresión llamadas: `ejecuciones/llamadas-simple-2026-10-07T15-01-17-647Z/resultado.json`.
- DOM local comprobó formulario, indicadores, filtros y columnas. [Captura](../archivo-historico/refactorizacion_compensaciones/capturas/tarjetas-simple-2026-10-07/tarjetas.jpg).

## Límites

La sesión local de administrador no tiene colaborador activo vinculado: formulario bloqueado con aviso, sin alterar la cuenta. La tabla del período estaba vacía. Guardado/aprobación/rechazo se comprobaron con componentes y RPC en rollback, no mediante envío DOM. No se certifica aquí un recorrido poblado, móvil ni concurrencia multiconexión.

La captura corresponde a tema claro; se mantienen componentes Untitled UI y tokens semánticos para ambos temas. No se modificó producción, Operaciones ni la configuración de usuarios.
