CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido_anular(p_id bigint, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_referido public.tb_compensacion_referido%ROWTYPE;
  v_resultado jsonb;
BEGIN
  SELECT * INTO v_referido
  FROM public.tb_compensacion_referido
  WHERE id = p_id
  FOR UPDATE;

  IF v_referido.id IS NULL THEN
    RAISE EXCEPTION 'El referido no existe';
  END IF;

  PERFORM public.f_private_compensacion_evento_validar_alcance(
    v_referido.id_evento, 'EDITAR', false
  );

  IF v_referido.estado_referido NOT IN ('PENDIENTE', 'RECHAZADO') THEN
    RAISE EXCEPTION 'El referido validado o anulado no puede anularse por este flujo';
  END IF;

  v_resultado := public.f_post_tb_compensacion_evento_anular(
    v_referido.id_evento,
    p_motivo
  );

  UPDATE public.tb_compensacion_referido
  SET estado_referido = 'ANULADO',
      observacion = TRIM(p_motivo),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN v_resultado || jsonb_build_object('id_referido', p_id);
END;
$function$
