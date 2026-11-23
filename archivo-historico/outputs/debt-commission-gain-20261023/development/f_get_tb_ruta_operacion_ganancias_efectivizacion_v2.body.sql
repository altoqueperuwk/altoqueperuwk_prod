WITH cuentas_especiales(ruta, id_empresa, id_empresa_cuenta_bancaria, id_banco) AS (
  VALUES
    ('scotiabank'::character varying, 5::bigint, 33::bigint, 3::bigint),
    ('scotiabank'::character varying, 8::bigint, 7::bigint, 3::bigint),
    ('banbif'::character varying, 7::bigint, 16::bigint, 4::bigint)
), parametros AS (
  SELECT
    LOWER(BTRIM(COALESCE(p_ruta, ''))) AS ruta,
    COALESCE(p_fecha_consulta, (now() AT TIME ZONE 'America/Lima')::date) AS fecha_consulta
), fechas_operativas AS (
  SELECT
    p.ruta,
    p.fecha_consulta,
    CASE
      WHEN EXTRACT(ISODOW FROM p.fecha_consulta) = 1 THEN p.fecha_consulta - 2
      WHEN EXTRACT(ISODOW FROM p.fecha_consulta) = 7 THEN p.fecha_consulta - 1
      ELSE p.fecha_consulta - 1
    END AS fecha_deposito
  FROM parametros p
), operaciones_base AS (
  SELECT
    op.*,
    (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima')::date AS fecha_deposito_lima,
    (op.fecha_pagado AT TIME ZONE 'America/Lima')::date AS fecha_pagado_lima,
    f.fecha_consulta,
    f.fecha_deposito
  FROM public.tb_operacion_proceso op
  JOIN cuentas_especiales e
    ON e.ruta = (SELECT ruta FROM parametros)
   AND e.id_empresa = op.id_empresa_ingreso
   AND e.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
   AND e.id_banco = op.id_banco_empresa_cuenta_ingreso
   AND (p_id_empresa IS NULL OR p_id_empresa = e.id_empresa)
   AND (
     p_id_empresa_cuenta_bancaria IS NULL
     OR p_id_empresa_cuenta_bancaria = e.id_empresa_cuenta_bancaria
   )
  CROSS JOIN fechas_operativas f
  WHERE UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) = 'EFECTIVIZACION'
    AND UPPER(BTRIM(COALESCE(op.nombre_tipo_deposito, ''))) IN (
      'MISMO DIA', 'MISMO DÍA', 'DIA SIGUIENTE', 'DÍA SIGUIENTE'
    )
    AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
    AND op.fecha_deposito_cliente IS NOT NULL
    AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN (
      'DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO'
    )
), operaciones_ganancia AS (
  SELECT o.*
  FROM operaciones_base o
  WHERE UPPER(BTRIM(COALESCE(o.nombre_estado, ''))) = 'PAGADO'
    AND o.fecha_pagado IS NOT NULL
    AND o.fecha_deposito_lima = o.fecha_deposito
    AND (
      (
        UPPER(BTRIM(COALESCE(o.nombre_tipo_deposito, ''))) IN ('MISMO DIA', 'MISMO DÍA')
        AND o.fecha_pagado_lima = o.fecha_deposito
      )
      OR (
        UPPER(BTRIM(COALESCE(o.nombre_tipo_deposito, ''))) IN ('DIA SIGUIENTE', 'DÍA SIGUIENTE')
        AND o.fecha_pagado_lima = o.fecha_consulta
      )
    )
), total AS (
  SELECT
    COALESCE(SUM(
      GREATEST(
        COALESCE(o.monto_deposito_cliente, 0)
        - COALESCE(o.monto_transferencia_cliente, 0)
        - COALESCE(o.resultado_comision_banco_ingreso, 0)
        - COALESCE(o.resultado_comision_banco_salida, 0),
        0
      )
    ), 0)::numeric AS ganancias
  FROM operaciones_ganancia o
), comisiones_pago_deuda AS (
  -- La cuenta receptora determina la ruta; no el banco solicitado por el cliente.
  -- No reinterpretar cierres históricos con la comisión del ciclo vigente.
  SELECT COALESCE(SUM(COALESCE(oc.monto_ganancia, 0)), 0)::numeric AS ganancias
  FROM public.tb_ruta_operacion_caja rc
  JOIN public.tb_caja_operativa c
    ON c.id_empresa = rc.id_empresa
   AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
  JOIN public.tb_operacion_caja oc ON oc.id_caja = c.id
  WHERE NOT COALESCE(p_historico, false)
    AND rc.ruta = (SELECT ruta FROM parametros)
    AND rc.id_estado = 1 AND c.id_estado = 1
    AND (p_id_empresa IS NULL OR c.id_empresa = p_id_empresa)
    AND (p_id_empresa_cuenta_bancaria IS NULL OR c.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
    AND (p_id_caja IS NULL OR c.id = p_id_caja)
    AND oc.id_caja_cierre IS NULL
    AND oc.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
    AND oc.id_estado = 4
    AND UPPER(BTRIM(COALESCE(oc.nombre_estado, ''))) = 'PAGADO'
    AND UPPER(BTRIM(COALESCE(oc.tipo_origen, ''))) = 'PAGO_DEUDA_COMISION'
    AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
)
SELECT
  t.ganancias + pd.ganancias AS ganancias,
  NULL::bigint AS id_caja_cierre_referencia,
  NULL::timestamp with time zone AS fecha_cierre_referencia
FROM total t
CROSS JOIN comisiones_pago_deuda pd;