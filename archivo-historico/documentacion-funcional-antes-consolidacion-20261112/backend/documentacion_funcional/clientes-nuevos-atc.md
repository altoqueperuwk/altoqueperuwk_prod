# Registro Nuevo y efectivización — ATC

La ruta `/compensaciones/atenciones` muestra para ATC un registro de clientes nuevos, no una captura de operaciones ya pagadas. Administracion conserva el flujo de atenciones y liberaciones existente; el ranking de atenciones sigue usando su fuente original.

- Se consulta la existencia de DNI/CE sin exponer nombres de otros clientes. La comprobacion se repite al guardar, bajo bloqueo transaccional y restriccion unica de documento. Un cliente existente no se duplica ni cambia de creador.
- La fila se guarda en `tb_cliente`, con usuario y fecha determinados por servidor. No hay fecha retroactiva, asignacion manual de asesor ni estado elegible enviado por cliente.
- `ESPERANDO_OPERACION`: no hay operacion y el plazo sigue abierto.
- `OPERACION_PENDIENTE`: existe una operacion pendiente creada durante la ventana; todavia no habilita el bono.
- `BONO_HABILITADO`: primera operacion pagada entre el registro y las 168 horas siguientes, ambos extremos incluidos. Se excluyen operaciones eliminadas. La fuente coincide con `CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS` de la preliquidacion de 30: `id_cliente` y `coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro)`.
- `BLOQUEADO`: plazo vencido sin pago valido; un pago posterior no lo habilita. Los estados se calculan desde datos operativos vigentes, no son estados manuales ni una nueva orden de pago.

El mes filtra por fecha de registro del cliente en America/Lima; el vinculo de operaciones revisa la ventana completa aunque cruce al mes siguiente. Los siete dias son 168 horas desde la fecha/hora del servidor. Solo se lista al creador autenticado. La pantalla vuelve a consultar cada minuto y al recuperar foco; no requiere un job ni una tarea programada para vencer registros. Si la pantalla esta cerrada, la siguiente consulta calcula el estado actualizado.

El bono habilitado sigue sujeto al importe, reglas, revision y pago de Sueldos. No se modifican las formulas de sueldo ni el ledger de atenciones SafetyPay/Pancake, ni se generan pagos automaticamente desde esta pantalla. Clientes historicos propios tambien aparecen, porque son la misma fuente ya usada por Sueldos.

La columna Comisión muestra un unico importe por cliente: toma la primera operacion pagada elegible, consulta las reglas publicadas mediante `f_private_compensacion_reglas_fecha` (dependencia 22) y aplica plan, cargo, sede, fecha de pago, prioridad, rango de monto y tope del concepto `COMISION_REGISTRO_EFECTIVIZACION`. No fija S/ 0.70 en codigo. Una segunda operacion no multiplica el bono ni crea otra fila. Cuando no tiene importe de comision positivo muestra Pendiente. Es comision habilitada, no constancia de un bono ya desembolsado. El KPI Comisión suma los importes habilitados de todos los clientes propios registrados en el mes seleccionado, sin limitarse a la pagina ni a los filtros de la tabla, y muestra S/ 0.00 cuando no hay importes. El campo interno `ganancia` se conserva por compatibilidad.

## Estado operativo y Pago Deuda

La tabla separa Estado operacion (junto a Monto operado) de Estado bono. Puede mostrar Procesado o Pendiente comision aun cuando el bono siga en seguimiento. Sin movimiento muestra Sin operacion.

La fuente comun de 57 admite Efectivizacion, POS, Link Pago/Link Web y Pago Deuda. Selecciona la fila final vigente de la familia; no rescata una fila pagada anterior cuando existe una derivada posterior. Pago Deuda excluye SOLICITUD, RETORNO y RETORNO_DIRECTO como acreditacion: la fila BANCO final debe estar Pagado, la raiz debe estar Pagado y, si existe una comision positiva configurada, debe existir el INGRESO PAGO_DEUDA_COMISION de esa raiz. Con comision cero, el cierre Pagado de raiz/banco sigue siendo obligatorio; se respeta la omision de movimiento que hace el core. El monto mostrado es el monto bancario de la operacion, no la comision cobrada.

El mismo predicado se aplica a clientes nuevos en simulacion de Sueldos (30), nuevos cierres (32), productividad abierta (33) y validacion (34). No modifica operaciones, cobros, pagos ya realizados ni snapshots de cierres existentes. Sigue habiendo una sola primera conversion por cliente dentro de 168 horas.

Para Pago Deuda, la fecha de conversion toma la mas reciente entre el pago bancario, el pago de raiz y el ingreso de comision. Asi, un retorno o pago intermedio antiguo no permite acreditar una comision cobrada despues de las 168 horas. El ejecutor tambien comprueba este vencimiento y que Sueldos no genere el bono tardio.

Instalar primero el helper privado de 57, despues solo las funciones afectadas de 30/32/33/34 y el listado de 55. En una instalacion desde cero, 57 requiere las tablas operativas de 03/04 y debe preceder a 30 porque esta funcion es SQL. El ejecutor `clientes-operacion-final-development.cjs` aplica el predicado sobre las definiciones economicas ya desplegadas para no publicar otros cambios locales pendientes. `--apply-development` conserva funciones despues de revertir fixtures. Verifica retorno/intermedio, comision faltante, final bancario, bono unico, simulacion de Sueldos y POS/Link/Efectivizacion.

## Formulario, filtros y edicion

El registro permanece visible en el panel principal, con campos en una fila responsiva como `/atencion/cliente`: Tipo Doc., Nro. Documento, Nombre, WhatsApp y Comunidad (ATK1 preseleccionada y modificable). No expone Estado ni requiere abrir un popup de alta. Al completar ocho digitos DNI o nueve CE valida automaticamente tras 250 ms, sin boton Validar. Mientras consulta muestra Validando documento; errores permiten reintentar. El resultado abre un popup con Alert, tanto Cliente apto como El cliente ya existe. Cerrarlo conserva los datos. Guardar exige validacion positiva del documento actual; cambiar tipo/numero invalida respuestas pendientes, evitando aplicar resultados tardios de otro documento. Cancelar limpia el formulario sin ocultarlo. Guardar/Cancelar se alinean a la derecha. La comunidad se valida activa en servidor. La edicion conserva su dialogo y solo revalida automaticamente si cambia el documento/tipo, excluyendo su propio registro.

Los filtros se ordenan Tipo Doc., Buscar, Estado, Desde, Hasta, Periodo, Limpiar y Actualizar. Buscar acepta documento o nombre parcial sin distinguir mayusculas/minusculas, usando el parametro existente `p_documento`; no se limita a digitos. La tabla separa DNI y Cliente en columnas independientes. Periodo es mes de registro; las fechas son inclusivas en America/Lima y acotan ese mes. Los filtros y paginacion se aplican en servidor. Los KPI siguen representando el mes completo.

La columna Acciones ofrece Editar solo para clientes propios dentro de 168 horas y sin ninguna operacion vinculada. Se puede corregir nombre, documento/tipo, WhatsApp y comunidad, conservando creador, estado activo y fecha original. Incluso una operacion pendiente o eliminada impide editar, tanto por ID de cliente como por documento. No se permite usar un documento de otro cliente ni uno con operaciones huerfanas existentes. La validacion de edicion excluye solo el cliente propio.

La RPC de 56 repite las restricciones al guardar bajo bloqueo de cliente. Como Operaciones no tiene FK de cliente para serializar altas, toma antes un bloqueo SHARE breve de la tabla operativa; los INSERT/UPDATE concurrentes se serializan con la comprobacion. Timeout de tres segundos con aviso de reintento, sin cambiar funciones bancarias. No se reabre el plazo al editar.

Aplicar 55 actualizado y luego 56. Se eliminan las firmas anteriores de validacion, registro y listado para agregar exclusion propia, comunidad y filtros; se restablecen permisos y se recarga PostgREST. No hay ALTER TABLE ni columnas nuevas. El ejecutor de desarrollo instala ambos archivos idempotentemente y comprueba edicion propia, documento duplicado/ajeno, vencimiento y operacion pendiente, ademas de filtros y las pruebas previas.

## Instalacion y verificacion

Aplicar `55.compensaciones_clientes_nuevos_atc.sql` despues de 02, 03 y 44. No hay cambios de tablas. Los helpers privados no pueden ejecutarse directamente y las RPC solo permiten ATC activo con permiso de Atenciones.

`node refactorizacion_compensaciones/scripts/clientes-nuevos-development.cjs --apply-development` instala solo en desarrollo confirmado. Revierte clientes, operaciones y permisos de prueba antes de conservar las funciones. Comprueba duplicados, atribucion, pendiente, pagado, vencimiento, limite exacto de 168 horas, aislamiento, sesion y permisos.

## Correccion de atribucion al operar desde otro perfil

Las actualizaciones de comunidad, datos, comisiones recurrentes y carga masiva conservan ahora `tb_cliente.id_usuario` cuando ya esta informado: representa al creador para Registro Nuevo, no al ultimo operador. Un usuario distinto puede crear o pagar la operacion sin apropiarse del registro. La operacion conserva su propio creador/gestor y los calculos de Sueldos no se redefinen.

Instalar solo `f_patch_tb_cliente`, `f_patch_tb_cliente_comision_recurrente` y `f_post_tb_cliente_carga_masiva` de 02, y solo `f_patch_tb_operacion_proceso_comision_recurrente` de 03. **No ejecutar 02/03 completos sobre una base existente**: contienen otros pasos de instalacion y recreacion de historiales.

El ejecutor `clientes-creador-development.cjs` extrae exclusivamente esas cuatro definiciones. Verifica un registro ATC seguido de alta y pago reales de Efectivizacion por administrador, importacion y cambios de comision; revierte todos los fixtures. Incluye una reparacion individual del cliente 12744 / DNI 87542144 a Ivonne (usuario 24), validada contra el historial existente y contra la operacion pagada 5644145656. No hace reparaciones masivas ni deduce creadores de historiales ambiguos. `--apply-development` aplica funciones y esta reparacion exclusivamente en desarrollo.
