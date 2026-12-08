# Pase a produccion: operaciones (08/12/2026)

Incluye filas observadas de la carga masiva, reinicio de transferencia y de
devolucion en Pago Deuda TC, y eliminar comision en Pago Deuda.

Los archivos solo agregan 2 tablas y 8 funciones. No modifican funciones
existentes ni datos.

## Orden (editor SQL de Supabase, un archivo a la vez)

1. `00_verificacion_previa.sql`: todo debe decir OK. Si algo dice FALTA, detenerse.
2. `01_carga_observada.sql`
3. `02_pago_deuda_reversion.sql`
4. `99_verificacion.sql`: 8 funciones y 2 tablas.
5. Recien despues, publicar la web (push a `main`).

El SQL va antes que la web: la web nueva llama funciones que aun no existirian.

## Si algo sale mal

Volver a la version anterior de la web y ejecutar `90_reversa.sql`. Los reinicios
o eliminaciones ya hechos no se deshacen solos: `tb_pago_deuda_reversion` guarda
como estaba cada operacion antes.

## Ya instalado en produccion (no repetir)

- `37` conciliacion.
- Consulta mas rapida de `f_get_tb_pago_deuda` (`04`).
- Indices de `03` y `05` (`idx_tb_operacion_proceso_match`, `_padre`,
  `idx_tb_operacion_caja_cierre`).

## Comprobacion en pantalla despues de publicar

- Carga Masiva: cargar un archivo y revisar "filas observadas".
- Banco, pestaña Pago Deuda TC: iconos por paso y sus avisos.
- Operaciones, Pago Deuda: "Eliminar Comision" con una solicitud en paso 4 que
  realmente necesite correccion; "Confirmar Comision" exige elegir la cuenta.
