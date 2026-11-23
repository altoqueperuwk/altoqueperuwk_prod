CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_observar(p_id bigint, p_comentario text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_estado character varying;
  v_paso integer;
BEGIN
  IF NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar la observacion';
  END IF;

  v_contexto := public.f_private_compensacion_incidencia_validar_alcance(
    p_id, 'REVISAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  SELECT estado_evento INTO v_estado FROM public.tb_compensacion_evento WHERE id = p_id;

  IF v_estado <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden observar incidencias pendientes';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'DECISION_SEDE', 'OBSERVADO', TRIM(p_comentario),
    v_id_actor, jsonb_build_object('estado_nuevo', 'BORRADOR')
  );

  UPDATE public.tb_compensacion_evento
  SET estado_evento = 'BORRADOR', fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'BORRADOR',
    'mensaje', 'Incidencia devuelta con observaciones'
  );
END;
$function$
