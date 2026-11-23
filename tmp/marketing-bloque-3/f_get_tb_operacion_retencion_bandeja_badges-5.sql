CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_retencion_bandeja_badges(p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS TABLE(tab character varying, cantidad integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH args AS (
    SELECT LOWER(BTRIM(COALESCE(p_ruta, ''))) AS ruta
  ),
  base AS (
    SELECT op.tipo_servicio, op.flag_derivado, op.id_estado,
      op.id_empresa_salida, op.id_empresa_cuenta_salida, op.nombre_estado,
      op.ruta_origen, op.id_empresa_ingreso, op.id_empresa_cuenta_ingreso,
      op.flag_retenido, op.flag_fuera_horario, op.id_caja_cierre, op.fecha_caja_cierre
    FROM public.tb_operacion_proceso op
    CROSS JOIN args a
    WHERE a.ruta IN ('bcp', 'scotiabank', 'banbif', 'safetypay')
      AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
      AND op.id_estado <> 10
      AND (
        UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) <> 'EFECTIVIZACION'
        OR op.id_estado IN (3, 4)
      )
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
          AND id_estado = 3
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
