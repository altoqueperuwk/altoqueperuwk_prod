BEGIN;
CREATE OR REPLACE FUNCTION public.f_get_tb_ruta_operacion_ganancias_efectivizacion_v2(p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_id_caja bigint DEFAULT NULL::bigint, p_historico boolean DEFAULT false, p_fecha_consulta date DEFAULT NULL::date)
 RETURNS TABLE(ganancias numeric, id_caja_cierre_referencia bigint, fecha_cierre_referencia timestamp with time zone)
 LANGUAGE sql
 SECURITY DEFINER
AS $function$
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
)
SELECT
  t.ganancias,
  NULL::bigint AS id_caja_cierre_referencia,
  NULL::timestamp with time zone AS fecha_cierre_referencia
FROM total t;
$function$
;
CREATE OR REPLACE FUNCTION public.f_get_tb_ruta_operacion_kpi_operaciones_v2(p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_id_caja bigint DEFAULT NULL::bigint)
 RETURNS TABLE(id bigint, ruta character varying, caja_inicial numeric, caja_actual numeric, total_recaudado numeric, ingresos numeric, salidas numeric, gastos_operacionales numeric, ganancias numeric, ingresos_retenidos numeric, fuera_horario numeric, pendiente_depositar numeric, total_efectivizacion integer, total_pago_deuda integer, id_estado bigint, nombre_estado character varying, id_usuario bigint, nombre_usuario character varying, fecha_registro timestamp with time zone, caja_recaudacion numeric, pendiente_transferencia numeric)
 LANGUAGE sql
 SECURITY DEFINER
AS $function$
WITH cuentas_pago_deuda_salida(
  id_empresa,
  id_empresa_cuenta_bancaria,
  id_banco
) AS (
  VALUES
    (5::bigint, 4::bigint, 2::bigint),
    (6::bigint, 5::bigint, 2::bigint),
    (5::bigint, 33::bigint, 3::bigint),
    (8::bigint, 7::bigint, 3::bigint),
    (7::bigint, 16::bigint, 4::bigint)
),
cajas AS (
  SELECT
    c.id AS id_caja,
    c.id_empresa,
    c.id_empresa_cuenta_bancaria,
    COALESCE(c.saldo_inicial, 0)::numeric AS saldo_inicial,
    COALESCE(c.saldo_actual, 0)::numeric AS saldo_actual,
    c.fecha_apertura,
    rc.ruta,
    c.id_estado,
    c.id_usuario,
    c.fecha_registro AS caja_fecha_registro
  FROM public.tb_ruta_operacion_caja rc
  JOIN public.tb_caja_operativa c
    ON c.id_empresa = rc.id_empresa
   AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
  WHERE rc.ruta = p_ruta
    AND rc.id_estado = 1
    AND c.id_estado = 1
    AND (p_id_empresa IS NULL OR c.id_empresa = p_id_empresa)
    AND (p_id_empresa_cuenta_bancaria IS NULL OR c.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
    AND (p_id_caja IS NULL OR c.id = p_id_caja)
),
por_caja AS (
  SELECT
    c.*,
    COALESCE(a.ingresos, 0)::numeric AS ingresos,
    COALESCE(a.salidas, 0)::numeric AS salidas,
    COALESCE(a.gastos, 0)::numeric AS gastos,
    COALESCE(a.ganancias, 0)::numeric AS ganancias,
    COALESCE(a.recaudacion, 0)::numeric AS recaudacion,
    COALESCE(a.retenidos, 0)::numeric AS retenidos,
    COALESCE(a.pendiente_transferencia, 0)::numeric AS pendiente_transferencia,
    COALESCE(m.manual_ingresos, 0)::numeric AS manual_ingresos,
    COALESCE(m.manual_salidas, 0)::numeric AS manual_salidas,
    COALESCE(m.manual_gastos, 0)::numeric AS manual_gastos,
    COALESCE(pd.salidas, 0)::numeric AS pago_deuda_salidas,
    COALESCE(a.total_efectivizacion, 0)::integer AS total_efectivizacion,
    COALESCE(a.total_pago_deuda, 0)::integer AS total_pago_deuda,
    COALESCE(a.directos, 0)::numeric AS directos
  FROM cajas c
  LEFT JOIN LATERAL (
    SELECT
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
          AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
          AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
        THEN COALESCE(op.monto_deposito_cliente, 0)
        ELSE 0
      END) AS recaudacion,
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
         AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) <> 'POS'
         AND (
           (
             UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) IN ('EFECTIVIZACION', 'PAGO DEUDA')
             AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO_DIRECTO')
             AND op.id_caja_cierre_salida IS NULL
             AND (
               (op.id_empresa_ingreso = 7 AND op.id_empresa_cuenta_ingreso = 16 AND op.id_banco_empresa_cuenta_ingreso = 4)
               OR (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 4 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 6 AND op.id_empresa_cuenta_ingreso = 5 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 4 AND op.id_empresa_cuenta_ingreso = 3 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 11 AND op.id_empresa_cuenta_ingreso = 12 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 12 AND op.id_empresa_cuenta_ingreso = 14 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 8 AND op.id_empresa_cuenta_ingreso = 7 AND op.id_banco_empresa_cuenta_ingreso = 3)
               OR (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 33 AND op.id_banco_empresa_cuenta_ingreso = 3)
             )
             AND (op.fecha_registro AT TIME ZONE 'America/Lima')::date =
                 (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date
             AND NOT retencion.retenido_hardcodeado
           )
           OR (
             NOT (
               UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) IN ('EFECTIVIZACION', 'PAGO DEUDA')
               AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO_DIRECTO')
               AND (
                 (op.id_empresa_ingreso = 7 AND op.id_empresa_cuenta_ingreso = 16 AND op.id_banco_empresa_cuenta_ingreso = 4)
                 OR (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 4 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 6 AND op.id_empresa_cuenta_ingreso = 5 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 4 AND op.id_empresa_cuenta_ingreso = 3 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 11 AND op.id_empresa_cuenta_ingreso = 12 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 12 AND op.id_empresa_cuenta_ingreso = 14 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 8 AND op.id_empresa_cuenta_ingreso = 7 AND op.id_banco_empresa_cuenta_ingreso = 3)
                 OR (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 33 AND op.id_banco_empresa_cuenta_ingreso = 3)
               )
             )
             AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
             AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
             AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
           )
         )
        THEN COALESCE(op.monto_deposito_cliente, 0)
        ELSE 0
      END) AS ingresos,
      SUM(CASE
         WHEN UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) = 'DIRECTO_CAJA'
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
          AND op.id_caja_cierre_ingreso IS NULL
          AND op.id_caja_cierre_salida IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
         AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
        THEN COALESCE(op.monto_deposito_cliente, 0)
        ELSE 0
      END) AS directos,
      SUM(CASE
         WHEN op.id_caja_cierre_salida IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_salida = c.id_empresa
         AND op.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria
         AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO')
         AND (
           (
             UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
             AND op.fecha_pagado IS NOT NULL
             AND op.fecha_pagado >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
           )
           OR (
             UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
             AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PROCESADO'
             AND EXISTS (
               SELECT 1
               FROM public.tb_operacion_caja oc_salida
               WHERE oc_salida.id_operacion_proceso = op.id
                 AND oc_salida.id_caja = c.id_caja
                 AND oc_salida.id_caja_cierre IS NULL
                 AND UPPER(BTRIM(COALESCE(oc_salida.tipo_movimiento, ''))) = 'SALIDA'
             )
           )
         )
         THEN CASE
           -- Para las cuentas configuradas la salida de Pago Deuda se toma
           -- del movimiento bancario real agregado en pago_deuda_salidas.
           WHEN UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) = 'PAGO DEUDA'
            AND EXISTS (
              SELECT 1
              FROM cuentas_pago_deuda_salida cfg
              WHERE cfg.id_empresa = c.id_empresa
                AND cfg.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
            )
           THEN CASE
              WHEN EXISTS (
                SELECT 1
                FROM public.tb_operacion_caja oc_salida
                WHERE oc_salida.id_operacion_proceso = op.id
                  AND oc_salida.id_caja = c.id_caja
                  AND oc_salida.id_caja_cierre IS NULL
                  AND UPPER(BTRIM(COALESCE(oc_salida.tipo_origen, ''))) = 'PAGO_DEUDA'
                  AND UPPER(BTRIM(COALESCE(oc_salida.tipo_movimiento, ''))) = 'SALIDA'
              ) THEN 0
             ELSE COALESCE(op.monto_transferencia_cliente, 0)
           END
           ELSE COALESCE(op.monto_transferencia_cliente, 0)
         END
         ELSE 0
      END) AS salidas,
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
          AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
          AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
        THEN COALESCE(op.resultado_comision_banco_ingreso, 0)
        ELSE 0
      END)
      + SUM(CASE
         WHEN op.id_caja_cierre_salida IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_salida = c.id_empresa
         AND op.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria
         AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO')
         AND (
           (
             UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
             AND op.fecha_pagado IS NOT NULL
             AND op.fecha_pagado >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
           )
           OR (
             UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
             AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PROCESADO'
             AND EXISTS (
               SELECT 1
               FROM public.tb_operacion_caja oc_salida
               WHERE oc_salida.id_operacion_proceso = op.id
                 AND oc_salida.id_caja = c.id_caja
                 AND oc_salida.id_caja_cierre IS NULL
                 AND UPPER(BTRIM(COALESCE(oc_salida.tipo_movimiento, ''))) = 'SALIDA'
             )
           )
         )
         THEN COALESCE(op.resultado_comision_banco_salida, 0)
        ELSE 0
      END) AS gastos,
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
         AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
         AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO')
         AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
        THEN COALESCE(op.monto_deposito_cliente, 0)
           - COALESCE(op.monto_transferencia_cliente, 0)
           - COALESCE(op.resultado_comision_banco_ingreso, 0)
           - COALESCE(op.resultado_comision_banco_salida, 0)
        ELSE 0
      END) AS ganancias,
      SUM(CASE
        WHEN retencion.retenido_hardcodeado
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
          AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
         AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN ('ELIMINADO', 'PAGADO', 'DEVUELTO', 'RECHAZADO')
        THEN COALESCE(op.monto_deposito_cliente, 0)
        ELSE 0
      END) AS retenidos,
      SUM(CASE
        WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN ('ELIMINADO', 'PAGADO', 'PROCESADO', 'DEVUELTO', 'RECHAZADO')
         AND op.id_empresa_salida = c.id_empresa
         AND op.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria
         AND COALESCE(op.monto_transferencia_cliente, 0) > 0
        THEN COALESCE(op.monto_transferencia_cliente, 0)
        ELSE 0
      END) AS pendiente_transferencia,
      COUNT(*) FILTER (
        WHERE UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) IN ('EFECTIVIZACION', 'POS')
           OR COALESCE(op.flag_derivado, false) = true
      ) AS total_efectivizacion,
      COUNT(*) FILTER (
        WHERE UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
      ) AS total_pago_deuda
    FROM public.tb_operacion_proceso op
    LEFT JOIN LATERAL (
      SELECT CASE
        WHEN op.fecha_deposito_cliente IS NULL THEN false
        WHEN (
          (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 4 AND op.id_banco_empresa_cuenta_ingreso = 2)
          OR (op.id_empresa_ingreso = 6 AND op.id_empresa_cuenta_ingreso = 5 AND op.id_banco_empresa_cuenta_ingreso = 2)
          OR (op.id_empresa_ingreso = 4 AND op.id_empresa_cuenta_ingreso = 3 AND op.id_banco_empresa_cuenta_ingreso = 2)
          OR (op.id_empresa_ingreso = 11 AND op.id_empresa_cuenta_ingreso = 12 AND op.id_banco_empresa_cuenta_ingreso = 2)
          OR (op.id_empresa_ingreso = 12 AND op.id_empresa_cuenta_ingreso = 14 AND op.id_banco_empresa_cuenta_ingreso = 2)
        ) THEN
          (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima')::date =
          (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date
        WHEN (
          (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 33 AND op.id_banco_empresa_cuenta_ingreso = 3)
          OR (op.id_empresa_ingreso = 7 AND op.id_empresa_cuenta_ingreso = 16 AND op.id_banco_empresa_cuenta_ingreso = 4)
          OR (op.id_empresa_ingreso = 8 AND op.id_empresa_cuenta_ingreso = 7 AND op.id_banco_empresa_cuenta_ingreso = 3)
        ) THEN
          (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima') >= CASE
            WHEN (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::time >= '21:00:00'::time
              THEN (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date + '21:00:00'::time
            ELSE ((CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date - 1) + '21:00:00'::time
          END
          AND (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima') < CASE
            WHEN (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::time >= '21:00:00'::time
              THEN ((CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date + 1) + '21:00:00'::time
            ELSE (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date + '21:00:00'::time
          END
          AND (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima') <=
              (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')
        ELSE false
      END AS retenido_hardcodeado
    ) retencion ON true
    -- Efectivizacion: 3 Pendiente / 4 Pagado; no altera estados de Pago Deuda.
    WHERE op.id_estado <> 10
      AND (
        UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) <> 'EFECTIVIZACION'
        OR op.id_estado IN (3, 4)
      )
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
      AND (
        (op.id_empresa_ingreso = c.id_empresa AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria)
        OR
        (op.id_empresa_salida = c.id_empresa AND op.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria)
      )
      AND (
        op.ruta_origen = c.ruta
        OR op.ruta_destino = c.ruta
        OR (c.ruta = 'safetypay' AND op.ruta_origen = 'interbank')
        OR (c.ruta = 'safetypay' AND op.ruta_destino = 'interbank')
      )
  ) a ON true
  LEFT JOIN LATERAL (
    SELECT
      COALESCE(SUM(COALESCE(oc.monto_salida, 0)), 0) AS salidas
    FROM public.tb_operacion_caja oc
    JOIN cuentas_pago_deuda_salida cfg
      ON cfg.id_empresa = c.id_empresa
     AND cfg.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
     AND cfg.id_empresa = oc.id_empresa
     AND cfg.id_empresa_cuenta_bancaria = oc.id_empresa_cuenta_bancaria
     AND cfg.id_banco = oc.id_banco
    WHERE oc.id_caja = c.id_caja
      AND oc.id_caja_cierre IS NULL
      AND UPPER(BTRIM(COALESCE(oc.tipo_origen, ''))) = 'PAGO_DEUDA'
      AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA'
      AND UPPER(BTRIM(COALESCE(oc.nombre_estado, ''))) <> 'ELIMINADO'
      AND COALESCE(oc.monto_salida, 0) > 0
      AND oc.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
  ) pd ON true
  LEFT JOIN LATERAL (
    SELECT
      COALESCE(SUM(CASE
        WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
        THEN COALESCE(oc.monto_ingreso, 0)
        ELSE 0
      END), 0) AS manual_ingresos,
      COALESCE(SUM(CASE
        WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA'
        THEN COALESCE(oc.monto_salida, 0)
        ELSE 0
      END), 0) AS manual_salidas,
      COALESCE(SUM(COALESCE(oc.monto_gasto, 0)), 0) AS manual_gastos
    FROM public.tb_operacion_caja oc
    WHERE oc.id_caja = c.id_caja
      AND oc.id_caja_cierre IS NULL
      AND oc.id_operacion_proceso IS NULL
      AND UPPER(BTRIM(COALESCE(oc.tipo_origen, ''))) = 'OTROS'
      AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) IN ('INGRESO', 'SALIDA')
      AND oc.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
  ) m ON true
),
ruta_kpi AS (
  SELECT
    k.id,
    k.ruta,
    k.id_estado,
    est.nombre AS nombre_estado,
    k.id_usuario,
    u.nombre AS nombre_usuario,
    k.fecha_registro
  FROM public.v_ruta_operacion_metadata k
  LEFT JOIN public.tb_estado est ON est.id = k.id_estado
  LEFT JOIN public.tb_usuario u ON u.id = k.id_usuario
  WHERE k.ruta = p_ruta
    AND k.id_estado = 1
  ORDER BY k.id
  LIMIT 1
)
SELECT
  COALESCE(rk.id, MAX(pc.id_caja)) AS id,
  p_ruta AS ruta,
  COALESCE(SUM(pc.saldo_inicial), 0) AS caja_inicial,
  COALESCE(SUM(
    -- La Caja Inicial es informativa y no forma parte del saldo operativo.
    -- Los depositos retenidos quedan fuera de pc.ingresos; los directos
    -- mantienen su impacto en Caja Actual sin generar recaudacion ni ganancia.
    pc.ingresos
      + pc.directos
      + pc.manual_ingresos
      - pc.salidas
      - pc.pago_deuda_salidas
      - pc.manual_salidas
  ), 0) AS caja_actual,
  COALESCE(SUM(pc.recaudacion), 0) AS total_recaudado,
  COALESCE(SUM(pc.manual_ingresos + pc.directos), 0) AS ingresos,
  COALESCE(SUM(pc.salidas + pc.pago_deuda_salidas + pc.manual_salidas), 0) AS salidas,
  COALESCE(SUM(pc.gastos + pc.manual_gastos), 0) AS gastos_operacionales,
  COALESCE(SUM(pc.ganancias), 0) AS ganancias,
  COALESCE(SUM(pc.retenidos), 0) AS ingresos_retenidos,
  0::numeric AS fuera_horario,
  COALESCE(SUM(pc.pendiente_transferencia), 0) AS pendiente_depositar,
  COALESCE(SUM(pc.total_efectivizacion), 0)::integer AS total_efectivizacion,
  COALESCE(SUM(pc.total_pago_deuda), 0)::integer AS total_pago_deuda,
  rk.id_estado,
  rk.nombre_estado,
  rk.id_usuario,
  rk.nombre_usuario,
  COALESCE(rk.fecha_registro, MAX(pc.caja_fecha_registro)) AS fecha_registro,
  COALESCE(SUM(pc.recaudacion), 0) AS caja_recaudacion,
  COALESCE(SUM(pc.pendiente_transferencia), 0) AS pendiente_transferencia
FROM por_caja pc
FULL JOIN ruta_kpi rk ON true
GROUP BY rk.id, rk.ruta, rk.id_estado, rk.nombre_estado, rk.id_usuario, rk.nombre_usuario, rk.fecha_registro;
$function$
;
COMMIT;
