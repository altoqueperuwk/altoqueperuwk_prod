CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_enviar(p_id bigint, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_id_actor bigint;
  v_paso integer;
BEGIN
  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id, 'REGISTRAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;

  IF v_evento.estado_evento <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden enviar eventos en borrador';
  END IF;

  IF v_tipo.requiere_beneficiario AND v_evento.id_colaborador_beneficiario IS NULL THEN
    RAISE EXCEPTION 'Falta el colaborador beneficiario';
  END IF;

  IF v_tipo.requiere_responsable AND v_evento.id_colaborador_responsable IS NULL THEN
    RAISE EXCEPTION 'Falta el colaborador responsable';
  END IF;

  IF v_tipo.requiere_cliente AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND tipo_referencia = 'CLIENTE'
      AND (id_cliente IS NOT NULL OR (
        v_tipo.codigo IN ('LLAMADA_CONTACTO', 'SEGURIDAD_TARJETA')
        AND identificador_externo ~ '^[0-9]{8}$'
        AND length(btrim(COALESCE(datos_snapshot->>'nombre',''))) > 0
      ))
  ) THEN
    RAISE EXCEPTION 'El evento requiere una referencia de cliente';
  END IF;

  -- En REFERIDO la operacion aun no existe necesariamente al registrar; el
  -- resolver especializado la exige y la vincula antes de aprobar.
  IF v_tipo.requiere_operacion
     AND v_tipo.categoria <> 'REFERIDO'
     AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND id_operacion IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'El evento requiere una referencia de operacion';
  END IF;

  PERFORM public.f_private_compensacion_tiktok_validar(p_id);

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_concepto c
    WHERE c.id = v_tipo.id_concepto
      AND c.requiere_evidencia
      AND v_tipo.codigo <> 'PROPUESTA_INNOVACION'
      AND jsonb_array_length(v_evento.evidencia) = 0
  ) THEN
    RAISE EXCEPTION 'El concepto requiere evidencia antes de enviar';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision
  WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REGISTRO', 'ENVIADO', NULLIF(TRIM(p_comentario), ''),
    v_id_actor, jsonb_build_object('estado_anterior', 'BORRADOR')
  );

  UPDATE public.tb_compensacion_evento
  SET estado_evento = 'PENDIENTE',
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'PENDIENTE',
    'mensaje', 'Evento enviado a revision'
  );
END;
$function$
