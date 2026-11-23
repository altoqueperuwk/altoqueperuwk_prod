CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_reporte_asistencia(p_id_periodo bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_sucursal bigint;
  v_id_colaborador bigint;
  v_id_cierre bigint;
  v_fecha_inicio date;
  v_fecha_fin date;
  v_items jsonb;
  v_resumen jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_reporte_contexto(
    p_id_periodo, 'CONSULTAR', p_id_sucursal, p_id_colaborador
  );
  v_id_sucursal := NULLIF(v_contexto ->> 'id_sucursal_efectiva', '')::bigint;
  v_id_colaborador := NULLIF(v_contexto ->> 'id_colaborador_efectivo', '')::bigint;
  v_id_cierre := NULLIF(v_contexto ->> 'id_cierre_vigente', '')::bigint;
  v_fecha_inicio := (v_contexto ->> 'fecha_inicio')::date;
  v_fecha_fin := (v_contexto ->> 'fecha_fin')::date;

  WITH base AS (
    SELECT *
    FROM public.f_private_compensacion_reporte_liquidaciones(p_id_periodo)
    WHERE (v_id_sucursal IS NULL OR id_sucursal = v_id_sucursal)
      AND (v_id_colaborador IS NULL OR id_colaborador = v_id_colaborador)
  ), metricas AS (
    SELECT
      b.id_colaborador,
      b.colaborador_nombre,
      b.colaborador_documento,
      b.id_sucursal,
      b.sucursal_nombre,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'dias_pagables')::integer, 0)
        ELSE COALESCE(j.dias_pagables, 0)
      END AS dias_pagables,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'dias_completos')::integer, 0)
        ELSE COALESCE(j.dias_completos, 0)
      END AS dias_completos,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'dias_con_tardanza')::integer, 0)
        ELSE COALESCE(j.dias_con_tardanza, 0)
      END AS dias_con_tardanza,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'minutos_tardanza')::integer, 0)
        ELSE COALESCE(j.minutos_tardanza, 0)
      END AS minutos_tardanza,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'dias_con_horas_extra')::integer, 0)
        ELSE COALESCE(j.dias_con_horas_extra, 0)
      END AS dias_con_horas_extra,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'minutos_extra')::integer, 0)
        ELSE COALESCE(j.minutos_extra, 0)
      END AS minutos_extra,
      CASE WHEN v_id_cierre IS NOT NULL
        THEN COALESCE((s.item ->> 'dias_incompletos')::integer, 0)
        ELSE COALESCE(j.dias_incompletos, 0)
      END AS dias_incompletos
    FROM base b
    LEFT JOIN LATERAL (
      SELECT a.value AS item
      FROM public.tb_compensacion_cierre c
      CROSS JOIN LATERAL jsonb_array_elements(c.snapshot_resumen -> 'asistencia') a(value)
      WHERE c.id = v_id_cierre
        AND (a.value ->> 'id_colaborador')::bigint = b.id_colaborador
      LIMIT 1
    ) s ON v_id_cierre IS NOT NULL
    LEFT JOIN LATERAL (
      SELECT
        COUNT(aj.id) FILTER (
          WHERE aj.estado_dia NOT IN (
            'DESCANSO', 'VACACIONES', 'LICENCIA', 'PENDIENTE'
          )
        )::integer AS dias_pagables,
        COUNT(aj.id) FILTER (WHERE aj.estado_dia = 'COMPLETO')::integer
          AS dias_completos,
        COUNT(aj.id) FILTER (WHERE aj.minutos_tardanza > 0)::integer
          AS dias_con_tardanza,
        COALESCE(SUM(aj.minutos_tardanza), 0)::integer AS minutos_tardanza,
        COUNT(aj.id) FILTER (WHERE aj.minutos_extra > 0)::integer
          AS dias_con_horas_extra,
        COALESCE(SUM(aj.minutos_extra), 0)::integer AS minutos_extra,
        COUNT(aj.id) FILTER (
          WHERE aj.estado_dia IN ('FALTA_ENTRADA', 'FALTA_SALIDA', 'AUSENTE')
        )::integer AS dias_incompletos
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = b.id_colaborador
        AND aj.fecha BETWEEN v_fecha_inicio AND v_fecha_fin
    ) j ON v_id_cierre IS NULL
  )
  SELECT
    COALESCE(jsonb_agg(to_jsonb(metricas) ORDER BY colaborador_nombre), '[]'::jsonb),
    jsonb_build_object(
      'total_colaboradores', COUNT(*),
      'dias_pagables', COALESCE(SUM(dias_pagables), 0),
      'dias_completos', COALESCE(SUM(dias_completos), 0),
      'dias_con_tardanza', COALESCE(SUM(dias_con_tardanza), 0),
      'minutos_tardanza', COALESCE(SUM(minutos_tardanza), 0),
      'dias_con_horas_extra', COALESCE(SUM(dias_con_horas_extra), 0),
      'minutos_extra', COALESCE(SUM(minutos_extra), 0),
      'dias_incompletos', COALESCE(SUM(dias_incompletos), 0)
    )
  INTO v_items, v_resumen
  FROM metricas;

  RETURN jsonb_build_object(
    'periodo', v_contexto -> 'periodo',
    'fuente', v_contexto -> 'fuente_reporte',
    'definiciones', jsonb_build_object(
      'dias_pagables', 'Jornadas distintas de descanso, vacaciones, licencia o pendiente',
      'dias_incompletos', 'Jornadas con falta de entrada, falta de salida o ausencia'
    ),
    'resumen', v_resumen,
    'items', v_items
  );
END;
$function$
