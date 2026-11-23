# 3. Modelo de datos relacionado

Verificado en CREATE TABLE y funciones locales; el anexo incorpora las
declaraciones relacionadas. Un campo ID utilizado en JOIN no implica que exista
una FOREIGN KEY: contrastar siempre la restricción en la declaración.

| Entidad | Grano y campos relevantes | Relaciones funcionales |
|---|---|---|
| tb_operacion_proceso | Una fila de proceso o etapa; id, servicio, rutas origen/destino, DNI, cliente, depósito, transferencia, comisiones, estados, fechas, empresa/cuentas ingreso/salida | id_operacion_padre agrupa etapas; id_operacion_match relaciona retorno; cierres de ingreso y salida separan ciclos |
| tb_operacion_caja | Movimiento contable interno; id, id_caja, id_operacion_proceso, tipo_origen, tipo_movimiento, montos ingreso/salida/gasto/ganancia, estado y cierre | No equivale automáticamente a una transferencia ejecutada por el banco; puede provenir de gestión manual o del proceso |
| tb_caja_operativa | Saldo persistido y acumulados por empresa/cuenta; fecha_apertura, saldo_inicial/actual/total y acumulados | Recurso transaccional compartido; operaciones distintas pueden competir por esta fila |
| tb_caja_operativa_cierre | Snapshot histórico por caja, fecha_apertura/cierre, importes y kpi_snapshot | Este es el nombre verificado; no asumir tb_caja_cierre por la referencia preliminar del requerimiento |
| tb_ruta_operacion_caja | Habilitación y contexto de una cuenta dentro de una ruta | No es el movimiento ni el cierre; alimenta empresas y cuenta activa del frontend |
| tb_ruta_operacion_kpi | Metadatos/resumen legado de ruta | Existen lectores v2 sobre operaciones; no declarar obsoleta toda esta entidad por una migración parcial |
| tb_empresa_cuenta_bancaria | Une empresa y banco con comisiones de ingreso/salida, ITF, mínimos y estado | La política de disponibilidad puede incluir reglas por ID de cuenta, no solo banco |
| tb_reglas_efectivizacion | Servicio, banco, comunidad, tipo de depósito, comisión %, mínimo de depósito, comisión mínima y estado | Regla base; pueden intervenir overrides recurrentes del cliente |
| tb_cliente | Documento/tipo, comunidad y comisiones recurrentes | DNI de ocho y CE de nueve son contextos distintos; normalizaciones de archivos deben quedar trazables |
| tb_empresa, tb_banco, tb_comunidad, tb_codigo_servicio, tb_estado | Catálogos | No asignar significado universal a un número de estado sin consultar contexto/nombre y predicados |
| tb_operacion_proceso_eliminada | Estado anterior, snapshot de movimientos, actor/fecha de eliminación | Evidencia técnica de recuperación, independiente del mensaje de UI |
| tb_pago_deuda_match_distribucion | Retorno, deuda y monto asignado | Un retorno puede explicar varias deudas; UNIQUE del par y monto positivo delimitan distribución |
| tb_recaudacion_regla_abono | Reglas/configuración de cortes y abono donde estén consumidas | La existencia de configuración no demuestra que sustituya las excepciones hardcodeadas |

## Relaciones para conciliar

Identidad técnica: id de operación, id de movimiento y caja/cuenta. Identidad
bancaria: código/referencia, documento, fecha/hora, cuenta e importe. No son
intercambiables. Una familia de deuda puede tener padre e hijos bancarios y una
efectivización puede aparecer como derivada enviada/atendida. Las relaciones
pueden ser uno a muchos o muchos a uno en el plano económico.

Las columnas id_caja_cierre, id_caja_cierre_ingreso e id_caja_cierre_salida tienen
funciones distintas. Consultarlas por separado evita asignar todo el proceso
al día en que se finalizó el pago. Los montos de la operación son snapshots de
cálculo; los de caja representan deltas. Un cambio de regla vigente no acredita
que operaciones antiguas se hayan recalculado.

Las tablas *_his y snapshots registran historia en varios módulos. Su presencia
no certifica una bitácora completa de todas las llamadas ni del archivo bancario
original; revisar triggers y retención real antes de diseñar evidencias futuras.

La vista `v_ruta_operacion_metadata` está declarada en
`05.ruta_operacion_y_cajas.sql:579` y es utilizada por lectores de KPI. Su acceso
directo está revocado para PUBLIC, anon y authenticated en el script. Diferenciar
esa vista de tb_ruta_operacion_kpi evita asumir que un lector v2 sigue leyendo
todos los acumulados legados. Los nombres de tablas del inventario se limitan a
tb_*; no incluyen variables PL/pgSQL que empiezan por v_.


## Anexo de declaraciones verificadas

Incluye entidades citadas por las funciones alcanzadas. Los ALTER posteriores pueden ampliar la declaración: se listan sus ubicaciones. No supone que el esquema desplegado coincida.

### tb_banco

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:808](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:808)

```sql
CREATE TABLE IF NOT EXISTS public.tb_banco (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL,
  nombre_abreviatura character varying,
  nombre_equivalencia jsonb NOT NULL DEFAULT '[]'::jsonb,
  flag_permite_deposito boolean NOT NULL DEFAULT false,
  tipo character varying NOT NULL,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_banco_pkey PRIMARY KEY (id)
);
```

- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:830](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:830).
### tb_banco_his

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:835](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:835)

```sql
CREATE TABLE IF NOT EXISTS public.tb_banco_his AS
TABLE public.tb_banco
WITH NO DATA;
```

- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:845](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:845).
### tb_caja_operativa

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2514](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2514)

```sql
CREATE TABLE IF NOT EXISTS public.tb_caja_operativa (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_empresa bigint NOT NULL,
  id_empresa_cuenta_bancaria bigint NOT NULL,
  saldo_inicial numeric NOT NULL DEFAULT 0,
  saldo_total numeric NOT NULL DEFAULT 0,
  saldo_actual numeric NOT NULL DEFAULT 0,
  total_recaudado numeric NOT NULL DEFAULT 0,
  ingresos numeric NOT NULL DEFAULT 0,
  ingresos_retenido numeric NOT NULL DEFAULT 0,
  fuera_horario numeric NOT NULL DEFAULT 0,
  gastos numeric NOT NULL DEFAULT 0,
  ganancia numeric NOT NULL DEFAULT 0,
  ganancia_retenido numeric NOT NULL DEFAULT 0,
  salida numeric NOT NULL DEFAULT 0,
  operaciones integer NOT NULL DEFAULT 0,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_apertura timestamp with time zone NOT NULL DEFAULT now(),
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_caja_operativa_pkey PRIMARY KEY (id),
  CONSTRAINT tb_caja_operativa_unique UNIQUE (id_empresa, id_empresa_cuenta_bancaria),
  CONSTRAINT tb_caja_operativa_saldo_inicial_check CHECK (saldo_inicial >= 0),
  CONSTRAINT tb_caja_operativa_total_recaudado_check CHECK (total_recaudado >= 0),
  CONSTRAINT tb_caja_operativa_ingresos_check CHECK (ingresos >= 0),
  CONSTRAINT tb_caja_operativa_ingresos_retenido_check CHECK (ingresos_retenido >= 0),
  CONSTRAINT tb_caja_operativa_gastos_check CHECK (gastos >= 0),
  CONSTRAINT tb_caja_operativa_ganancia_check CHECK (ganancia >= 0),
  CONSTRAINT tb_caja_operativa_ganancia_retenido_check CHECK (ganancia_retenido >= 0),
  CONSTRAINT tb_caja_operativa_salida_check CHECK (salida >= 0),
  CONSTRAINT tb_caja_operativa_operaciones_check CHECK (operaciones >= 0),
  CONSTRAINT tb_caja_operativa_fk_empresa FOREIGN KEY (id_empresa) REFERENCES public.tb_empresa(id),
  CONSTRAINT tb_caja_operativa_fk_empresa_cuenta FOREIGN KEY (id_empresa_cuenta_bancaria) REFERENCES public.tb_empresa_cuenta_bancaria(id),
  CONSTRAINT tb_caja_operativa_fk_estado FOREIGN KEY (id_estado) REFERENCES public.tb_estado(id),
  CONSTRAINT tb_caja_operativa_fk_usuario FOREIGN KEY (id_usuario) REFERENCES public.tb_usuario(id)
);
```

- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2560](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2560).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2574](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2574).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2583](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2583).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2592](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2592).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2595](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2595).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2608](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2608).
### tb_caja_operativa_cierre

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3128](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3128)

```sql
CREATE TABLE IF NOT EXISTS public.tb_caja_operativa_cierre (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_caja bigint NOT NULL,
  id_empresa bigint NOT NULL,
  id_empresa_cuenta_bancaria bigint NOT NULL,
  saldo_inicial numeric NOT NULL DEFAULT 0,
  saldo_total numeric NOT NULL DEFAULT 0,
  saldo_actual numeric NOT NULL DEFAULT 0,
  total_recaudado numeric NOT NULL DEFAULT 0,
  ingresos numeric NOT NULL DEFAULT 0,
  ingresos_retenido numeric NOT NULL DEFAULT 0,
  fuera_horario numeric NOT NULL DEFAULT 0,
  gastos numeric NOT NULL DEFAULT 0,
  ganancia numeric NOT NULL DEFAULT 0,
  ganancia_retenido numeric NOT NULL DEFAULT 0,
  salida numeric NOT NULL DEFAULT 0,
  operaciones integer NOT NULL DEFAULT 0,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_apertura timestamp with time zone NOT NULL,
  fecha_cierre timestamp with time zone NOT NULL DEFAULT now(),
  kpi_snapshot jsonb,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_caja_operativa_cierre_pkey PRIMARY KEY (id),
  CONSTRAINT tb_caja_operativa_cierre_fk_caja FOREIGN KEY (id_caja) REFERENCES public.tb_caja_operativa(id),
  CONSTRAINT tb_caja_operativa_cierre_fk_empresa FOREIGN KEY (id_empresa) REFERENCES public.tb_empresa(id),
  CONSTRAINT tb_caja_operativa_cierre_fk_empresa_cuenta FOREIGN KEY (id_empresa_cuenta_bancaria) REFERENCES public.tb_empresa_cuenta_bancaria(id),
  CONSTRAINT tb_caja_operativa_cierre_fk_estado FOREIGN KEY (id_estado) REFERENCES public.tb_estado(id),
  CONSTRAINT tb_caja_operativa_cierre_fk_usuario FOREIGN KEY (id_usuario) REFERENCES public.tb_usuario(id)
);
```

- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3168](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3168).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3182](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3182).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3193](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3193).
### tb_cliente

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:13](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:13)

```sql
CREATE TABLE IF NOT EXISTS public.tb_cliente (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  tipo_documento bigint NOT NULL DEFAULT 1,
  numero_documento character varying NOT NULL,
  nombre character varying,
  celular bigint,
  id_comunidad bigint,
  comision_servicio_recurrente numeric,
  comision_monto_extra_servicio_recurrente numeric,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_cliente_pkey PRIMARY KEY (id),
  CONSTRAINT tb_cliente_documento_unique UNIQUE (tipo_documento, numero_documento)
);
```

- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:43](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:43).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:48](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:48).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:52](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:52).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:62](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:62).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:72](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:72).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:82](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:82).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:102](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:102).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:119](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:119).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:120](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:120).
### tb_cliente_his

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:145](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:145)

```sql
CREATE TABLE public.tb_cliente_his AS
TABLE public.tb_cliente
WITH NO DATA;
```

### tb_codigo_servicio

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:646](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:646)

```sql
CREATE TABLE IF NOT EXISTS public.tb_codigo_servicio (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL,
  tipo character varying NOT NULL,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_codigo_servicio_pkey PRIMARY KEY (id)
);
```

### tb_codigo_servicio_his

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:656](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:656)

```sql
CREATE TABLE IF NOT EXISTS public.tb_codigo_servicio_his AS
TABLE public.tb_codigo_servicio
WITH NO DATA;
```

### tb_comunidad

[backend/backend_implementacion/01.core_catalogos_permisos.sql:534](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:534)

```sql
CREATE TABLE IF NOT EXISTS public.tb_comunidad (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_comunidad_pkey PRIMARY KEY (id)
);
```

### tb_comunidad_his

[backend/backend_implementacion/01.core_catalogos_permisos.sql:543](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:543)

```sql
CREATE TABLE IF NOT EXISTS public.tb_comunidad_his AS
TABLE public.tb_comunidad
WITH NO DATA;
```

### tb_empresa

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1025](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1025)

```sql
CREATE TABLE IF NOT EXISTS public.tb_empresa (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL,
  abreviatura character varying,
  flag_transferencia boolean NOT NULL DEFAULT false,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_empresa_pkey PRIMARY KEY (id)
);
```

- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1045](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1045).
### tb_empresa_cuenta_bancaria

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1227](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1227)

```sql
CREATE TABLE IF NOT EXISTS public.tb_empresa_cuenta_bancaria (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_empresa bigint NOT NULL,
  id_banco bigint NOT NULL,
  flag_por_sol_comision_banco_ingreso boolean NOT NULL DEFAULT false,
  comision_itf_ingreso_salida numeric NOT NULL DEFAULT 0,
  comision_banco_ingreso numeric NOT NULL DEFAULT 0,
  comision_minimo_banco_ingreso numeric NOT NULL DEFAULT 0,
  comision_igv_banco_ingreso numeric NOT NULL DEFAULT 0,
  comision_transf_banco_salida numeric NOT NULL DEFAULT 0,
  comision_transf_inter_banco_salida numeric NOT NULL DEFAULT 0,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_empresa_cuenta_bancaria_pkey PRIMARY KEY (id)
);
```

- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1253](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1253).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1268](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1268).
- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1275](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1275).
### tb_estado

[backend/backend_implementacion/01.core_catalogos_permisos.sql:74](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:74)

```sql
CREATE TABLE IF NOT EXISTS public.tb_estado (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_estado_pkey PRIMARY KEY (id)
);
```

### tb_estado_his

[backend/backend_implementacion/01.core_catalogos_permisos.sql:82](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:82)

```sql
CREATE TABLE IF NOT EXISTS public.tb_estado_his AS
TABLE public.tb_estado
WITH NO DATA;
```

### tb_operacion_caja

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5303](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5303)

```sql
CREATE TABLE IF NOT EXISTS public.tb_operacion_caja (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_caja bigint NOT NULL,
  id_operacion_caja_relacionada bigint,
  id_operacion_proceso bigint,
  tipo_origen character varying NOT NULL,
  tipo_movimiento character varying NOT NULL,
  id_codigo_servicio bigint,
  nombre_codigo_servicio character varying,
  dni_cliente character varying,
  nombre_cliente character varying,
  codigo_operacion character varying,
  id_categoria_movimiento bigint,
  nombre_categoria_movimiento character varying,
  detalle character varying,
  id_empresa bigint NOT NULL,
  nombre_empresa character varying NOT NULL,
  id_empresa_cuenta_bancaria bigint NOT NULL,
  id_banco bigint NOT NULL,
  nombre_banco character varying NOT NULL,
  id_banco_tercero bigint,
  nombre_banco_tercero character varying,
  id_empresa_contraparte bigint,
  nombre_empresa_contraparte character varying,
  id_empresa_cuenta_bancaria_contraparte bigint,
  id_banco_contraparte bigint,
  nombre_banco_contraparte character varying,
  monto_ingreso numeric NOT NULL DEFAULT 0,
  monto_gasto numeric NOT NULL DEFAULT 0,
  monto_ganancia numeric NOT NULL DEFAULT 0,
  monto_salida numeric NOT NULL DEFAULT 0,
  flag_contabiliza_operacion boolean NOT NULL DEFAULT true,
  saldo_anterior numeric NOT NULL DEFAULT 0,
  saldo_actual numeric NOT NULL DEFAULT 0,
  id_estado bigint NOT NULL,
  nombre_estado character varying,
  id_usuario bigint,
  nombre_usuario character varying,
  tipo_facturacion character varying DEFAULT 'Boleta',
  id_caja_cierre bigint,
  fecha_caja_cierre timestamp with time zone,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_operacion_caja_pkey PRIMARY KEY (id),
  CONSTRAINT tb_operacion_caja_tipo_mov_check CHECK (UPPER(tipo_movimiento) IN ('INGRESO', 'SALIDA')),
  CONSTRAINT tb_operacion_caja_monto_ingreso_check CHECK (monto_ingreso >= 0),
  CONSTRAINT tb_operacion_caja_monto_gasto_check CHECK (monto_gasto >= 0),
  CONSTRAINT tb_operacion_caja_monto_ganancia_check CHECK (monto_ganancia >= 0),
  CONSTRAINT tb_operacion_caja_monto_salida_check CHECK (monto_salida >= 0),
  CONSTRAINT tb_operacion_caja_fk_caja FOREIGN KEY (id_caja) REFERENCES public.tb_caja_operativa(id),
  CONSTRAINT tb_operacion_caja_fk_relacionada FOREIGN KEY (id_operacion_caja_relacionada) REFERENCES public.tb_operacion_caja(id),
  CONSTRAINT tb_operacion_caja_fk_operacion_proceso FOREIGN KEY (id_operacion_proceso) REFERENCES public.tb_operacion_proceso(id),
  CONSTRAINT tb_operacion_caja_fk_categoria FOREIGN KEY (id_categoria_movimiento) REFERENCES public.tb_categoria_operacion_caja(id),
  CONSTRAINT tb_operacion_caja_fk_estado FOREIGN KEY (id_estado) REFERENCES public.tb_estado(id),
  CONSTRAINT tb_operacion_caja_fk_usuario FOREIGN KEY (id_usuario) REFERENCES public.tb_usuario(id)
);
```

- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5366](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5366).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5374](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5374).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5382](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5382).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5390](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5390).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5398](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5398).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5406](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5406).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5414](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5414).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5419](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5419).
- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5422](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5422).
### tb_operacion_carga_excel

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:16](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:16)

```sql
CREATE TABLE IF NOT EXISTS public.tb_operacion_carga_excel (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre_archivo character varying,
  ruta character varying,
  id_empresa_ingreso bigint,
  nombre_empresa_ingreso character varying,
  id_empresa_cuenta_ingreso bigint,
  id_banco bigint,
  nombre_banco character varying,
  filas_procesadas integer NOT NULL DEFAULT 0,
  filas_omitidas integer NOT NULL DEFAULT 0,
  filas_error integer NOT NULL DEFAULT 0,
  id_usuario bigint,
  nombre_usuario character varying,
  fecha_carga timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_operacion_carga_excel_pkey PRIMARY KEY (id)
);
```

### tb_operacion_proceso

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:74](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:74)

```sql
CREATE TABLE IF NOT EXISTS public.tb_operacion_proceso (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_codigo_servicio bigint,
  nombre_codigo_servicio character varying,
  tipo_servicio character varying,
  id_comunidad bigint,
  nombre_comunidad character varying,
  nombre_tipo_deposito character varying,
  id_cliente bigint,
  dni_cliente character varying,
  nombre_cliente character varying,
  email_cliente character varying,
  id_banco_cliente bigint,
  nombre_banco_cliente character varying,
  monto_deposito_cliente numeric,
  codigo_operacion_deposito_cliente character varying,
  fecha_deposito_cliente timestamp with time zone,
  id_empresa_ingreso bigint,
  nombre_empresa_ingreso character varying,
  id_empresa_cuenta_ingreso bigint,
  id_banco_empresa_cuenta_ingreso bigint,
  nombre_banco_empresa_cuenta_ingreso character varying,
  flag_por_sol_comision_banco_ingreso boolean,
  comision_banco_ingreso numeric,
  comision_minimo_banco_ingreso numeric,
  comision_igv_banco_ingreso numeric,
  resultado_comision_banco_ingreso numeric,
  monto_itf_ingreso numeric,
  comision_servicio numeric,
  monto_minimo_deposito_servicio numeric,
  comision_minima_servicio numeric,
  comision_monto_extra_servicio numeric,
  resultado_comision_servicio numeric,
  id_empresa_salida bigint,
  nombre_empresa_salida character varying,
  id_empresa_cuenta_salida bigint,
  id_banco_empresa_cuenta_salida bigint,
  nombre_banco_empresa_cuenta_salida character varying,
  id_empresa_salida_origen bigint,
  nombre_empresa_salida_origen character varying,
  id_empresa_cuenta_salida_origen bigint,
  id_banco_empresa_cuenta_salida_origen bigint,
  nombre_banco_empresa_cuenta_salida_origen character varying,
  comision_transf_banco_salida numeric,
  comision_transf_inter_banco_salida numeric,
  resultado_comision_banco_salida numeric,
  monto_transferencia_cliente numeric,
  monto_itf_salida numeric,
  id_banco_cliente_transferencia bigint,
  nombre_banco_cliente_transferencia character varying,
  id_estado bigint,
  nombre_estado character varying,
  id_usuario bigint,
  nombre_usuario character varying,
  id_usuario_gestor bigint,
  nombre_usuario_gestor character varying,
  id_usuario_reasignado bigint,
  nombre_usuario_reasignado character varying,
  id_usuario_solicitud bigint,
  nombre_usuario_solicitud character varying,
  id_operacion_padre bigint,
  id_operacion_match bigint,
  tipo_flujo_pago_deuda character varying,
  ruta_origen character varying,
  ruta_destino character varying,
  flag_derivado boolean NOT NULL DEFAULT false,
  fecha_derivacion timestamp with time zone,
  id_usuario_deriva bigint,
  nombre_usuario_deriva character varying,
  flag_retenido boolean NOT NULL DEFAULT false,
  flag_fuera_horario boolean NOT NULL DEFAULT false,
  fecha_retencion timestamp with time zone,
  fecha_fuera_horario timestamp with time zone,
  id_usuario_retiene bigint,
  id_usuario_fuera_horario bigint,
  nombre_usuario_retiene character varying,
  motivo_retencion text,
  motivo_fuera_horario text,
  fecha_pendiente timestamp with time zone,
  fecha_pagado timestamp with time zone,
  error_motivo character varying,
  observacion_tiempo text,
  tipo_facturacion character varying DEFAULT 'Boleta',
  tipo_recaudacion_sf character varying,
  id_carga_excel bigint,
  nombre_carga_excel character varying,
  fecha_carga_excel timestamp with time zone,
  id_caja_cierre bigint,
  fecha_caja_cierre timestamp with time zone,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_operacion_proceso_pkey PRIMARY KEY (id),
  CONSTRAINT tb_operacion_proceso_fk_carga_excel FOREIGN KEY (id_carga_excel) REFERENCES public.tb_operacion_carga_excel(id)
);
```

- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:186](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:186).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:203](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:203).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:206](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:206).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:210](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:210).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:219](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:219).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:241](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:241).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:244](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:244).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:250](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:250).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:278](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:278).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:327](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:327).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:335](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:335).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:343](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:343).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:351](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:351).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:359](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:359).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:367](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:367).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:375](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:375).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:383](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:383).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:391](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:391).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:399](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:399).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:407](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:407).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:415](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:415).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:423](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:423).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:430](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:430).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:437](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:437).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:444](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:444).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:451](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:451).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:459](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:459).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:467](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:467).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:475](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:475).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:483](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:483).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:491](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:491).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:499](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:499).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:507](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:507).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:515](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:515).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:523](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:523).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:535](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:535).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:540](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:540).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:557](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:557).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:569](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:569).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:577](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:577).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:585](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:585).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:593](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:593).
- Evolución de tabla: [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:601](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:601).
### tb_operacion_proceso_eliminada

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:848](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/03.operacion_proceso_y_excel.sql:848)

```sql
CREATE TABLE IF NOT EXISTS public.tb_operacion_proceso_eliminada (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_operacion_proceso bigint NOT NULL,
  id_estado_anterior bigint,
  nombre_estado_anterior character varying,
  flag_retenido_anterior boolean NOT NULL DEFAULT false,
  movimientos_snapshot jsonb NOT NULL DEFAULT '[]'::jsonb,
  id_usuario bigint,
  fecha_eliminacion timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_operacion_proceso_eliminada_pkey PRIMARY KEY (id),
  CONSTRAINT tb_operacion_proceso_eliminada_uq UNIQUE (id_operacion_proceso),
  CONSTRAINT tb_operacion_proceso_eliminada_fk_operacion
    FOREIGN KEY (id_operacion_proceso) REFERENCES public.tb_operacion_proceso(id),
  CONSTRAINT tb_operacion_proceso_eliminada_fk_estado
    FOREIGN KEY (id_estado_anterior) REFERENCES public.tb_estado(id),
  CONSTRAINT tb_operacion_proceso_eliminada_fk_usuario
    FOREIGN KEY (id_usuario) REFERENCES public.tb_usuario(id)
);
```

### tb_pago_deuda_empresa_comision

[backend/backend_implementacion/04.pago_deuda.sql:11](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/04.pago_deuda.sql:11)

```sql
CREATE TABLE IF NOT EXISTS public.tb_pago_deuda_empresa_comision (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_empresa bigint NOT NULL,
  id_empresa_cuenta_bancaria bigint NOT NULL,
  billetera_digital character varying,
  flag_deposito_comision boolean NOT NULL DEFAULT false,
  id_estado bigint NOT NULL DEFAULT 1,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_pago_deuda_empresa_comision_pkey PRIMARY KEY (id),
  CONSTRAINT tb_pago_deuda_empresa_comision_fk_empresa FOREIGN KEY (id_empresa) REFERENCES public.tb_empresa(id),
  CONSTRAINT tb_pago_deuda_empresa_comision_fk_cuenta FOREIGN KEY (id_empresa_cuenta_bancaria) REFERENCES public.tb_empresa_cuenta_bancaria(id)
);
```

### tb_pago_deuda_match_distribucion

[backend/backend_implementacion/04.pago_deuda.sql:29](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/04.pago_deuda.sql:29)

```sql
CREATE TABLE IF NOT EXISTS public.tb_pago_deuda_match_distribucion (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_operacion_retorno bigint NOT NULL REFERENCES public.tb_operacion_proceso(id),
  id_pago_deuda bigint NOT NULL REFERENCES public.tb_operacion_proceso(id),
  monto numeric(18,2) NOT NULL CHECK (monto > 0),
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  UNIQUE (id_operacion_retorno, id_pago_deuda),
  CHECK (id_operacion_retorno <> id_pago_deuda)
);
```

- Evolución de tabla: [backend/backend_implementacion/04.pago_deuda.sql:41](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/04.pago_deuda.sql:41).
### tb_pos

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1852](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1852)

```sql
CREATE TABLE IF NOT EXISTS public.tb_pos (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_pos_pkey PRIMARY KEY (id)
);
```

### tb_recaudacion_lote

[backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:163](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:163)

```sql
CREATE TABLE IF NOT EXISTS public.tb_recaudacion_lote (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ruta character varying NOT NULL,
  id_empresa bigint NOT NULL,
  id_empresa_cuenta_bancaria bigint NOT NULL,
  fecha_inicio timestamp with time zone NOT NULL,
  fecha_corte timestamp with time zone NOT NULL,
  fecha_estimada_abono date NOT NULL,
  fecha_liberacion timestamp with time zone NOT NULL,
  fecha_abono_real timestamp with time zone,
  estado character varying NOT NULL DEFAULT 'PENDIENTE_CORTE',
  total_operaciones integer NOT NULL DEFAULT 0,
  monto_total numeric NOT NULL DEFAULT 0,
  id_estado bigint NOT NULL DEFAULT 1,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  fecha_actualizacion timestamp with time zone
);
```

### tb_recaudacion_lote_operacion

[backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:185](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:185)

```sql
CREATE TABLE IF NOT EXISTS public.tb_recaudacion_lote_operacion (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_lote bigint NOT NULL REFERENCES public.tb_recaudacion_lote(id) ON DELETE CASCADE,
  id_operacion_proceso bigint NOT NULL REFERENCES public.tb_operacion_proceso(id) ON DELETE CASCADE,
  id_operacion_caja bigint,
  monto numeric NOT NULL DEFAULT 0,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now()
);
```

### tb_recaudacion_regla_abono

[backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:19](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:19)

```sql
CREATE TABLE IF NOT EXISTS public.tb_recaudacion_regla_abono (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  ruta character varying NOT NULL,
  id_empresa bigint NOT NULL,
  id_empresa_cuenta_bancaria bigint NOT NULL,
  hora_corte time without time zone NOT NULL DEFAULT '00:00',
  dias_habiles_abono integer NOT NULL DEFAULT 1,
  hora_liberacion time without time zone NOT NULL DEFAULT '00:00',
  base_calculo_abono character varying NOT NULL DEFAULT 'DEPOSITO',
  flag_liberacion_automatica boolean NOT NULL DEFAULT false,
  id_estado bigint NOT NULL DEFAULT 1,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  fecha_actualizacion timestamp with time zone
);
```

- Evolución de tabla: [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:50](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:50).
### tb_reglas_efectivizacion

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1544](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1544)

```sql
CREATE TABLE IF NOT EXISTS public.tb_reglas_efectivizacion (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  id_codigo_servicio bigint NOT NULL,
  id_banco bigint,
  id_comunidad bigint,
  tipo_deposito character varying,
  comision_servicio numeric NOT NULL DEFAULT 0,
  monto_minimo_deposito_servicio numeric NOT NULL DEFAULT 0,
  comision_minima_servicio numeric NOT NULL DEFAULT 0,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_reglas_efectivizacion_pkey PRIMARY KEY (id)
);
```

- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1569](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1569).
### tb_reglas_efectivizacion_his

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1586](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1586)

```sql
CREATE TABLE IF NOT EXISTS public.tb_reglas_efectivizacion_his AS
TABLE public.tb_reglas_efectivizacion
WITH NO DATA;
```

- Evolución de tabla: [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1581](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1581).
### tb_rol

[backend/backend_implementacion/01.core_catalogos_permisos.sql:211](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:211)

```sql
CREATE TABLE IF NOT EXISTS public.tb_rol (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_rol_pkey PRIMARY KEY (id)
);
```

### tb_ruta_operacion_caja

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:12](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:12)

```sql
CREATE TABLE IF NOT EXISTS public.tb_ruta_operacion_caja (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  ruta character varying NOT NULL,
  id_empresa bigint NOT NULL,
  id_empresa_cuenta_bancaria bigint NOT NULL,
  flag_caja_ingreso_principal boolean NOT NULL DEFAULT false,
  id_estado bigint NOT NULL DEFAULT 1,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_ruta_operacion_caja_pkey PRIMARY KEY (id),
  CONSTRAINT tb_ruta_operacion_caja_fk_empresa FOREIGN KEY (id_empresa) REFERENCES public.tb_empresa(id),
  CONSTRAINT tb_ruta_operacion_caja_fk_empresa_cuenta FOREIGN KEY (id_empresa_cuenta_bancaria) REFERENCES public.tb_empresa_cuenta_bancaria(id),
  CONSTRAINT tb_ruta_operacion_caja_fk_estado FOREIGN KEY (id_estado) REFERENCES public.tb_estado(id),
  CONSTRAINT tb_ruta_operacion_caja_fk_usuario FOREIGN KEY (id_usuario) REFERENCES public.tb_usuario(id)
);
```

- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:37](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:37).
### tb_ruta_operacion_kpi

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:550](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:550)

```sql
CREATE TABLE IF NOT EXISTS public.tb_ruta_operacion_kpi (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  ruta character varying NOT NULL,
  caja_inicial numeric NOT NULL DEFAULT 0,
  caja_actual numeric NOT NULL DEFAULT 0,
  total_recaudado numeric NOT NULL DEFAULT 0,
  ingresos numeric NOT NULL DEFAULT 0,
  salidas numeric NOT NULL DEFAULT 0,
  gastos_operacionales numeric NOT NULL DEFAULT 0,
  ganancias numeric NOT NULL DEFAULT 0,
  ingresos_retenidos numeric NOT NULL DEFAULT 0,
  fuera_horario numeric NOT NULL DEFAULT 0,
  pendiente_depositar numeric NOT NULL DEFAULT 0,
  total_efectivizacion integer NOT NULL DEFAULT 0,
  total_pago_deuda integer NOT NULL DEFAULT 0,
  id_estado bigint NOT NULL DEFAULT 1,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_ruta_operacion_kpi_pkey PRIMARY KEY (id),
  CONSTRAINT tb_ruta_operacion_kpi_unique UNIQUE (ruta),
  CONSTRAINT tb_ruta_operacion_kpi_fk_estado FOREIGN KEY (id_estado) REFERENCES public.tb_estado(id),
  CONSTRAINT tb_ruta_operacion_kpi_fk_usuario FOREIGN KEY (id_usuario) REFERENCES public.tb_usuario(id)
);
```

- Evolución de tabla: [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:574](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:574).
### tb_sucursal

[backend/backend_implementacion/01.core_catalogos_permisos.sql:359](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:359)

```sql
CREATE TABLE IF NOT EXISTS public.tb_sucursal (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL,
  direccion character varying,
  celular character varying,
  email character varying,
  id_estado bigint NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_sucursal_pkey PRIMARY KEY (id)
);
```

### tb_usuario

[backend/backend_implementacion/01.core_catalogos_permisos.sql:685](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:685)

```sql
CREATE TABLE IF NOT EXISTS public.tb_usuario (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  username character varying NOT NULL UNIQUE,
  password character varying,
  email character varying NOT NULL UNIQUE,
  nombre character varying NOT NULL,
  auth_user_id uuid,
  flag_super_admin boolean NOT NULL DEFAULT false,
  id_rol bigint NOT NULL,
  id_estado bigint NOT NULL,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_usuario_pkey PRIMARY KEY (id)
);
```

- Evolución de tabla: [backend/backend_implementacion/01.core_catalogos_permisos.sql:703](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:703).
- Evolución de tabla: [backend/backend_implementacion/01.core_catalogos_permisos.sql:706](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:706).
- Evolución de tabla: [backend/backend_implementacion/01.core_catalogos_permisos.sql:709](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:709).
- Evolución de tabla: [backend/backend_implementacion/01.core_catalogos_permisos.sql:742](D:/empresa/altoqueperuwk_prod/backend/backend_implementacion/01.core_catalogos_permisos.sql:742).
