# 03. Modelo de datos de Operaciones

> Corte: 19/11/2026. **Verificado** significa comprobado en el código local, no ejecutado en desarrollo o producción. **Inferido**, **Propuesto** y **Pendiente** señalan expresamente otros niveles de evidencia.


## Entidades y relaciones principales

```mermaid
flowchart LR
  E[tb_empresa] --> C[tb_empresa_cuenta_bancaria]
  B[tb_banco] --> C
  C --> CA[tb_caja_operativa]
  CA --> CI[tb_caja_operativa_cierre]
  R[tb_ruta_operacion_caja] --> CA
  X[tb_operacion_carga_excel] --> OP[tb_operacion_proceso]
  OP --> OC[tb_operacion_caja]
  CA --> OC
  OP --> F[Familia padre / match]
  OP --> D[tb_pago_deuda_match_distribucion]
  OP --> A[tb_recaudacion_lote_operacion]
  A --> L[tb_recaudacion_lote]
  OP --> CI
  OC --> CI
```

Las flechas muestran vínculos funcionales. **No todas son FK declaradas**: el DDL literal por entidad abajo permite comprobar cuáles están impuestas en PostgreSQL. Un campo `id_*` no implica una FK. Por ejemplo, el CREATE inicial de `tb_operacion_proceso` sólo declara explícitamente la FK de carga Excel; muchos vínculos se resuelven por funciones y campos desnormalizados.

## Granos y campos que no deben confundirse

| Entidad / campo | Grano y uso |
|---|---|
| Proceso, `id` | Identidad interna estable; código bancario no sustituye la PK. |
| `id_codigo_servicio`, `tipo_servicio`, `ruta_origen/destino` | Catálogo, tipo comercial y contexto de atención. Son dimensiones distintas. |
| `dni_cliente`, `id_cliente`, nombres copiados | Documento y snapshot; no atribuir duplicidad bancaria sólo por DNI. |
| `codigo_operacion_deposito_cliente` | Texto del origen; ceros significativos excepto normalización comparativa específica de SafetyPay. No convertir a Number. |
| `monto_deposito_cliente`, transferencia, resultados de comisión | Importes económicos separados; los ALTER activos preservan centavos numeric(18,2) en campos principales. |
| Empresa/cuenta/banco de ingreso y salida | Propietario del dinero recibido y responsable de atención; pueden diferir. |
| `id_empresa_salida_origen` y relacionados | Conservan contexto previo al derivar; no reemplazarlo por destino actual al auditar. |
| `id_empresa_pos/nombre_empresa_pos`, `id_pos/nombre_pos` | Comercio y proveedor POS; diferentes de la empresa bancaria. |
| `id_operacion_padre`, `id_operacion_match`, tipo de flujo | Familia comercial y enlaces; un match múltiple además requiere el puente de distribución. |
| `id_caja_cierre` | Asociación global heredada. |
| `id_caja_cierre_ingreso/salida` | Reconocimiento independiente de ambas piernas; se añaden en evolución DDL. |
| `fecha_deposito_cliente` | Momento del depósito del banco; filtros importación/retención. |
| `fecha_registro` | Momento de registro interno; varias consultas de ciclo y asistidas lo usan. |
| `fecha_pendiente`, `fecha_pagado`, `fecha_caja_cierre` | Hitos internos de atención y congelación; no son intercambiables. |
| `flag_retenido/flag_fuera_horario` | Clasificación temporal separada del estado. |
| Movimiento de caja | Proceso opcional, tipo/origen, ingreso/salida, gasto/ganancia, caja y cierre propios. |
| Caja | Una empresa/cuenta con apertura y acumulados; el cierre abre otro ciclo sobre la misma caja. |

No se encontró en este modelo una entidad implementada que certifique la conciliación con **dos extractos bancarios externos**. Los importadores operativos no equivalen al futuro expediente de auditoría descrito en 06.

## Diccionario trazable de estructuras referenciadas

Se incluyen estructuras referenciadas por funciones alcanzadas y las principales de recaudación. El bloque CREATE conserva restricciones; debajo se listan ALTER encontrados en los mismos archivos analizados. Es una lectura de evolución de scripts, no un volcado del catálogo remoto ni una migración para ejecutar.

### tb_banco

Catálogo de entidades bancarias.

**Funciones que la referencian:** `f_get_tb_banco`, `f_get_tb_empresa_cuenta_bancaria`, `f_get_tb_reglas_efectivizacion`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_derivacion`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_get_tb_pago_deuda_empresa_comision`, `f_sync_tb_pago_deuda_comision_caja`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_empresa`, `f_patch_tb_pago_deuda_comision_cuenta`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_derivar_banco`, `f_get_tb_ruta_operacion_caja`, `f_get_tb_caja_operativa`, `f_get_tb_caja_operativa_cierre`, `f_get_reporte_cierre`, `f_get_tb_operacion_caja`, `f_post_tb_operacion_caja`, `f_post_tb_operacion_caja_contraparte`, `f_post_tb_operacion_caja_desde_proceso`, `f_post_tb_operacion_caja_transferencia`, `f_post_tb_operacion_asistida`, `f_post_tb_operacion_asistida_pos_sin_envio`, `f_patch_tb_operacion_asistida`, `f_get_tb_recaudacion_regla_abono`, `f_get_tb_reporte_cierre_caja_bandeja`.

**Definición:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:808](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L808)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:830](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L830)

```sql
ALTER TABLE public.tb_banco ALTER COLUMN tipo TYPE character varying USING tipo::text;
```

### tb_caja_operativa

Acumulados mutables de una empresa/cuenta y apertura del ciclo; UNIQUE empresa/cuenta. No es el extracto del banco.

**Funciones que la referencian:** `f_patch_tb_operacion_proceso_eliminar`, `f_sync_tb_pago_deuda_comision_caja`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_match`, `f_patch_tb_pago_deuda_pagado`, `f_get_tb_ruta_operacion_caja`, `f_post_tb_ruta_operacion_caja`, `f_get_tb_ruta_operacion_kpi`, `f_get_tb_ruta_operacion_ganancias_efectivizacion_v2`, `f_sync_tb_ruta_operacion_kpi_operacion`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_get_tb_caja_operativa`, `f_post_tb_caja_operativa`, `f_patch_tb_caja_operativa`, `f_patch_tb_caja_operativa_saldo_inicial`, `f_sync_tb_operacion_cierre_atribucion_v2`, `f_post_tb_caja_operativa_cierre`, `f_post_tb_caja_operativa_cierre_ruta`, `f_delete_tb_caja_operativa_cierre_ultimo_dia`, `f_get_tb_ruta_operacion_kpi_safetypay`, `f_get_reporte_cierre`, `f_get_tb_operacion_caja`, `f_lock_tb_cajas_operativas`, `f_sync_tb_caja_operativa_despues_movimiento`, `f_post_tb_operacion_caja`, `f_apply_tb_operacion_caja_delta`, `f_post_tb_operacion_caja_desde_proceso`, `f_post_tb_operacion_caja_transferencia`, `f_delete_tb_operacion_caja_manual`, `f_patch_tb_operacion_caja_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`, `f_get_tb_ruta_operacion_gastos_salida_v2`, `f_job_cerrar_cajas_operativas_2230`, `f_get_tb_reporte_cierre_caja_bandeja`.

**Definición:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2514](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2514)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2560](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2560)

```sql
ALTER TABLE public.tb_caja_operativa
    ADD COLUMN saldo_total numeric NOT NULL DEFAULT 0;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2574](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2574)

```sql
ALTER TABLE public.tb_caja_operativa
    ADD COLUMN total_recaudado numeric NOT NULL DEFAULT 0;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2583](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2583)

```sql
ALTER TABLE public.tb_caja_operativa
    ADD COLUMN fuera_horario numeric NOT NULL DEFAULT 0;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2592](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2592)

```sql
ALTER TABLE public.tb_caja_operativa
  DROP CONSTRAINT IF EXISTS tb_caja_operativa_saldo_total_check;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2595](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2595)

```sql
ALTER TABLE public.tb_caja_operativa
  DROP CONSTRAINT IF EXISTS tb_caja_operativa_saldo_actual_check;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:2608](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L2608)

```sql
ALTER TABLE public.tb_caja_operativa DROP COLUMN flag_retencion;
```

### tb_caja_operativa_cierre

Snapshot de cierre de una caja/ciclo; guarda límites, acumulados y KPI. Es el nombre real, no tb_caja_cierre.

**Funciones que la referencian:** `f_get_tb_ruta_operacion_ganancias_efectivizacion`, `f_get_tb_caja_operativa_cierre`, `f_post_tb_caja_operativa_cierre`, `f_delete_tb_caja_operativa_cierre_ultimo_dia`, `f_get_tb_ruta_operacion_kpi_safetypay`, `f_get_reporte_cierre`, `f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2`, `f_get_tb_operacion_retencion_bandeja`, `f_get_tb_operacion_bandeja_unificada`, `f_get_tb_operacion_retencion_bandeja_badges`, `f_get_tb_operacion_retencion_empresa_badges`, `f_get_tb_reporte_cierre_caja_fechas`, `f_get_tb_reporte_cierre_caja_bandeja`.

**Definición:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3128](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L3128)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3168](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L3168)

```sql
ALTER TABLE public.tb_caja_operativa_cierre
    ADD COLUMN saldo_total numeric NOT NULL DEFAULT 0;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3182](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L3182)

```sql
ALTER TABLE public.tb_caja_operativa_cierre
    ADD COLUMN total_recaudado numeric NOT NULL DEFAULT 0;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:3193](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L3193)

```sql
ALTER TABLE public.tb_caja_operativa_cierre
    ADD COLUMN fuera_horario numeric NOT NULL DEFAULT 0;
```

### tb_calendario_habil

Calendario administrado para el cálculo de días hábiles.

**Funciones que la referencian:** `f_get_tb_calendario_habil_sumar`, `f_get_tb_calendario_es_habil`.

**Definición:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:9](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L9)

```sql
CREATE TABLE IF NOT EXISTS public.tb_calendario_habil (
  fecha date PRIMARY KEY,
  flag_habil boolean NOT NULL DEFAULT true,
  tipo_dia character varying NOT NULL DEFAULT 'HABIL',
  descripcion character varying,
  id_estado bigint NOT NULL DEFAULT 1,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now()
);
```


### tb_cliente

Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.

**Funciones que la referencian:** `f_get_tb_cliente`, `f_post_tb_cliente`, `f_patch_tb_cliente`, `f_get_tb_operacion_comision_efectivizacion_cliente`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_post_tb_pago_deuda_solicitud`, `f_post_tb_operacion_asistida`, `f_post_tb_operacion_asistida_pos_sin_envio`, `f_patch_tb_operacion_asistida`.

**Definición:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:13](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L13)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:43](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L43)

```sql
ALTER TABLE public.tb_cliente RENAME COLUMN dni TO numero_documento;
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:48](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L48)

```sql
ALTER TABLE public.tb_cliente
  ADD COLUMN IF NOT EXISTS comision_servicio_recurrente numeric,
  ADD COLUMN IF NOT EXISTS comision_monto_extra_servicio_recurrente numeric;
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:52](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L52)

```sql
ALTER TABLE public.tb_cliente
  ALTER COLUMN comision_monto_extra_servicio_recurrente TYPE numeric
  USING comision_monto_extra_servicio_recurrente::numeric;
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:62](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L62)

```sql
ALTER TABLE public.tb_cliente ADD COLUMN tipo_documento bigint NOT NULL DEFAULT 1;
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:72](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L72)

```sql
ALTER TABLE public.tb_cliente DROP CONSTRAINT tb_cliente_dni_unique;
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:82](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L82)

```sql
ALTER TABLE public.tb_cliente ADD CONSTRAINT tb_cliente_documento_unique UNIQUE (tipo_documento, numero_documento);
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:102](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L102)

```sql
ALTER TABLE public.tb_cliente ADD COLUMN IF NOT EXISTS celular_whatsapp_tmp bigint;
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:119](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L119)

```sql
ALTER TABLE public.tb_cliente DROP COLUMN celular;
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:120](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L120)

```sql
ALTER TABLE public.tb_cliente RENAME COLUMN celular_whatsapp_tmp TO celular;
```

### tb_codigo_servicio

Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.

**Funciones que la referencian:** `f_get_tb_codigo_servicio`, `f_get_tb_reglas_efectivizacion`, `f_post_tb_operacion_proceso`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_get_tb_pago_deuda`, `f_get_tb_pago_deuda_match`, `f_post_tb_pago_deuda_solicitud`.

**Definición:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:646](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L646)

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


### tb_comunidad

Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.

**Funciones que la referencian:** `f_get_tb_comunidad`, `f_get_tb_cliente`, `f_get_tb_reglas_efectivizacion`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_pago_deuda_solicitud`.

**Definición:** [backend/backend_implementacion/01.core_catalogos_permisos.sql:534](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L534)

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


### tb_empresa

Catálogo de empresas; no inferir comercio POS o cuenta de salida sólo por nombre.

**Funciones que la referencian:** `f_get_tb_empresa`, `f_post_tb_empresa`, `f_patch_tb_empresa`, `f_get_tb_empresa_cuenta_bancaria`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_derivacion`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_get_tb_pago_deuda_empresa_comision`, `f_patch_tb_pago_deuda_empresa_comision`, `f_sync_tb_pago_deuda_comision_caja`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_empresa`, `f_patch_tb_pago_deuda_comision_cuenta`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_derivar_banco`, `f_get_tb_ruta_operacion_caja`, `f_get_tb_caja_operativa`, `f_get_tb_caja_operativa_cierre`, `f_get_reporte_cierre`, `f_get_tb_operacion_caja`, `f_post_tb_operacion_caja`, `f_post_tb_operacion_caja_contraparte`, `f_post_tb_operacion_caja_desde_proceso`, `f_post_tb_operacion_caja_transferencia`, `f_post_tb_operacion_asistida`, `f_post_tb_operacion_asistida_pos_sin_envio`, `f_patch_tb_operacion_asistida`, `f_get_tb_recaudacion_regla_abono`, `f_job_cerrar_cajas_operativas_2230`, `f_get_tb_reporte_cierre_caja_fechas`, `f_get_tb_reporte_cierre_caja_bandeja`.

**Definición:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1025](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1025)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1045](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1045)

```sql
ALTER TABLE public.tb_empresa DROP COLUMN nombre_codigo_servicio;
```

### tb_empresa_cuenta_bancaria

Cuenta perteneciente a empresa y banco; comisiones, indicadores de retención y configuración relacionados.

**Funciones que la referencian:** `f_get_tb_empresa_cuenta_bancaria`, `f_post_tb_empresa_cuenta_bancaria`, `f_patch_tb_empresa_cuenta_bancaria`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_derivacion`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_get_tb_operacion_calculo_comision_banco_salida`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_get_tb_pago_deuda_empresa_comision`, `f_patch_tb_pago_deuda_empresa_comision`, `f_sync_tb_pago_deuda_comision_caja`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_empresa`, `f_patch_tb_pago_deuda_comision_cuenta`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_derivar_banco`, `f_get_tb_ruta_operacion_caja`, `f_post_tb_ruta_operacion_caja`, `f_get_tb_caja_operativa`, `f_post_tb_caja_operativa`, `f_patch_tb_caja_operativa`, `f_get_tb_caja_operativa_cierre`, `f_get_reporte_cierre`, `f_get_tb_operacion_caja`, `f_post_tb_operacion_caja`, `f_post_tb_operacion_caja_contraparte`, `f_post_tb_operacion_caja_desde_proceso`, `f_post_tb_operacion_caja_transferencia`, `f_post_tb_operacion_asistida`, `f_patch_tb_operacion_asistida`, `f_get_tb_recaudacion_cuenta_flag_retenida`, `f_get_tb_recaudacion_fecha_liberacion`, `f_get_tb_recaudacion_regla_abono`, `f_job_cerrar_cajas_operativas_2230`, `f_get_tb_reporte_cierre_caja_fechas`, `f_get_tb_reporte_cierre_caja_bandeja`.

**Definición:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1227](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1227)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1253](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1253)

```sql
ALTER TABLE public.tb_empresa_cuenta_bancaria ADD COLUMN id_estado bigint NOT NULL DEFAULT 1;
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1268](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1268)

```sql
ALTER TABLE public.tb_empresa_cuenta_bancaria DROP COLUMN flag_retencion;
```

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1275](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1275)

```sql
ALTER TABLE public.tb_empresa_cuenta_bancaria DROP COLUMN flag_retencion_parcial;
```

### tb_estado

Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.

**Funciones que la referencian:** `f_get_tb_estado`, `f_get_tb_comunidad`, `f_get_tb_usuario`, `f_get_tb_cliente`, `f_post_tb_cliente`, `f_get_tb_codigo_servicio`, `f_get_tb_banco`, `f_get_tb_empresa`, `f_get_tb_empresa_cuenta_bancaria`, `f_get_tb_reglas_efectivizacion`, `f_post_tb_reglas_efectivizacion`, `f_patch_tb_reglas_efectivizacion`, `f_get_tb_pos`, `f_post_tb_pos`, `f_patch_tb_pos`, `f_patch_tb_operacion_proceso_eliminar`, `f_patch_tb_operacion_proceso_restaurar`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_pagado`, `f_patch_tb_operacion_proceso_directo_caja`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_patch_tb_operacion_proceso_fuera_horario`, `f_get_tb_pago_deuda_match`, `f_sync_tb_pago_deuda_comision_caja`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_match`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_directo`, `f_post_tb_pago_deuda_comision`, `f_patch_tb_pago_deuda_reiniciar_transferencia`, `f_get_tb_ruta_operacion_caja`, `f_get_tb_ruta_operacion_kpi`, `f_sync_tb_ruta_operacion_kpi_operacion`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_get_tb_caja_operativa`, `f_get_tb_caja_operativa_cierre`, `f_post_tb_operacion_caja`, `f_post_tb_operacion_caja_desde_proceso`, `f_patch_tb_operacion_caja`, `f_post_tb_operacion_caja_transferencia`, `f_patch_tb_operacion_caja_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`, `f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2`, `f_post_tb_operacion_asistida`, `f_post_tb_operacion_asistida_pos_sin_envio`, `f_patch_tb_operacion_asistida`, `f_get_tb_recaudacion_regla_abono`, `f_private_sistema_es_admin_actual`.

**Definición:** [backend/backend_implementacion/01.core_catalogos_permisos.sql:74](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L74)

```sql
CREATE TABLE IF NOT EXISTS public.tb_estado (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  nombre character varying NOT NULL,
  id_usuario bigint,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT tb_estado_pkey PRIMARY KEY (id)
);
```


### tb_operacion_caja

Asiento de caja con proceso opcional, origen, dirección, importes y cierre. Una operación puede tener varios movimientos.

**Funciones que la referencian:** `f_patch_tb_operacion_proceso_eliminar`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_pagado`, `f_patch_tb_operacion_proceso_pagado_lote`, `f_patch_tb_operacion_proceso_reanudar`, `f_patch_tb_operacion_proceso_reanudar_post_cierre`, `f_get_tb_operacion_carga_excel_rollback`, `f_delete_tb_operacion_carga_excel_rollback`, `f_get_tb_pago_deuda_tiene_cierre`, `f_get_tb_pago_deuda`, `f_get_tb_pago_deuda_bandeja`, `f_patch_tb_pago_deuda_codigo_operacion`, `f_sync_tb_pago_deuda_comision_caja`, `f_patch_tb_pago_deuda_comision_extra`, `f_delete_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_match`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_reiniciar_transferencia`, `f_patch_tb_pago_deuda_derivar_banco`, `f_get_tb_ruta_operacion_kpi`, `f_get_tb_ruta_operacion_ganancias_efectivizacion_v2`, `f_sync_tb_ruta_operacion_kpi_operacion`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_get_tb_caja_operativa_cierre`, `f_post_tb_caja_operativa_cierre`, `f_delete_tb_caja_operativa_cierre_ultimo_dia`, `f_get_reporte_cierre`, `f_get_tb_operacion_caja`, `f_sync_tb_caja_operativa_despues_movimiento`, `f_post_tb_operacion_caja`, `f_post_tb_operacion_caja_contraparte`, `f_patch_tb_operacion_caja_revertir_informativa`, `f_post_tb_operacion_caja_desde_proceso`, `f_patch_tb_operacion_caja`, `f_post_tb_operacion_caja_transferencia`, `f_delete_tb_operacion_caja_manual`, `f_patch_tb_operacion_caja_confirmar_retencion`, `f_patch_tb_operacion_proceso_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`, `f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2`, `f_get_tb_ruta_operacion_gastos_salida_v2`, `f_sync_tb_recaudacion_lotes`.

**Definición:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5305](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5305)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5368](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5368)

```sql
ALTER TABLE public.tb_operacion_caja ADD COLUMN id_caja_cierre bigint;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5376](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5376)

```sql
ALTER TABLE public.tb_operacion_caja ADD COLUMN fecha_caja_cierre timestamp with time zone;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5384](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5384)

```sql
ALTER TABLE public.tb_operacion_caja ADD COLUMN id_empresa_contraparte bigint;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5392](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5392)

```sql
ALTER TABLE public.tb_operacion_caja ADD COLUMN nombre_empresa_contraparte character varying;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5400](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5400)

```sql
ALTER TABLE public.tb_operacion_caja ADD COLUMN id_empresa_cuenta_bancaria_contraparte bigint;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5408](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5408)

```sql
ALTER TABLE public.tb_operacion_caja ADD COLUMN id_banco_contraparte bigint;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5416](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5416)

```sql
ALTER TABLE public.tb_operacion_caja ADD COLUMN nombre_banco_contraparte character varying;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5421](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5421)

```sql
ALTER TABLE public.tb_operacion_caja
  DROP CONSTRAINT IF EXISTS tb_operacion_caja_saldo_anterior_check;
```

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:5424](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L5424)

```sql
ALTER TABLE public.tb_operacion_caja
  DROP CONSTRAINT IF EXISTS tb_operacion_caja_saldo_actual_check;
```

### tb_operacion_carga_excel

Identidad y metadatos de una carga para trazabilidad y rollback elegible.

**Funciones que la referencian:** `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_get_tb_operacion_carga_excel_rollback`, `f_delete_tb_operacion_carga_excel_rollback`.

**Definición:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:16](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L16)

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

Proceso comercial central y snapshots de reglas, importes, cliente, ingreso/salida, usuario, ruta, familia, retención y atribución de cierre. No equivale a un asiento bancario externo.

**Funciones que la referencian:** `f_get_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_eliminar`, `f_patch_tb_operacion_proceso_restaurar`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_estado`, `f_patch_tb_operacion_proceso_comision_extra`, `f_patch_tb_operacion_proceso_usuario`, `f_patch_tb_operacion_proceso_derivacion`, `f_patch_tb_operacion_proceso_devolver_derivacion`, `f_patch_tb_operacion_proceso_retencion`, `f_patch_tb_operacion_proceso_empresa`, `f_patch_tb_operacion_proceso_pagado`, `f_patch_tb_operacion_proceso_pagado_lote`, `f_patch_tb_operacion_proceso_directo_caja`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_patch_tb_operacion_proceso_reanudar`, `f_patch_tb_operacion_proceso_reanudar_post_cierre`, `f_patch_tb_operacion_proceso_reanudar_lote`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_get_tb_operacion_carga_excel_rollback`, `f_delete_tb_operacion_carga_excel_rollback`, `f_patch_tb_operacion_proceso_tipo_recaudacion_sf`, `f_patch_tb_operacion_proceso_fuera_horario`, `f_get_tb_pago_deuda_tiene_cierre`, `f_get_tb_pago_deuda`, `f_get_tb_pago_deuda_kpi`, `f_get_tb_pago_deuda_match`, `f_get_tb_pago_deuda_match_lote`, `f_get_tb_pago_deuda_match_flags_lote`, `f_get_tb_pago_deuda_bandeja`, `f_patch_tb_pago_deuda_codigo_operacion`, `f_sync_tb_pago_deuda_comision_caja`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_comision_especial`, `f_patch_tb_pago_deuda_comision_extra`, `f_delete_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_salida`, `f_patch_tb_pago_deuda_empresa`, `f_patch_tb_pago_deuda_comision_cuenta`, `f_lock_tb_pago_deuda_familia`, `f_patch_tb_pago_deuda_match`, `f_patch_tb_pago_deuda_match_multiple`, `f_patch_tb_pago_deuda_pagado`, `f_patch_tb_pago_deuda_directo`, `f_post_tb_pago_deuda_comision`, `f_patch_tb_pago_deuda_reiniciar_transferencia`, `f_patch_tb_pago_deuda_derivar_banco`, `f_get_tb_ruta_operacion_kpi`, `f_get_tb_ruta_operacion_ganancias_efectivizacion`, `f_get_tb_ruta_operacion_ganancias_efectivizacion_v2`, `f_sync_tb_ruta_operacion_kpi_operacion`, `f_get_tb_operacion_bandeja_badges`, `f_get_tb_operacion_empresa_badges`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_get_tb_caja_operativa_cierre`, `f_sync_tb_operacion_cierre_atribucion_v2`, `f_post_tb_caja_operativa_cierre`, `f_delete_tb_caja_operativa_cierre_ultimo_dia`, `f_get_tb_ruta_operacion_kpi_safetypay`, `f_get_reporte_cierre`, `f_get_tb_operacion_caja`, `f_sync_tb_caja_operativa_despues_movimiento`, `f_post_tb_operacion_caja_desde_proceso`, `f_patch_tb_operacion_proceso_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`, `f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2`, `f_get_tb_ruta_operacion_gastos_salida_v2`, `f_get_tb_operacion_retencion_bandeja`, `f_get_tb_operacion_bandeja_unificada`, `f_get_tb_operacion_retencion_bandeja_badges`, `f_get_tb_operacion_retencion_empresa_badges`, `f_get_tb_operacion_asistida_kpi`, `f_get_tb_operacion_asistida_bandeja`, `f_post_tb_operacion_asistida`, `f_post_tb_operacion_asistida_pos_sin_envio`, `f_patch_tb_operacion_asistida_fecha_deposito`, `f_patch_tb_operacion_asistida`, `f_sync_tb_recaudacion_lotes`, `f_run_tb_recaudacion_liberar_retenciones`, `f_patch_tb_recaudacion_confirmar_si_vencida`, `f_get_tb_recaudacion_operacion_info`.

**Definición:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:74](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L74)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:186](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L186)

```sql
ALTER TABLE public.tb_operacion_proceso
  ADD COLUMN IF NOT EXISTS id_empresa_pos bigint,
  ADD COLUMN IF NOT EXISTS nombre_empresa_pos character varying,
  ADD COLUMN IF NOT EXISTS id_pos bigint,
  ADD COLUMN IF NOT EXISTS nombre_pos character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:203](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L203)

```sql
ALTER TABLE public.tb_operacion_proceso
  ADD COLUMN IF NOT EXISTS comision_monto_extra_servicio numeric;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:206](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L206)

```sql
ALTER TABLE public.tb_operacion_proceso
  ALTER COLUMN comision_monto_extra_servicio TYPE numeric
  USING comision_monto_extra_servicio::numeric;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:210](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L210)

```sql
ALTER TABLE public.tb_operacion_proceso
  ALTER COLUMN monto_deposito_cliente TYPE numeric(18,2)
  USING CASE
    WHEN monto_deposito_cliente IS NULL THEN NULL
    ELSE ROUND(monto_deposito_cliente::numeric, 2)
  END;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:219](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L219)

```sql
ALTER TABLE public.tb_operacion_proceso
  ALTER COLUMN monto_transferencia_cliente TYPE numeric(18,2)
  USING CASE
    WHEN monto_transferencia_cliente IS NULL THEN NULL
    ELSE ROUND(monto_transferencia_cliente::numeric, 2)
  END,
  ALTER COLUMN resultado_comision_banco_ingreso TYPE numeric(18,2)
  USING CASE
    WHEN resultado_comision_banco_ingreso IS NULL THEN NULL
    ELSE ROUND(resultado_comision_banco_ingreso::numeric, 2)
  END,
  ALTER COLUMN resultado_comision_servicio TYPE numeric(18,2)
  USING CASE
    WHEN resultado_comision_servicio IS NULL THEN NULL
    ELSE ROUND(resultado_comision_servicio::numeric, 2)
  END,
  ALTER COLUMN resultado_comision_banco_salida TYPE numeric(18,2)
  USING CASE
    WHEN resultado_comision_banco_salida IS NULL THEN NULL
    ELSE ROUND(resultado_comision_banco_salida::numeric, 2)
  END;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:241](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L241)

```sql
ALTER TABLE public.tb_operacion_proceso
  ADD COLUMN IF NOT EXISTS email_cliente character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:244](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L244)

```sql
ALTER TABLE public.tb_operacion_proceso
  ADD COLUMN IF NOT EXISTS numero_tarjeta character varying(4);
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:250](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L250)

```sql
ALTER TABLE public.tb_operacion_proceso
  ADD COLUMN IF NOT EXISTS id_caja_cierre_ingreso bigint,
  ADD COLUMN IF NOT EXISTS id_caja_cierre_salida bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:278](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L278)

```sql
ALTER TABLE public.tb_operacion_proceso
        ADD CONSTRAINT tb_operacion_proceso_numero_tarjeta_check
      CHECK (numero_tarjeta IS NULL OR numero_tarjeta = '' OR numero_tarjeta ~ '^[0-9]{4}$');
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:327](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L327)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN tipo_servicio character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:335](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L335)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN ruta_origen character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:343](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L343)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN ruta_destino character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:351](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L351)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN flag_derivado boolean NOT NULL DEFAULT false;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:359](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L359)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN fecha_derivacion timestamp with time zone;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:367](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L367)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_usuario_deriva bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:375](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L375)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN nombre_usuario_deriva character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:383](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L383)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_empresa_salida_origen bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:391](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L391)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN nombre_empresa_salida_origen character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:399](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L399)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_empresa_cuenta_salida_origen bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:407](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L407)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_banco_empresa_cuenta_salida_origen bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:415](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L415)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN nombre_banco_empresa_cuenta_salida_origen character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:423](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L423)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN flag_retenido boolean NOT NULL DEFAULT false;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:430](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L430)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN flag_fuera_horario boolean NOT NULL DEFAULT false;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:437](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L437)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN fecha_fuera_horario timestamp with time zone;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:444](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L444)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_usuario_fuera_horario bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:451](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L451)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN motivo_fuera_horario text;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:459](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L459)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN fecha_retencion timestamp with time zone;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:467](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L467)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_usuario_retiene bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:475](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L475)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN nombre_usuario_retiene character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:483](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L483)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN motivo_retencion text;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:491](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L491)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_caja_cierre bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:499](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L499)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN fecha_caja_cierre timestamp with time zone;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:507](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L507)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_operacion_padre bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:515](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L515)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_operacion_match bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:523](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L523)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN tipo_flujo_pago_deuda character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:535](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L535)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN monto_devuelto numeric(18,2) NOT NULL DEFAULT 0;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:540](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L540)

```sql
ALTER TABLE public.tb_operacion_proceso
  ALTER COLUMN monto_devuelto TYPE numeric(18,2)
  USING CASE
    WHEN monto_devuelto IS NULL THEN 0
    ELSE ROUND(monto_devuelto::numeric, 2)
  END;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:557](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L557)

```sql
ALTER TABLE public.tb_operacion_proceso DROP COLUMN id_tipo_deposito;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:569](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L569)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN tipo_recaudacion_sf character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:577](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L577)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN id_carga_excel bigint;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:585](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L585)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN nombre_carga_excel character varying;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:593](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L593)

```sql
ALTER TABLE public.tb_operacion_proceso ADD COLUMN fecha_carga_excel timestamp with time zone;
```

[backend/backend_implementacion/03.operacion_proceso_y_excel.sql:601](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L601)

```sql
ALTER TABLE public.tb_operacion_proceso
      ADD CONSTRAINT tb_operacion_proceso_fk_carga_excel
      FOREIGN KEY (id_carga_excel) REFERENCES public.tb_operacion_carga_excel(id);
```

### tb_operacion_proceso_eliminada

Evidencia/snapshot de eliminación de proceso, distinta del estado de la operación activa.

**Funciones que la referencian:** `f_patch_tb_operacion_proceso_eliminar`, `f_patch_tb_operacion_proceso_restaurar`.

**Definición:** [backend/backend_implementacion/03.operacion_proceso_y_excel.sql:848](../../../backend/backend_implementacion/03.operacion_proceso_y_excel.sql#L848)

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

Configuración de cuentas habilitadas para cobrar comisión de deuda; separada de cuenta que paga o recibe principal.

**Funciones que la referencian:** `f_get_tb_pago_deuda_empresa_comision`, `f_patch_tb_pago_deuda_empresa_comision`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_comision_cuenta`, `f_patch_tb_pago_deuda_pagado`.

**Definición:** [backend/backend_implementacion/04.pago_deuda.sql:11](../../../backend/backend_implementacion/04.pago_deuda.sql#L11)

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

Puente de distribución monetaria de un retorno a varias deudas. Evita replicar el principal completo en cada relación.

**Funciones que la referencian:** `f_get_tb_pago_deuda_tiene_cierre`, `f_get_tb_pago_deuda`, `f_get_tb_pago_deuda_bandeja`, `f_patch_tb_pago_deuda_match_multiple`.

**Definición:** [backend/backend_implementacion/04.pago_deuda.sql:29](../../../backend/backend_implementacion/04.pago_deuda.sql#L29)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/04.pago_deuda.sql:41](../../../backend/backend_implementacion/04.pago_deuda.sql#L41)

```sql
ALTER TABLE public.tb_pago_deuda_match_distribucion ENABLE ROW LEVEL SECURITY;
```

### tb_pos

Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.

**Funciones que la referencian:** `f_get_tb_pos`, `f_post_tb_pos`, `f_patch_tb_pos`, `f_post_tb_operacion_asistida`, `f_post_tb_operacion_asistida_pos_sin_envio`, `f_patch_tb_operacion_asistida`.

**Definición:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1852](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1852)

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


### tb_pos_his

Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.

**Funciones que la referencian:** `f_get_tb_pos_his`.

**Definición:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1864](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1864)

```sql
CREATE TABLE IF NOT EXISTS public.tb_pos_his AS
TABLE public.tb_pos
WITH NO DATA;
```


### tb_recaudacion_lote

Agrupación de recaudación con inicio/corte, estimación, liberación y abono real.

**Funciones que la referencian:** `f_get_reporte_cierre`, `f_sync_tb_recaudacion_lotes`, `f_get_tb_recaudacion_operacion_info`.

**Definición:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:163](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L163)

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

Membresía de operación en lote; UNIQUE por operación y referencias explícitas al lote/proceso.

**Funciones que la referencian:** `f_get_reporte_cierre`, `f_sync_tb_recaudacion_lotes`, `f_get_tb_recaudacion_operacion_info`.

**Definición:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:185](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L185)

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

Configuración de corte, base, días hábiles, liberación y automatización por ruta/empresa/cuenta.

**Funciones que la referencian:** `f_sync_tb_recaudacion_lotes`, `f_run_tb_recaudacion_liberar_retenciones`, `f_get_tb_recaudacion_regla_abono`, `f_patch_tb_recaudacion_regla_abono`.

**Definición:** [backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:19](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L19)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/12.recaudacion_cortes_abonos.sql:50](../../../backend/backend_implementacion/12.recaudacion_cortes_abonos.sql#L50)

```sql
ALTER TABLE public.tb_recaudacion_regla_abono ADD COLUMN base_calculo_abono character varying NOT NULL DEFAULT 'DEPOSITO';
```

### tb_reglas_efectivizacion

Reglas de servicio/comunidad/modalidad, mínimos y tasas; revisar contexto efectivo de selección y overrides.

**Funciones que la referencian:** `f_get_tb_reglas_efectivizacion`, `f_post_tb_reglas_efectivizacion`, `f_patch_tb_reglas_efectivizacion`, `f_post_tb_operacion_proceso`, `f_patch_tb_operacion_proceso_base`, `f_patch_tb_operacion_proceso_comision_recurrente`, `f_patch_tb_operacion_proceso_revertir_directo_caja`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_pago_deuda_solicitud`, `f_post_tb_operacion_asistida`, `f_patch_tb_operacion_asistida`.

**Definición:** [backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1544](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1544)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql:1569](../../../backend/backend_implementacion/02.core_clientes_servicios_empresas_reglas.sql#L1569)

```sql
ALTER TABLE public.tb_reglas_efectivizacion ALTER COLUMN tipo_deposito TYPE character varying USING tipo_deposito::text;
```

### tb_rol

Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.

**Funciones que la referencian:** `f_get_tb_usuario`, `f_patch_tb_operacion_proceso_eliminar`, `f_get_tb_pago_deuda`, `f_get_tb_pago_deuda_kpi`, `f_get_tb_operacion_asistida_kpi`, `f_get_tb_operacion_asistida_bandeja`, `f_patch_tb_operacion_asistida_fecha_deposito`, `f_patch_tb_operacion_asistida`.

**Definición:** [backend/backend_implementacion/01.core_catalogos_permisos.sql:211](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L211)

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

Habilitación y organización de empresas/cuentas/cajas por ruta.

**Funciones que la referencian:** `f_patch_tb_operacion_proceso_derivacion`, `f_post_tb_pago_deuda_solicitud`, `f_patch_tb_pago_deuda_derivar_banco`, `f_get_tb_ruta_operacion_caja`, `f_sync_tb_ruta_operacion_caja_principal`, `f_patch_tb_ruta_operacion_caja_principal`, `f_post_tb_ruta_operacion_caja`, `f_get_tb_ruta_operacion_kpi`, `f_get_tb_ruta_operacion_ganancias_efectivizacion_v2`, `f_sync_tb_ruta_operacion_kpi_operacion`, `f_sync_tb_ruta_operacion_kpi_caja`, `f_post_tb_caja_operativa`, `f_patch_tb_caja_operativa`, `f_post_tb_caja_operativa_cierre`, `f_post_tb_caja_operativa_cierre_ruta`, `f_delete_tb_caja_operativa_cierre_ultimo_dia`, `f_get_reporte_cierre`, `f_sync_tb_caja_operativa_despues_movimiento`, `f_patch_tb_operacion_caja_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`, `f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2`, `f_get_tb_ruta_operacion_gastos_salida_v2`, `f_get_tb_operacion_retencion_bandeja`, `f_get_tb_operacion_retencion_bandeja_badges`, `f_get_tb_operacion_retencion_empresa_badges`, `f_post_tb_operacion_asistida`, `f_patch_tb_operacion_asistida`, `f_job_cerrar_cajas_operativas_2230`, `f_get_tb_reporte_cierre_caja_bandeja`.

**Definición:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:12](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L12)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:37](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L37)

```sql
ALTER TABLE public.tb_ruta_operacion_caja
    ADD COLUMN flag_caja_ingreso_principal boolean NOT NULL DEFAULT false;
```

### tb_ruta_operacion_kpi

Metadatos/acumulados de ruta heredados; no asumir que toda tarjeta actual lee esta tabla como fuente numérica.

**Funciones que la referencian:** `f_get_tb_ruta_operacion_kpi`, `f_sync_tb_ruta_operacion_kpi_operacion`, `f_sync_tb_ruta_operacion_kpi_caja`.

**Definición:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:550](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L550)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:574](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L574)

```sql
ALTER TABLE public.tb_ruta_operacion_kpi
  ADD COLUMN IF NOT EXISTS fuera_horario numeric NOT NULL DEFAULT 0;
```

### tb_sucursal

Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.

**Funciones que la referencian:** `f_get_tb_usuario`, `f_get_tb_pago_deuda_bandeja`.

**Definición:** [backend/backend_implementacion/01.core_catalogos_permisos.sql:359](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L359)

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

Estructura auxiliar/catálogo referenciado por las funciones inventariadas. Su papel concreto se obtiene de los consumidores de la lista siguiente.

**Funciones que la referencian:** `f_get_tb_usuario`, `f_get_tb_cliente`, `f_post_tb_cliente`, `f_patch_tb_cliente`, `f_get_tb_codigo_servicio`, `f_get_tb_banco`, `f_get_tb_empresa`, `f_get_tb_empresa_cuenta_bancaria`, `f_get_tb_reglas_efectivizacion`, `f_get_tb_pos`, `f_patch_tb_operacion_proceso_eliminar`, `f_post_tb_operacion_proceso_excel`, `f_post_tb_operacion_proceso_excel_ganancia`, `f_get_tb_pago_deuda`, `f_get_tb_pago_deuda_kpi`, `f_get_tb_pago_deuda_bandeja`, `f_sync_tb_pago_deuda_comision_caja`, `f_post_tb_pago_deuda_solicitud`, `f_get_tb_ruta_operacion_caja`, `f_get_tb_ruta_operacion_kpi`, `f_get_tb_caja_operativa`, `f_get_tb_caja_operativa_cierre`, `f_post_tb_operacion_caja`, `f_post_tb_operacion_caja_desde_proceso`, `f_patch_tb_operacion_caja`, `f_patch_tb_operacion_caja_confirmar_retencion`, `f_patch_tb_operacion_proceso_confirmar_retencion`, `f_patch_tb_operacion_proceso_retornar_retencion`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`, `f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2`, `f_get_tb_operacion_asistida_kpi`, `f_get_tb_operacion_asistida_bandeja`, `f_patch_tb_operacion_asistida_fecha_deposito`, `f_patch_tb_operacion_asistida`, `f_run_tb_recaudacion_liberar_retenciones`, `f_private_sistema_es_admin_actual`.

**Definición:** [backend/backend_implementacion/01.core_catalogos_permisos.sql:685](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L685)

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

**Evolución declarada (no ejecutada):**

[backend/backend_implementacion/01.core_catalogos_permisos.sql:703](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L703)

```sql
ALTER TABLE public.tb_usuario
  ADD COLUMN IF NOT EXISTS id_sucursal bigint;
```

[backend/backend_implementacion/01.core_catalogos_permisos.sql:706](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L706)

```sql
ALTER TABLE public.tb_usuario
  ADD COLUMN IF NOT EXISTS auth_user_id uuid;
```

[backend/backend_implementacion/01.core_catalogos_permisos.sql:709](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L709)

```sql
ALTER TABLE public.tb_usuario
  ALTER COLUMN password DROP NOT NULL;
```

[backend/backend_implementacion/01.core_catalogos_permisos.sql:742](../../../backend/backend_implementacion/01.core_catalogos_permisos.sql#L742)

```sql
ALTER TABLE public.tb_usuario
      ADD CONSTRAINT tb_usuario_fk_sucursal
      FOREIGN KEY (id_sucursal) REFERENCES public.tb_sucursal(id);
```

### v_ruta_operacion_metadata

Vista de metadatos de ruta utilizada junto a cálculos v2; no representa un extracto bancario.

**Funciones que la referencian:** `f_get_tb_ruta_operacion_kpi`, `f_sync_tb_ruta_operacion_kpi_operacion`, `f_get_tb_ruta_operacion_kpi_operaciones_v2`.

**Definición:** [backend/backend_implementacion/05.ruta_operacion_y_cajas.sql:579](../../../backend/backend_implementacion/05.ruta_operacion_y_cajas.sql#L579)

```sql
CREATE OR REPLACE VIEW public.v_ruta_operacion_metadata AS
SELECT id, ruta, id_estado, id_usuario, fecha_registro
FROM public.tb_ruta_operacion_kpi;
```


## Integridad y límites

Los nombres y tasas desnormalizados preservan datos aplicados, pero pueden diferir del catálogo actual; una auditoría histórica no debe recalcular indiscriminadamente con la tarifa vigente. Revisar índices UNIQUE y condiciones de las RPC junto a las FK. El esquema tiene guardas en funciones además de restricciones. No se verificó presencia, validación o estado real de índices/RLS en Supabase. Ver 07 para comprobaciones pendientes.
