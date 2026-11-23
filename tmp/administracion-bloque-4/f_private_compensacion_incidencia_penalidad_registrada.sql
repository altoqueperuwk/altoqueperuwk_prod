CREATE OR REPLACE FUNCTION public.f_private_compensacion_incidencia_penalidad_registrada(p_id_evento bigint)
 RETURNS tb_compensacion_penalidad_tipo
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_evento public.tb_compensacion_evento%ROWTYPE;
  v_base public.tb_compensacion_penalidad_tipo%ROWTYPE; v_datos jsonb;
BEGIN
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id_evento;
  SELECT * INTO v_base FROM public.tb_compensacion_penalidad_tipo WHERE id = v_evento.id_penalidad_tipo;
  v_datos := v_evento.datos->'penalidad_tipo_snapshot';
  IF jsonb_typeof(v_datos) = 'object' THEN
    IF (v_datos->>'id')::bigint IS DISTINCT FROM v_evento.id_penalidad_tipo THEN
      RAISE EXCEPTION 'La penalidad registrada no corresponde a esta incidencia';
    END IF;
    SELECT * INTO v_base FROM jsonb_populate_record(NULL::public.tb_compensacion_penalidad_tipo,
      to_jsonb(v_base) || v_datos);
  END IF;
  IF v_base.id IS NULL THEN RAISE EXCEPTION 'La penalidad registrada no esta disponible'; END IF;
  RETURN v_base;
END;
$function$
