CREATE OR REPLACE FUNCTION public.f_private_compensacion_penalidades_fecha(p_id_plan bigint, p_fecha date)
 RETURNS SETOF tb_compensacion_penalidad_tipo
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_snapshot jsonb; v_version bigint;
BEGIN
  SELECT ce.penalidades_snapshot INTO v_snapshot
  FROM public.tb_compensacion_configuracion_efectiva ce
  WHERE ce.id_plan = p_id_plan AND ce.fecha_desde <= p_fecha
  ORDER BY ce.fecha_desde DESC, ce.id DESC LIMIT 1;
  IF v_snapshot IS NOT NULL THEN
    RETURN QUERY SELECT * FROM jsonb_populate_recordset(NULL::public.tb_compensacion_penalidad_tipo, v_snapshot);
    RETURN;
  END IF;
  -- No inventar tarifas de penalidades para guardados antiguos sin captura.
  SELECT pv.id INTO v_version FROM public.tb_compensacion_plan_version pv
  WHERE pv.id_plan = p_id_plan AND pv.estado_version = 'PUBLICADA'
    AND pv.fecha_inicio <= p_fecha AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= p_fecha)
  ORDER BY pv.numero_version DESC LIMIT 1;
  RETURN QUERY SELECT pt.* FROM public.tb_compensacion_penalidad_tipo pt WHERE pt.id_plan_version = v_version;
END;
$function$
