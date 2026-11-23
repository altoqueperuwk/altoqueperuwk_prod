CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_carga_confirmar(p_id_carga bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_carga public.tb_asistencia_carga%ROWTYPE;
  v_resultado jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'REVISAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La confirmacion del archivo general requiere alcance GLOBAL';
  END IF;

  SELECT * INTO v_carga
  FROM public.tb_asistencia_carga
  WHERE id = p_id_carga
  FOR UPDATE;

  IF v_carga.id IS NULL THEN
    RAISE EXCEPTION 'La carga de asistencia no existe';
  END IF;

  IF v_carga.estado_carga = 'CONFIRMADA' THEN
    RETURN jsonb_build_object(
      'id_carga', v_carga.id,
      'estado_carga', v_carga.estado_carga,
      'confirmada', false,
      'mensaje', 'La carga ya se encontraba confirmada'
    );
  END IF;

  IF v_carga.estado_carga <> 'VALIDADA' THEN
    RAISE EXCEPTION 'Solo una carga validada puede confirmarse';
  END IF;

  IF v_carga.total_validas = 0 THEN
    RAISE EXCEPTION 'La carga no contiene marcaciones validas para confirmar';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo = 'CERRADO'
      AND daterange(pe.fecha_inicio, pe.fecha_fin, '[]')
          && daterange(v_carga.fecha_desde, v_carga.fecha_hasta, '[]')
  ) THEN
    RAISE EXCEPTION 'La carga alcanza un periodo cerrado';
  END IF;

  UPDATE public.tb_asistencia_carga
  SET estado_carga = 'CONFIRMADA',
      id_usuario_confirma = v_id_actor,
      fecha_confirmacion = now(),
      fecha_actualizacion = now()
  WHERE id = p_id_carga;

  v_resultado := public.f_private_asistencia_consolidar_carga(
    p_id_carga,
    v_id_actor
  );

  RETURN jsonb_build_object(
    'id_carga', p_id_carga,
    'estado_carga', 'CONFIRMADA',
    'confirmada', true,
    'total_validas', v_carga.total_validas,
    'total_invalidas', v_carga.total_invalidas,
    'total_duplicadas', v_carga.total_duplicadas,
    'consolidacion', v_resultado,
    'mensaje', 'Carga confirmada y jornadas consolidadas'
  );
END;
$function$
