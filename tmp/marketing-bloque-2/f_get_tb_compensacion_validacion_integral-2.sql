CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_validacion_integral(p_id_periodo bigint DEFAULT NULL::bigint, p_incluir_advertencias boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_errores integer;
  v_advertencias integer;
  v_hallazgos jsonb;
  v_periodo jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('REPORTES', 'CONSULTAR');
  IF v_contexto ->> 'alcance' <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La validacion integral requiere alcance GLOBAL';
  END IF;

  IF p_id_periodo IS NOT NULL THEN
    SELECT jsonb_build_object(
      'id', p.id,
      'periodo', p.periodo,
      'nombre', p.nombre,
      'estado', p.estado_periodo
    ) INTO v_periodo
    FROM public.tb_compensacion_periodo p
    WHERE p.id = p_id_periodo;

    IF v_periodo IS NULL THEN
      RAISE EXCEPTION 'El periodo no existe';
    END IF;
  END IF;

  SELECT
    COUNT(*) FILTER (WHERE h.nivel = 'ERROR'),
    COUNT(*) FILTER (WHERE h.nivel = 'ADVERTENCIA'),
    COALESCE(
      jsonb_agg(to_jsonb(h) ORDER BY h.nivel, h.codigo, h.id_referencia),
      '[]'::jsonb
    )
  INTO v_errores, v_advertencias, v_hallazgos
  FROM public.f_private_compensacion_validacion_hallazgos(
    p_id_periodo,
    p_incluir_advertencias
  ) h;

  RETURN jsonb_build_object(
    'resultado', CASE
      WHEN v_errores > 0 THEN 'BLOQUEADO'
      WHEN v_advertencias > 0 THEN 'CON_ADVERTENCIAS'
      ELSE 'APROBADO'
    END,
    'fecha_validacion', now(),
    'periodo', v_periodo,
    'resumen', jsonb_build_object(
      'errores', v_errores,
      'advertencias', v_advertencias,
      'hallazgos', v_errores + v_advertencias
    ),
    'hallazgos', v_hallazgos
  );
END;
$function$
