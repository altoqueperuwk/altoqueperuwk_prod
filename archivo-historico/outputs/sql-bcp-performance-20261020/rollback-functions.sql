CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_bandeja_unificada(p_tab character varying, p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_filtro_estado character varying DEFAULT NULL::character varying, p_codigo_operacion character varying DEFAULT NULL::character varying, p_dni_cliente character varying DEFAULT NULL::character varying, p_fecha_deposito_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_deposito_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH args AS (
    SELECT
      LOWER(BTRIM(COALESCE(p_ruta, ''))) AS ruta,
      UPPER(BTRIM(COALESCE(p_filtro_estado, 'TODOS'))) AS filtro_estado,
      (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL) AS historico
  )
  SELECT to_jsonb(op)
  FROM public.tb_operacion_proceso op
  CROSS JOIN args a
  WHERE
    (
      (
        NOT a.historico
        AND COALESCE(op.id_estado, 0) <> 10
        AND op.id_caja_cierre IS NULL
      )
      OR (
        a.historico
        AND (
          EXISTS (
            SELECT 1
            FROM public.tb_caja_operativa_cierre ch
            WHERE ch.id = COALESCE(op.id_caja_cierre_salida, op.id_caja_cierre)
              AND (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
          )
        )
        AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN (
          'PENDIENTE', 'RECHAZADO', 'SOLICITADO', 'PROCESADO'
        )
      )
    )
    AND (
      p_codigo_operacion IS NULL
      OR COALESCE(op.codigo_operacion_deposito_cliente, '') ILIKE '%' || p_codigo_operacion || '%'
    )
    AND (
      p_dni_cliente IS NULL
      OR COALESCE(op.dni_cliente, '') ILIKE '%' || p_dni_cliente || '%'
    )
    AND (p_fecha_deposito_desde IS NULL OR op.fecha_deposito_cliente >= p_fecha_deposito_desde)
    AND (p_fecha_deposito_hasta IS NULL OR op.fecha_deposito_cliente <= p_fecha_deposito_hasta)
    AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
    AND (
      a.filtro_estado = 'TODOS'
      OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = a.filtro_estado
    )
    AND (
      (
        UPPER(COALESCE(op.tipo_servicio, '')) = 'EFECTIVIZACION'
        AND COALESCE(op.flag_derivado, false) = false
        AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
        AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )
      OR (
        COALESCE(op.flag_derivado, false) = true
        AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
        AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )
      OR (
        COALESCE(op.flag_derivado, false) = true
        AND LOWER(COALESCE(op.ruta_origen, '')) = a.ruta
        AND (p_id_empresa IS NULL OR COALESCE(op.id_empresa_salida_origen, op.id_empresa_salida) = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR COALESCE(op.id_empresa_cuenta_salida_origen, op.id_empresa_cuenta_salida) = p_id_empresa_cuenta_bancaria)
      )
      OR (
        LOWER(COALESCE(op.ruta_origen, '')) = 'pos'
        AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
        AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )
    )
  ORDER BY
    COALESCE(op.fecha_deposito_cliente, op.fecha_registro) ASC,
    op.fecha_registro ASC,
    op.id ASC;
$function$

CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_retencion_bandeja_badges(p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS TABLE(tab character varying, cantidad integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH args AS (
    SELECT LOWER(BTRIM(COALESCE(p_ruta, ''))) AS ruta
  ),
  base AS (
    SELECT op.*
    FROM public.tb_operacion_proceso op
    CROSS JOIN args a
    WHERE a.ruta IN ('bcp', 'scotiabank', 'banbif', 'safetypay')
      AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
      AND COALESCE(op.id_estado, 0) <> 10
      AND (
        (p_fecha_caja_cierre_desde IS NULL AND p_fecha_caja_cierre_hasta IS NULL)
        OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN (
          'PENDIENTE', 'RECHAZADO', 'SOLICITADO', 'PROCESADO'
        )
      )
      AND (
        p_fecha_caja_cierre_desde IS NOT NULL
        OR p_fecha_caja_cierre_hasta IS NOT NULL
            OR COALESCE(op.flag_retenido, false) = true
        OR (
          COALESCE(op.flag_retenido, false) = false
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN ('PAGADO', 'ELIMINADO')
        )
      )
      AND (
        (
          p_fecha_caja_cierre_desde IS NULL
          AND p_fecha_caja_cierre_hasta IS NULL
          AND op.id_caja_cierre IS NULL
        )
        OR (
          (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND (
            (
              op.id_caja_cierre IS NOT NULL
              AND (p_fecha_caja_cierre_desde IS NULL OR op.fecha_caja_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR op.fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
            )
            OR (
              COALESCE(op.flag_retenido, false) = true
              AND COALESCE(op.flag_fuera_horario, false) = false
              AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
              AND EXISTS (
                SELECT 1
                FROM public.tb_caja_operativa_cierre ch
                JOIN public.tb_ruta_operacion_caja rc
                  ON rc.id_empresa = ch.id_empresa
                 AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
                 AND LOWER(BTRIM(COALESCE(rc.ruta, ''))) = a.ruta
                WHERE (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
                  AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
                  AND (
                    (
                      ch.id_empresa = op.id_empresa_salida
                      AND ch.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_salida
                    )
                    OR (
                      ch.id_empresa = op.id_empresa_ingreso
                      AND ch.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
                    )
                  )
                  AND (
                    ch.fecha_apertura IS NULL
                    OR COALESCE(op.fecha_pagado, op.fecha_registro) >= ch.fecha_apertura
                  )
                  AND COALESCE(op.fecha_pagado, op.fecha_registro) <= ch.fecha_cierre
              )
            )
          )
        )
      )
  ),
  conteos AS (
    SELECT
      COUNT(*) FILTER (
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'EFECTIVIZACION'
          AND COALESCE(flag_derivado, false) = false
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO', 'RECHAZADO')
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS efectivizacion,
      COUNT(*) FILTER (
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'PAGO DEUDA'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS pago_deuda,
      COUNT(*) FILTER (
        WHERE COALESCE(flag_derivado, false) = true
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS derivados,
      COUNT(*) FILTER (
        WHERE LOWER(COALESCE(ruta_origen, '')) = 'pos'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (p_id_empresa IS NULL OR COALESCE(id_empresa_salida, id_empresa_ingreso) = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS pos,
      COUNT(*) FILTER (
        WHERE COALESCE(flag_retenido, false) = true
          AND COALESCE(flag_fuera_horario, false) = false
          AND (
            (
              p_fecha_caja_cierre_desde IS NULL
              AND p_fecha_caja_cierre_hasta IS NULL
              AND id_caja_cierre IS NULL
            )
            OR (
              (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
              AND id_caja_cierre IS NOT NULL
              AND (p_fecha_caja_cierre_desde IS NULL OR fecha_caja_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
            )
          )
          AND (p_id_empresa IS NULL OR id_empresa_ingreso = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
      )::integer AS retenidos
    FROM base
  )
  SELECT 'Efectivizacion'::character varying, efectivizacion FROM conteos
  UNION ALL
  SELECT 'Pago Deuda'::character varying, pago_deuda FROM conteos
  UNION ALL
  SELECT 'Derivados'::character varying, derivados FROM conteos
  UNION ALL
  SELECT 'POS'::character varying, pos FROM conteos
  UNION ALL
  SELECT 'Retenidos'::character varying, retenidos FROM conteos;
$function$

CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_retencion_empresa_badges(p_ruta character varying, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS TABLE(tab character varying, id_empresa bigint, cantidad integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH args AS (
    SELECT LOWER(BTRIM(COALESCE(p_ruta, ''))) AS ruta
  ),
  base AS (
    SELECT op.*
    FROM public.tb_operacion_proceso op
    CROSS JOIN args a
    WHERE a.ruta IN ('bcp', 'scotiabank', 'banbif', 'safetypay')
      AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
      AND COALESCE(op.id_estado, 0) <> 10
      AND (
        (p_fecha_caja_cierre_desde IS NULL AND p_fecha_caja_cierre_hasta IS NULL)
        OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN (
          'PENDIENTE', 'RECHAZADO', 'SOLICITADO', 'PROCESADO'
        )
      )
      AND (
        p_fecha_caja_cierre_desde IS NOT NULL
        OR p_fecha_caja_cierre_hasta IS NOT NULL
        OR COALESCE(op.flag_retenido, false) = true
        OR (
          COALESCE(op.flag_retenido, false) = false
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN ('PAGADO', 'ELIMINADO')
        )
      )
      AND (
        (
          p_fecha_caja_cierre_desde IS NULL
          AND p_fecha_caja_cierre_hasta IS NULL
          AND op.id_caja_cierre IS NULL
        )
        OR (
          (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND (
            (
              op.id_caja_cierre IS NOT NULL
              AND (p_fecha_caja_cierre_desde IS NULL OR op.fecha_caja_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR op.fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
            )
            OR (
              COALESCE(op.flag_retenido, false) = true
              AND COALESCE(op.flag_fuera_horario, false) = false
              AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
              AND EXISTS (
                SELECT 1
                FROM public.tb_caja_operativa_cierre ch
                JOIN public.tb_ruta_operacion_caja rc
                  ON rc.id_empresa = ch.id_empresa
                 AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
                 AND LOWER(BTRIM(COALESCE(rc.ruta, ''))) = a.ruta
                WHERE (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
                  AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
                  AND (
                    (
                      ch.id_empresa = op.id_empresa_salida
                      AND ch.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_salida
                    )
                    OR (
                      ch.id_empresa = op.id_empresa_ingreso
                      AND ch.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
                    )
                  )
                  AND (
                    ch.fecha_apertura IS NULL
                    OR COALESCE(op.fecha_pagado, op.fecha_registro) >= ch.fecha_apertura
                  )
                  AND COALESCE(op.fecha_pagado, op.fecha_registro) <= ch.fecha_cierre
              )
            )
          )
        )
      )
  ),
  pago_deuda_rows AS (
    SELECT
      'Pago Deuda'::character varying AS tab,
      NULLIF(pago.row_data ->> 'id_empresa_salida', '')::bigint AS id_empresa
    FROM public.f_get_tb_pago_deuda_bandeja(
      p_ruta := LOWER(BTRIM(COALESCE(p_ruta, ''))),
      p_id_empresa_cuenta_salida := p_id_empresa_cuenta_bancaria,
      p_fecha_caja_cierre_desde := p_fecha_caja_cierre_desde,
      p_fecha_caja_cierre_hasta := p_fecha_caja_cierre_hasta
    ) AS pago(row_data)
    WHERE COALESCE(NULLIF(pago.row_data ->> 'id_estado', '')::bigint, 0) <> 10
      AND UPPER(BTRIM(COALESCE(pago.row_data ->> 'nombre_estado', ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND COALESCE((pago.row_data ->> 'flag_retenido')::boolean, false) = false
      AND NULLIF(pago.row_data ->> 'id_empresa_salida', '') IS NOT NULL
  ),
  empresa_rows AS (
    SELECT 'Efectivizacion'::character varying AS tab, id_empresa_salida AS id_empresa
    FROM base
    WHERE UPPER(COALESCE(tipo_servicio, '')) = 'EFECTIVIZACION'
      AND COALESCE(flag_derivado, false) = false
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO', 'RECHAZADO')
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      AND id_empresa_salida IS NOT NULL

    UNION ALL
    SELECT tab, id_empresa
    FROM pago_deuda_rows

    UNION ALL
    SELECT 'Derivados'::character varying AS tab, id_empresa_salida AS id_empresa
    FROM base
    WHERE COALESCE(flag_derivado, false) = true
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      AND id_empresa_salida IS NOT NULL

    UNION ALL
    SELECT 'POS'::character varying AS tab, COALESCE(id_empresa_salida, id_empresa_ingreso) AS id_empresa
    FROM base
    WHERE LOWER(COALESCE(ruta_origen, '')) = 'pos'
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      AND COALESCE(id_empresa_salida, id_empresa_ingreso) IS NOT NULL

    UNION ALL
    SELECT 'Retenidos'::character varying AS tab, id_empresa_ingreso AS id_empresa
    FROM base
    WHERE COALESCE(flag_retenido, false) = true
      AND COALESCE(flag_fuera_horario, false) = false
      AND (
        (
          p_fecha_caja_cierre_desde IS NULL
          AND p_fecha_caja_cierre_hasta IS NULL
          AND id_caja_cierre IS NULL
        )
        OR (
          (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND id_caja_cierre IS NOT NULL
          AND (p_fecha_caja_cierre_desde IS NULL OR fecha_caja_cierre >= p_fecha_caja_cierre_desde)
          AND (p_fecha_caja_cierre_hasta IS NULL OR fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
        )
      )
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
      AND id_empresa_ingreso IS NOT NULL
  )
  SELECT empresa_rows.tab, empresa_rows.id_empresa, COUNT(*)::integer AS cantidad
  FROM empresa_rows
  GROUP BY empresa_rows.tab, empresa_rows.id_empresa
  HAVING COUNT(*) > 0
  ORDER BY empresa_rows.tab, empresa_rows.id_empresa;
$function$

CREATE OR REPLACE FUNCTION public.f_get_tb_ruta_operacion_gastos_salida_v2(p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_id_caja bigint DEFAULT NULL::bigint, p_id_caja_cierre bigint DEFAULT NULL::bigint)
 RETURNS numeric
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH caja AS (
    SELECT
      c.id,
      c.fecha_apertura
    FROM public.tb_caja_operativa c
    JOIN public.tb_ruta_operacion_caja rc
      ON rc.id_empresa = c.id_empresa
     AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
     AND rc.id_estado = 1
    WHERE LOWER(BTRIM(rc.ruta)) = LOWER(BTRIM(p_ruta))
      AND (p_id_caja IS NULL OR c.id = p_id_caja)
      AND (p_id_empresa IS NULL OR c.id_empresa = p_id_empresa)
      AND (
        p_id_empresa_cuenta_bancaria IS NULL
        OR c.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria
      )
  )
  SELECT COALESCE(SUM(COALESCE(op.resultado_comision_banco_salida, 0)), 0)
  FROM public.tb_operacion_proceso op
  -- Efectivizacion: 3 Pendiente / 4 Pagado; no altera estados de Pago Deuda.
  WHERE op.id_estado <> 10
    AND (
      UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) <> 'EFECTIVIZACION'
      OR op.id_estado IN (3, 4)
    )
    AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
    AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN (
      'DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO'
    )
    AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
    AND (
      p_id_empresa_cuenta_bancaria IS NULL
      OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria
    )
    AND (
      (
        p_id_caja_cierre IS NULL
        AND op.id_caja_cierre IS NULL
        AND op.id_caja_cierre_salida IS NULL
        AND EXISTS (
          SELECT 1
          FROM caja c
          WHERE c.id = COALESCE(p_id_caja, c.id)
            AND (
              (
                op.id_estado = 4
                AND op.fecha_pagado IS NOT NULL
                AND op.fecha_pagado >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
              )
              OR (
                UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
                AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PROCESADO'
                AND EXISTS (
                  SELECT 1
                  FROM public.tb_operacion_caja oc
                  WHERE oc.id_operacion_proceso = op.id
                    AND oc.id_caja = c.id
                    AND oc.id_caja_cierre IS NULL
                    AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA'
                )
              )
            )
        )
      )
      OR (
        p_id_caja_cierre IS NOT NULL
        AND (
          op.id_caja_cierre_salida = p_id_caja_cierre
          OR (
            op.id_caja_cierre_salida IS NULL
            AND op.id_caja_cierre = p_id_caja_cierre
          )
        )
        AND (
          op.id_estado = 4
          OR (
            UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
            AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PROCESADO'
          )
        )
      )
    );
$function$
