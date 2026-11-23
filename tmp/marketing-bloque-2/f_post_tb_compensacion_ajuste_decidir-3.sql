CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_ajuste_decidir(p_id_ajuste bigint, p_decision character varying, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_ajuste public.tb_compensacion_ajuste%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_decision character varying(20) := UPPER(TRIM(COALESCE(p_decision, '')));
  v_comentario text := NULLIF(TRIM(p_comentario), '');
  v_estado character varying(20);
BEGIN
  SELECT * INTO v_ajuste
  FROM public.tb_compensacion_ajuste
  WHERE id = p_id_ajuste;

  IF v_ajuste.id IS NULL THEN
    RAISE EXCEPTION 'El ajuste no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_ajuste.id_periodo_destino
  FOR UPDATE;

  SELECT * INTO v_ajuste
  FROM public.tb_compensacion_ajuste
  WHERE id = p_id_ajuste
  FOR UPDATE;

  IF v_periodo.estado_periodo NOT IN (
    'ABIERTO', 'EN_CALCULO', 'EN_REVISION', 'OBSERVADO', 'REABIERTO'
  ) THEN
    RAISE EXCEPTION 'El periodo destino no admite decisiones de ajustes';
  END IF;

  IF v_ajuste.estado_ajuste <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo un ajuste pendiente puede decidirse';
  END IF;

  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  IF v_decision = 'RECHAZADO' AND v_comentario IS NULL THEN
    RAISE EXCEPTION 'El motivo de rechazo es obligatorio';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_ajuste.id_colaborador, 'APROBAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_id_actor = v_ajuste.id_usuario_solicita THEN
    RAISE EXCEPTION 'Quien solicito el ajuste no puede decidirlo';
  END IF;

  IF v_decision = 'APROBADO' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_liquidacion l
    WHERE l.id_periodo = v_ajuste.id_periodo_destino
      AND l.id_colaborador = v_ajuste.id_colaborador
      AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL', 'PAGADA')
  ) THEN
    RAISE EXCEPTION
      'La liquidacion destino ya esta aprobada; use un periodo posterior para el ajuste';
  END IF;

  v_estado := CASE v_decision
    WHEN 'APROBADO' THEN 'APROBADO'
    ELSE 'RECHAZADO'
  END;

  UPDATE public.tb_compensacion_ajuste
  SET estado_ajuste = v_estado,
      id_usuario_aprueba = v_id_actor,
      fecha_aprobacion = now(),
      evidencia = CASE jsonb_typeof(evidencia)
        WHEN 'array' THEN evidencia || jsonb_build_array(jsonb_build_object(
          'tipo', 'REVISION',
          'decision', v_decision,
          'comentario', v_comentario,
          'id_usuario', v_id_actor,
          'fecha', now()
        ))
        ELSE jsonb_set(evidencia, '{revision}', jsonb_build_object(
          'decision', v_decision,
          'comentario', v_comentario,
          'id_usuario', v_id_actor,
          'fecha', now()
        ), true)
      END,
      fecha_actualizacion = now()
  WHERE id = p_id_ajuste;

  IF v_estado = 'APROBADO' THEN
    UPDATE public.tb_compensacion_periodo
    SET estado_periodo = 'OBSERVADO',
        fecha_aprobacion = NULL,
        id_usuario_actualiza = v_id_actor,
        fecha_actualizacion = now()
    WHERE id = v_periodo.id;
  END IF;

  RETURN jsonb_build_object(
    'id', p_id_ajuste,
    'estado_ajuste', v_estado,
    'id_usuario_aprueba', v_id_actor,
    'mensaje', CASE v_estado
      WHEN 'APROBADO' THEN 'Ajuste aprobado; el periodo requiere recalculo'
      ELSE 'Ajuste rechazado'
    END
  );
END;
$function$
