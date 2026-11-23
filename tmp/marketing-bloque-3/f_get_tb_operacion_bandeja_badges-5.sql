CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_bandeja_badges(p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS TABLE(tab character varying, cantidad integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH base AS (
    SELECT op.*
    FROM public.tb_operacion_proceso op
    WHERE COALESCE(op.ruta_destino, op.ruta_origen) = p_ruta
      AND COALESCE(op.id_estado, 0) <> 10
      AND (
        (
          p_fecha_caja_cierre_desde IS NULL
          AND p_fecha_caja_cierre_hasta IS NULL
          AND op.id_caja_cierre IS NULL
        )
        OR (
          (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND op.id_caja_cierre IS NOT NULL
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN (
            'PENDIENTE', 'RECHAZADO', 'SOLICITADO', 'PROCESADO'
          )
          AND (p_fecha_caja_cierre_desde IS NULL OR op.fecha_caja_cierre >= p_fecha_caja_cierre_desde)
          AND (p_fecha_caja_cierre_hasta IS NULL OR op.fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
        )
      )
  ),
  conteos AS (
    SELECT
      COUNT(*) FILTER (
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'EFECTIVIZACION'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND COALESCE(flag_derivado, false) = false
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
      )::integer AS efectivizacion,
      COUNT(*) FILTER (
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'PAGO DEUDA'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND COALESCE(flag_retenido, false) = false
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS pago_deuda,
      COUNT(*) FILTER (
        WHERE COALESCE(flag_derivado, false) = true
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (
            p_id_empresa IS NULL
            OR id_empresa_ingreso = p_id_empresa
            OR id_empresa_salida = p_id_empresa
          )
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS derivados,
      COUNT(*) FILTER (
        WHERE LOWER(COALESCE(ruta_origen, '')) = 'pos'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND COALESCE(flag_retenido, false) = false
          AND (
            p_id_empresa IS NULL
            OR id_empresa_ingreso = p_id_empresa
            OR id_empresa_salida = p_id_empresa
          )
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS pos,
      COUNT(*) FILTER (
        WHERE false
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
