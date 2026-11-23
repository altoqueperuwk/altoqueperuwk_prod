CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_liquidacion_aprobacion(p_id_liquidacion bigint)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
BEGIN
  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion;

  IF v_liquidacion.id IS NULL THEN
    RAISE EXCEPTION 'La liquidacion no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo;

  PERFORM public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador, 'CONSULTAR', v_periodo.fecha_fin
  );

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', a.id,
    'numero_paso', a.numero_paso,
    'etapa', a.etapa,
    'decision', a.decision,
    'comentario', a.comentario,
    'id_usuario_aprueba', a.id_usuario_aprueba,
    'usuario_aprueba', u.nombre,
    'fecha_aprobacion', a.fecha_aprobacion,
    'datos_decision', a.datos_decision
  )
  FROM public.tb_compensacion_aprobacion a
  JOIN public.tb_usuario u ON u.id = a.id_usuario_aprueba
  WHERE a.id_liquidacion = p_id_liquidacion
  ORDER BY a.numero_paso, a.fecha_aprobacion, a.id;
END;
$function$
