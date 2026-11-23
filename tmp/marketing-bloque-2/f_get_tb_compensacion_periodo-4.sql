CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_periodo(p_id bigint DEFAULT NULL::bigint, p_periodo_desde date DEFAULT NULL::date, p_periodo_hasta date DEFAULT NULL::date, p_estado_periodo character varying DEFAULT NULL::character varying)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'LIQUIDACIONES',
    'CONSULTAR'
  );
  v_alcance := v_contexto ->> 'alcance';

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', pe.id,
    'periodo', pe.periodo,
    'nombre', pe.nombre,
    'fecha_inicio', pe.fecha_inicio,
    'fecha_fin', pe.fecha_fin,
    'zona_horaria', pe.zona_horaria,
    'estado_periodo', pe.estado_periodo,
    'numero_calculo', pe.numero_calculo,
    'fecha_apertura', pe.fecha_apertura,
    'fecha_aprobacion', pe.fecha_aprobacion,
    'fecha_cierre', pe.fecha_cierre,
    'id_usuario_abre', pe.id_usuario_abre,
    'id_usuario_actualiza', pe.id_usuario_actualiza,
    'fecha_actualizacion', pe.fecha_actualizacion,
    'total_liquidaciones', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COUNT(*)
        FROM public.tb_compensacion_liquidacion l
        WHERE l.id_periodo = pe.id
          AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
      )
      ELSE NULL
    END,
    'liquidaciones_pendientes', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COUNT(*)
        FROM public.tb_compensacion_liquidacion l
        WHERE l.id_periodo = pe.id
          AND l.estado_liquidacion IN (
            'BORRADOR', 'CALCULADA', 'OBSERVADA', 'APROBADA', 'PAGO_PARCIAL'
          )
      )
      ELSE NULL
    END,
    'total_pagar', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COALESCE(SUM(l.total_pagar), 0)
        FROM public.tb_compensacion_liquidacion l
        WHERE l.id_periodo = pe.id
          AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
      )
      ELSE NULL
    END,
    'total_pagado', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COALESCE(SUM(l.total_pagado), 0)
        FROM public.tb_compensacion_liquidacion l
        WHERE l.id_periodo = pe.id
          AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA')
      )
      ELSE NULL
    END,
    'solicitudes_asistencia_pendientes', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COUNT(*)
        FROM public.tb_asistencia_solicitud sa
        JOIN public.tb_asistencia_jornada aj ON aj.id = sa.id_jornada
        WHERE aj.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
          AND sa.estado_solicitud = 'PENDIENTE'
      )
      ELSE NULL
    END,
    'eventos_pendientes', CASE WHEN v_alcance = 'GLOBAL' THEN (
        SELECT COUNT(*)
        FROM public.tb_compensacion_evento ev
        WHERE ev.fecha_evento::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
          AND ev.estado_evento = 'PENDIENTE'
      )
      ELSE NULL
    END,
    'tiene_cierre_vigente', EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cierre ci
      WHERE ci.id_periodo = pe.id
        AND ci.estado_cierre = 'VIGENTE'
    )
  )
  FROM public.tb_compensacion_periodo pe
  WHERE (p_id IS NULL OR pe.id = p_id)
    AND (
      p_periodo_desde IS NULL
      OR pe.periodo >= date_trunc('month', p_periodo_desde)::date
    )
    AND (
      p_periodo_hasta IS NULL
      OR pe.periodo <= date_trunc('month', p_periodo_hasta)::date
    )
    AND (
      p_estado_periodo IS NULL
      OR pe.estado_periodo = UPPER(TRIM(p_estado_periodo))
    )
  ORDER BY pe.periodo DESC, pe.id DESC;
END;
$function$
