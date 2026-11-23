CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_anular(p_id bigint, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_id_actor bigint;
  v_alcance character varying;
  v_id_sucursal_alcance bigint;
  v_id_colaborador_actor bigint;
  v_paso integer;
BEGIN
  IF NULLIF(TRIM(p_motivo), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo de anulacion';
  END IF;

  v_contexto := public.f_private_compensacion_incidencia_validar_alcance(
    p_id, 'EDITAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;

  IF v_evento.estado_evento NOT IN ('BORRADOR', 'PENDIENTE', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La incidencia valorizada o anulada no puede modificarse';
  END IF;

  IF v_alcance = 'PROPIO'
     AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_beneficiario THEN
    RAISE EXCEPTION 'Solo el reportante puede anular la incidencia';
  END IF;

  IF v_alcance = 'SEDE'
     AND v_id_sucursal_alcance IS DISTINCT FROM v_evento.id_sucursal_origen THEN
    RAISE EXCEPTION 'Solo la sede reportante puede anular la incidencia';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'ANULACION', 'ANULADO', TRIM(p_motivo),
    v_id_actor, jsonb_build_object('estado_anterior', v_evento.estado_evento)
  );

  UPDATE public.tb_compensacion_evento
  SET estado_evento = 'ANULADO', fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'ANULADO',
    'mensaje', 'Incidencia anulada con trazabilidad'
  );
END;
$function$
