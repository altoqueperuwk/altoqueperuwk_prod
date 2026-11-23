CREATE OR REPLACE FUNCTION public.f_private_compensacion_validar_periodo(p_id_periodo bigint, p_recurso character varying, p_accion character varying, p_estados_permitidos character varying[] DEFAULT NULL::character varying[], p_bloquear boolean DEFAULT false, p_requiere_global boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    p_recurso,
    p_accion
  );

  IF COALESCE(p_requiere_global, false)
     AND (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'Esta operacion sobre el periodo requiere alcance GLOBAL';
  END IF;

  IF COALESCE(p_bloquear, false) THEN
    SELECT * INTO v_periodo
    FROM public.tb_compensacion_periodo
    WHERE id = p_id_periodo
    FOR UPDATE;
  ELSE
    SELECT * INTO v_periodo
    FROM public.tb_compensacion_periodo
    WHERE id = p_id_periodo;
  END IF;

  IF v_periodo.id IS NULL THEN
    RAISE EXCEPTION 'El periodo de compensaciones no existe';
  END IF;

  IF p_estados_permitidos IS NOT NULL
     AND NOT v_periodo.estado_periodo = ANY(p_estados_permitidos) THEN
    RAISE EXCEPTION
      'El periodo se encuentra en estado %; estados permitidos: %',
      v_periodo.estado_periodo,
      array_to_string(p_estados_permitidos, ', ');
  END IF;

  RETURN jsonb_build_object(
    'id_usuario', (v_contexto ->> 'id_usuario')::bigint,
    'es_super_admin', (v_contexto ->> 'es_super_admin')::boolean,
    'alcance', v_contexto ->> 'alcance',
    'id_periodo', v_periodo.id,
    'periodo', v_periodo.periodo,
    'fecha_inicio', v_periodo.fecha_inicio,
    'fecha_fin', v_periodo.fecha_fin,
    'estado_periodo', v_periodo.estado_periodo,
    'numero_calculo', v_periodo.numero_calculo,
    'zona_horaria', v_periodo.zona_horaria
  );
END;
$function$
