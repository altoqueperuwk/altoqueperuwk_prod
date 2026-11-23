# Consulta del cliente por DNI

- Llamadas y Tarjetas de terceros reutilizan `useClienteLookup` → `clienteService.getList` → `f_get_tb_cliente` para completar el nombre del cliente activo.
- Referidos muestra el nombre consultado junto al DNI y mantiene su validación de cliente registrado en el servidor.
- Evidencias, Incidencias, Pago Deuda y formularios asistidos ya reutilizaban la consulta; reciben también la corrección de concurrencia del hook.
- La búsqueda se realiza con el documento completo y una espera de 500 ms; se descartan respuestas de documentos anteriores y coincidencias parciales de la RPC.
- Llamadas y Tarjetas limpian el nombre al cambiar el documento y permiten ingreso manual si el cliente no existe o si falla la consulta. Un fallo de red se informa por separado.
- El formulario público de calificación no consulta ni expone datos personales de `tb_cliente`.
- Consultar el DNI no crea clientes ni modifica datos. No se modifican permisos.

## Guardado de Llamadas

- `f_post_compensacion_llamada_registrar` sincroniza el cliente al guardar, mediante las funciones existentes `f_get_tb_cliente`, `f_post_tb_cliente` y `f_patch_tb_cliente`.
- Si existe el DNI, actualiza únicamente el nombre; conserva teléfono, comunidad, estado y usuario original. Si no existe, crea un cliente activo atribuido al usuario autenticado.
- Guarda cliente y llamada en una sola transacción, vincula `id_cliente` en la referencia y conserva el nombre recibido como snapshot histórico de la llamada.
- Un reintento de la misma llamada no duplica clientes ni revierte ediciones posteriores del nombre. El registro por documento se serializa y maneja conflictos de creación con otros módulos.
- Pruebas PostgreSQL con rollback: creación, actualización, conservación de otros campos, reintentos y reversión de creación/actualización si falla el envío de la llamada.

Verificación DOM en desarrollo: el documento proporcionado en la captura completa «JHON SMITH» en Llamadas sin guardar una llamada.
