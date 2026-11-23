# Llamadas: registro compacto, contacto y filtros

## Alcance

Ruta: `/compensaciones/llamadas`. Orden: título y descripción, KPIs, formulario siempre visible y tabla con filtros. En escritorio el formulario usa una fila: DNI, nombre, celular opcional, Guardar y Cancelar. En pantallas estrechas se adapta sin ocultar campos. Cancelar limpia los datos sin crear registros ni cerrar el formulario.

Descripción: «Registra llamadas contestadas. Si el jefe lo aprueba, suma S/ 0.20 al colaborador.» La tarifa del backend sigue siendo la autoridad del cálculo; no se cambió para esta entrega.

## Cliente y registro

- Ocho dígitos de DNI activan automáticamente la consulta existente de clientes activos en `tb_cliente`, con debounce de 500 ms.
- Si existe, se completan nombre y celular. Cambiar el DNI limpia los datos anteriores; Guardar queda deshabilitado durante la consulta.
- Si no existe, se exige nombre y se crea al guardar la llamada. Celular opcional, entre 7 y 15 dígitos si se informa.
- La nueva RPC `f_post_compensacion_llamada_contacto` reutiliza la RPC original de registro, con sus permisos, vínculo al colaborador, creación/actualización del cliente y estado pendiente. Actualiza el celular con `f_patch_tb_cliente` dentro de la misma transacción. No informa aprobación automática.
- No informar celular conserva el existente; no lo borra. El campo actual de la tabla es bigint y se conserva ese esquema.
- Mantiene el bloqueo e idempotencia por usuario y UUID. Un reintento no duplica cliente ni llamada. Reutilizar la misma clave con otro celular falla.
- La RPC original y su firma siguen disponibles; no se modifica Operaciones/Interbank.

## Filtros

Búsqueda por DNI, cliente o usuario registrador; estado pendiente/aprobado/rechazado; Todo tiempo, Hoy, Esta semana o Este mes. Semana comienza lunes, fechas en America/Lima. El selector mensual usa botones Untitled UI y popover/dialog React Aria con 12 meses, navegación anual y Todos los meses. Elegir período rápido limpia el mes; elegir mes restablece Todo tiempo. Los filtros se aplican automáticamente y vuelven a la página 1.

El cambio en `f_get_tb_compensacion_evento` amplía únicamente la coincidencia de texto para llamadas al nombre/username del registrador, sin alterar el alcance personal existente.

## SQL y despliegue

1. Instalar únicamente la definición actualizada de `f_get_tb_compensacion_evento` del archivo 27, conservando sus ACL; no ejecutar todo el archivo para este cambio puntual.
2. Instalar `50.compensaciones_llamadas_contacto.sql`, después de las dependencias 02, 27 y 37.
3. Recargar caché de PostgREST (`NOTIFY pgrst, 'reload schema'`) y desplegar frontend.

No hay ALTER TABLE, DROP COLUMN ni borrados. Las consultas DROP al final de ambos archivos solo generan sentencias para diagnóstico; no las ejecutan.

Aplicado y probado solo en desarrollo mediante:

```text
node refactorizacion_compensaciones/scripts/llamadas-contacto-development.cjs <ruta/node_modules/pg> --apply-development
```

Sin el flag, el ejecutor instala temporalmente las funciones para probarlas y revierte todo. Con el flag, primero revierte fixtures y luego instala únicamente las funciones en otra transacción. Exige `DATABASE_ENVIRONMENT=development`. Producción pendiente, no modificada.

## Evidencias

- Base de datos: `refactorizacion_compensaciones/ejecuciones/llamadas-contacto-2026-10-19T05-43-41-428Z/`. Incluye respaldo, despliegue acotado y resultados de creación atómica, idempotencia, celular omitido, búsqueda por usuario, aislamiento entre asesoras y denegación anónima. Fixtures revertidos.
- Frontend: `archivo-historico/outputs/llamadas-contacto-2026-10-19/`, pruebas, captura general, calendario y DOM de autocompletado. La verificación DOM no registra llamadas ni modifica clientes.
