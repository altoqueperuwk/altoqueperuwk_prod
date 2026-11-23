CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_retencion_bandeja(p_tab character varying, p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_filtro_estado character varying DEFAULT NULL::character varying, p_codigo_operacion character varying DEFAULT NULL::character varying, p_dni_cliente character varying DEFAULT NULL::character varying, p_fecha_deposito_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_deposito_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH args AS (
    SELECT
      LOWER(BTRIM(COALESCE(p_ruta, ''))) AS ruta,
      UPPER(BTRIM(COALESCE(p_tab, ''))) AS tab,
      UPPER(BTRIM(COALESCE(p_filtro_estado, 'TODOS'))) AS filtro_estado
  ),
  base AS (
    SELECT op.*
    FROM public.tb_operacion_proceso op
    CROSS JOIN args a
    WHERE a.ruta IN ('bcp', 'scotiabank', 'banbif', 'safetypay')
      AND (a.tab = 'ELIMINADOS' OR COALESCE(op.id_estado, 0) <> 10)
      AND (
        (a.tab = 'EFECTIVIZACION' AND (
          LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
          OR (COALESCE(op.flag_derivado, false) = true AND LOWER(COALESCE(op.ruta_origen, '')) = a.ruta)
        ))
        OR (a.tab <> 'EFECTIVIZACION' AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta)
      )
      AND (p_codigo_operacion IS NULL OR COALESCE(op.codigo_operacion_deposito_cliente, '') ILIKE '%' || p_codigo_operacion || '%')
      AND (p_dni_cliente IS NULL OR COALESCE(op.dni_cliente, '') ILIKE '%' || p_dni_cliente || '%')
      AND (p_fecha_deposito_desde IS NULL OR op.fecha_deposito_cliente >= p_fecha_deposito_desde)
      AND (p_fecha_deposito_hasta IS NULL OR op.fecha_deposito_cliente <= p_fecha_deposito_hasta)
      AND (
        (p_fecha_caja_cierre_desde IS NULL AND p_fecha_caja_cierre_hasta IS NULL)
        OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN (
          'PENDIENTE', 'RECHAZADO', 'SOLICITADO', 'PROCESADO'
        )
      )
      AND (
        (
          p_fecha_caja_cierre_desde IS NULL
          AND p_fecha_caja_cierre_hasta IS NULL
          AND (
            (
              a.tab = 'RETENIDOS'
              AND op.id_caja_cierre IS NULL
              AND COALESCE(op.flag_retenido, false) = true
              AND COALESCE(op.flag_fuera_horario, false) = false
            )
            OR (
              a.tab <> 'RETENIDOS'
              AND op.id_caja_cierre IS NULL
              AND NOT (
                UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
                AND EXISTS (
                  SELECT 1
                  FROM public.tb_caja_operativa_cierre ch
                  JOIN public.tb_ruta_operacion_caja rc
                    ON rc.id_empresa = ch.id_empresa
                   AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
                   AND LOWER(BTRIM(COALESCE(rc.ruta, ''))) = a.ruta
                  WHERE (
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
        OR (
          a.tab <> 'RETENIDOS'
          AND (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND (
            (
              op.id_caja_cierre IS NOT NULL
              AND (p_fecha_caja_cierre_desde IS NULL OR op.fecha_caja_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR op.fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
            )
            OR (
              op.id_caja_cierre IS NULL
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
        OR (
          a.tab = 'RETENIDOS'
          AND (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND op.id_caja_cierre IS NOT NULL
          AND (p_fecha_caja_cierre_desde IS NULL OR op.fecha_caja_cierre >= p_fecha_caja_cierre_desde)
          AND (p_fecha_caja_cierre_hasta IS NULL OR op.fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
          AND COALESCE(op.flag_retenido, false) = true
          AND COALESCE(op.flag_fuera_horario, false) = false
        )
      )
  )
  SELECT to_jsonb(b)
  FROM base b
  CROSS JOIN args a
  WHERE (
      a.tab = 'EFECTIVIZACION'
      AND UPPER(COALESCE(b.tipo_servicio, '')) = 'EFECTIVIZACION'
      AND (
        (
          COALESCE(b.flag_derivado, false) = false
          AND (p_id_empresa IS NULL OR b.id_empresa_salida = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR b.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
        )
        OR (
          COALESCE(b.flag_derivado, false) = true
          AND LOWER(COALESCE(b.ruta_origen, '')) = a.ruta
          AND (p_id_empresa IS NULL OR COALESCE(b.id_empresa_salida_origen, b.id_empresa_salida) = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR COALESCE(b.id_empresa_cuenta_salida_origen, b.id_empresa_cuenta_salida) = p_id_empresa_cuenta_bancaria)
        )
      )
      AND (
        a.filtro_estado = 'TODOS'
        OR UPPER(BTRIM(COALESCE(b.nombre_estado, ''))) = a.filtro_estado
      )
    )
    OR (
      a.tab = 'RETENIDOS'
      AND COALESCE(b.flag_retenido, false) = true
      AND COALESCE(b.flag_fuera_horario, false) = false
      AND (
        (
          p_fecha_caja_cierre_desde IS NULL
          AND p_fecha_caja_cierre_hasta IS NULL
          AND b.id_caja_cierre IS NULL
        )
        OR (
          (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND b.id_caja_cierre IS NOT NULL
          AND (p_fecha_caja_cierre_desde IS NULL OR b.fecha_caja_cierre >= p_fecha_caja_cierre_desde)
          AND (p_fecha_caja_cierre_hasta IS NULL OR b.fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
        )
      )
      AND (p_id_empresa IS NULL OR b.id_empresa_ingreso = p_id_empresa)
      AND (p_id_empresa_cuenta_bancaria IS NULL OR b.id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
    )
    OR (
      a.tab = 'PAGO DEUDA'
      AND UPPER(COALESCE(b.tipo_servicio, '')) = 'PAGO DEUDA'
      AND (p_id_empresa IS NULL OR b.id_empresa_salida = p_id_empresa)
      AND (p_id_empresa_cuenta_bancaria IS NULL OR b.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      AND (
        a.filtro_estado = 'TODOS'
        OR UPPER(BTRIM(COALESCE(b.nombre_estado, ''))) = a.filtro_estado
      )
    )
    OR (
      a.tab = 'DERIVADOS'
      AND COALESCE(b.flag_derivado, false) = true
      AND (p_id_empresa IS NULL OR b.id_empresa_salida = p_id_empresa)
      AND (p_id_empresa_cuenta_bancaria IS NULL OR b.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      AND (
        a.filtro_estado = 'TODOS'
        OR UPPER(BTRIM(COALESCE(b.nombre_estado, ''))) = a.filtro_estado
      )
    )
    OR (
      a.tab = 'POS'
      AND LOWER(COALESCE(b.ruta_origen, '')) = 'pos'
      AND (p_id_empresa_cuenta_bancaria IS NULL OR b.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      AND (
        a.filtro_estado = 'TODOS'
        OR UPPER(BTRIM(COALESCE(b.nombre_estado, ''))) = a.filtro_estado
      )
    )
    OR (
      a.tab = 'ELIMINADOS'
      AND b.id_estado = 10
      AND UPPER(COALESCE(b.tipo_servicio, '')) = 'EFECTIVIZACION'
      AND (p_id_empresa IS NULL OR b.id_empresa_salida = p_id_empresa)
      AND (p_id_empresa_cuenta_bancaria IS NULL OR b.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
    )
  ORDER BY
    COALESCE(b.fecha_deposito_cliente, b.fecha_registro) ASC,
    b.fecha_registro ASC,
    b.id ASC;
$function$
