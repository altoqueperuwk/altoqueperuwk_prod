CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_descargo(p_id bigint, p_comentario text, p_evidencia jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id_actor bigint;
  v_id_colaborador_actor bigint;
  v_paso integer;
BEGIN
  IF NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'El comentario del descargo es obligatorio';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia del descargo debe ser un arreglo JSON';
  END IF;

  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol IN(2,6) AND NOT coalesce(flag_super_admin,false)) THEN
    v_contexto:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
    IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=6) THEN
      PERFORM public.f_private_compensacion_marketing_perfil((v_contexto->>'id_colaborador')::bigint);
    ELSE PERFORM public.f_private_compensacion_pagos_perfil((v_contexto->>'id_colaborador')::bigint); END IF;
  ELSE v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR'); END IF;
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;

  SELECT * INTO v_evento
  FROM public.tb_compensacion_evento
  WHERE id = p_id
  FOR UPDATE;

  IF v_evento.id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_tipo t
    WHERE t.id = v_evento.id_tipo_evento
      AND t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
  ) THEN
    RAISE EXCEPTION 'La incidencia no existe';
  END IF;

  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se puede responder una incidencia pendiente';
  END IF;

  IF v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo el colaborador responsable puede presentar su descargo';
  END IF;

  v_penalidad := public.f_private_compensacion_incidencia_penalidad_registrada(p_id);

  IF NOT v_penalidad.requiere_respuesta THEN
    RAISE EXCEPTION 'Este tipo de penalidad no requiere descargo';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_revision
    WHERE id_evento = p_id
      AND etapa = 'DESCARGO'
      AND numero_paso > COALESCE((
        SELECT MAX(enviado.numero_paso)
        FROM public.tb_compensacion_evento_revision enviado
        WHERE enviado.id_evento = p_id
          AND enviado.decision = 'ENVIADO'
      ), 0)
  ) THEN
    RAISE EXCEPTION 'La incidencia ya tiene un descargo para el envio vigente';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'DESCARGO', 'OBSERVADO', TRIM(p_comentario),
    v_id_actor, jsonb_build_object(
      'tipo', 'DESCARGO_RESPONSABLE',
      'evidencia', p_evidencia,
      'id_colaborador_responsable', v_evento.id_colaborador_responsable
    )
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'PENDIENTE',
    'mensaje', 'Descargo registrado para revision de la sede'
  );
END;
$function$
