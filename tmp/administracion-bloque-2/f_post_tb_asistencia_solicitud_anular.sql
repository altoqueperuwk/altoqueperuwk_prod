CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_solicitud_anular(p_id bigint, p_motivo_anulacion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_solicitud public.tb_asistencia_solicitud%ROWTYPE;
  v_jornada public.tb_asistencia_jornada%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
BEGIN
  SELECT * INTO v_solicitud
  FROM public.tb_asistencia_solicitud
  WHERE id = p_id
  FOR UPDATE;

  IF v_solicitud.id IS NULL THEN
    RAISE EXCEPTION 'La solicitud de asistencia no existe';
  END IF;

  IF v_solicitud.estado_solicitud <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo una solicitud pendiente puede anularse';
  END IF;

  IF NULLIF(TRIM(p_motivo_anulacion), '') IS NULL THEN
    RAISE EXCEPTION 'El motivo de anulacion es obligatorio';
  END IF;

  SELECT * INTO v_jornada
  FROM public.tb_asistencia_jornada
  WHERE id = v_solicitud.id_jornada;

  v_contexto := public.f_private_asistencia_validar_colaborador(
    v_solicitud.id_colaborador,
    'EDITAR',
    v_jornada.fecha
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_solicitud.id_usuario_solicita <> v_id_actor
     AND (v_contexto ->> 'alcance') = 'PROPIO' THEN
    RAISE EXCEPTION 'Solo puede anular sus propias solicitudes';
  END IF;

  UPDATE public.tb_asistencia_solicitud
  SET estado_solicitud = 'ANULADA',
      id_usuario_resuelve = v_id_actor,
      fecha_resolucion = now(),
      motivo_resolucion = TRIM(p_motivo_anulacion),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_solicitud', 'ANULADA',
    'mensaje', 'Solicitud anulada correctamente'
  );
END;
$function$
