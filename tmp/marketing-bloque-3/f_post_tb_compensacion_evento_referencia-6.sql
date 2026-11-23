CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_referencia(p_id_evento bigint, p_tipo_referencia character varying, p_id_cliente bigint DEFAULT NULL::bigint, p_id_operacion bigint DEFAULT NULL::bigint, p_identificador_externo character varying DEFAULT NULL::character varying, p_datos_snapshot jsonb DEFAULT '{}'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_estado character varying;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id_evento, 'EDITAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT estado_evento INTO v_estado
  FROM public.tb_compensacion_evento
  WHERE id = p_id_evento;

  IF v_estado <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden agregar referencias a eventos en borrador';
  END IF;

  IF p_id_cliente IS NULL
     AND p_id_operacion IS NULL
     AND NULLIF(TRIM(p_identificador_externo), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar un cliente, operacion o identificador externo';
  END IF;

  IF p_datos_snapshot IS NULL OR jsonb_typeof(p_datos_snapshot) <> 'object' THEN
    RAISE EXCEPTION 'El snapshot debe enviarse como un objeto JSON';
  END IF;

  INSERT INTO public.tb_compensacion_evento_referencia (
    id_evento, tipo_referencia, id_cliente, id_operacion,
    identificador_externo, datos_snapshot, id_usuario
  ) VALUES (
    p_id_evento, UPPER(TRIM(p_tipo_referencia)), p_id_cliente, p_id_operacion,
    NULLIF(TRIM(p_identificador_externo), ''), p_datos_snapshot, v_id_actor
  ) RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(r)
    FROM public.tb_compensacion_evento_referencia r
    WHERE r.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'La referencia ya esta vinculada al evento';
END;
$function$
