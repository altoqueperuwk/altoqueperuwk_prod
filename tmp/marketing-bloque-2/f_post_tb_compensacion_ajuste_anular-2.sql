CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_ajuste_anular(p_id_ajuste bigint, p_motivo text)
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
  v_motivo text := NULLIF(TRIM(p_motivo), '');
BEGIN
  IF v_motivo IS NULL THEN
    RAISE EXCEPTION 'El motivo de anulacion es obligatorio';
  END IF;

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
    RAISE EXCEPTION 'El periodo destino no permite anular ajustes';
  END IF;

  IF v_ajuste.estado_ajuste <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo un ajuste pendiente puede anularse';
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_ajuste.id_colaborador, 'REGISTRAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_id_actor <> v_ajuste.id_usuario_solicita
     AND (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'Solo el solicitante o un acceso global puede anular el ajuste';
  END IF;

  UPDATE public.tb_compensacion_ajuste
  SET estado_ajuste = 'ANULADO',
      evidencia = CASE jsonb_typeof(evidencia)
        WHEN 'array' THEN evidencia || jsonb_build_array(jsonb_build_object(
          'tipo', 'ANULACION',
          'motivo', v_motivo,
          'id_usuario', v_id_actor,
          'fecha', now()
        ))
        ELSE jsonb_set(evidencia, '{anulacion}', jsonb_build_object(
          'motivo', v_motivo,
          'id_usuario', v_id_actor,
          'fecha', now()
        ), true)
      END,
      fecha_actualizacion = now()
  WHERE id = p_id_ajuste;

  RETURN jsonb_build_object(
    'id', p_id_ajuste,
    'estado_ajuste', 'ANULADO',
    'mensaje', 'Ajuste anulado'
  );
END;
$function$
