CREATE OR REPLACE FUNCTION public.f_private_compensacion_jornada_fecha(p_id_jornada bigint, p_fecha date)
 RETURNS tb_compensacion_jornada
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_snapshot jsonb; v_horario public.tb_compensacion_jornada%ROWTYPE;
BEGIN
  SELECT hv.horario_snapshot INTO v_snapshot FROM public.tb_compensacion_jornada_vigencia hv
  WHERE hv.id_jornada = p_id_jornada AND hv.fecha_desde <= p_fecha
  ORDER BY hv.fecha_desde DESC, hv.id DESC LIMIT 1;
  IF v_snapshot IS NOT NULL THEN
    SELECT * INTO v_horario FROM jsonb_populate_record(NULL::public.tb_compensacion_jornada, v_snapshot);
  ELSE
    SELECT * INTO v_horario FROM public.tb_compensacion_jornada WHERE id = p_id_jornada;
  END IF;
  RETURN v_horario;
END;
$function$
