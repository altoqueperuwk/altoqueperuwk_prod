CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_liquidacion_reabrir_revision(p_id_liquidacion bigint, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_motivo text := NULLIF(TRIM(p_motivo), '');
  v_numero_paso integer;
  v_id_aprobacion bigint;
BEGIN
  IF v_motivo IS NULL THEN
    RAISE EXCEPTION 'El motivo para reabrir la revision es obligatorio';
  END IF;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion;

  IF v_liquidacion.id IS NULL THEN
    RAISE EXCEPTION 'La liquidacion no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo
  FOR UPDATE;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion
  FOR UPDATE;

  IF v_periodo.estado_periodo NOT IN ('EN_REVISION', 'OBSERVADO', 'REABIERTO') THEN
    RAISE EXCEPTION 'El periodo no permite reabrir la revision';
  END IF;

  IF v_liquidacion.estado_liquidacion <> 'APROBADA' THEN
    RAISE EXCEPTION 'Solo una liquidacion aprobada puede volver a revision';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_pago
    WHERE id_liquidacion = p_id_liquidacion
  ) THEN
    RAISE EXCEPTION
      'Una liquidacion con movimientos de pago debe corregirse mediante ajuste posterior';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador, 'APROBAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_id_actor = v_liquidacion.id_usuario_calcula THEN
    RAISE EXCEPTION 'Quien calculo la liquidacion no puede reabrir su revision';
  END IF;

  SELECT COALESCE(MAX(a.numero_paso), 0) + 1
  INTO v_numero_paso
  FROM public.tb_compensacion_aprobacion a
  WHERE a.id_liquidacion = p_id_liquidacion;

  INSERT INTO public.tb_compensacion_aprobacion (
    alcance, id_liquidacion, numero_paso, etapa, decision, comentario,
    id_usuario_aprueba, datos_decision
  ) VALUES (
    'LIQUIDACION', p_id_liquidacion, v_numero_paso,
    'REAPERTURA_REVISION', 'OBSERVADO', v_motivo, v_id_actor,
    jsonb_build_object(
      'estado_anterior', v_liquidacion.estado_liquidacion,
      'numero_calculo', v_liquidacion.numero_calculo,
      'fecha_aprobacion_anterior', v_liquidacion.fecha_aprobacion
    )
  ) RETURNING id INTO v_id_aprobacion;

  UPDATE public.tb_compensacion_liquidacion
  SET estado_liquidacion = 'OBSERVADA',
      observacion = v_motivo,
      fecha_aprobacion = NULL,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id_liquidacion;

  UPDATE public.tb_compensacion_periodo
  SET estado_periodo = 'OBSERVADO',
      fecha_aprobacion = NULL,
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = v_periodo.id;

  RETURN jsonb_build_object(
    'id_liquidacion', p_id_liquidacion,
    'id_aprobacion', v_id_aprobacion,
    'numero_paso', v_numero_paso,
    'estado_liquidacion', 'OBSERVADA',
    'estado_periodo', 'OBSERVADO',
    'mensaje', 'La liquidacion volvio a revision y puede recalcularse'
  );
END;
$function$
