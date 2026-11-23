CREATE OR REPLACE FUNCTION public.f_private_compensacion_reglas_fecha(p_id_plan bigint, p_fecha date)
 RETURNS SETOF tb_compensacion_regla
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_snapshot jsonb; v_version bigint;
BEGIN
  SELECT ce.reglas_snapshot INTO v_snapshot
  FROM public.tb_compensacion_configuracion_efectiva ce
  WHERE ce.id_plan = p_id_plan AND ce.fecha_desde <= p_fecha
  ORDER BY ce.fecha_desde DESC, ce.id DESC LIMIT 1;
  IF FOUND THEN
    RETURN QUERY SELECT * FROM jsonb_populate_recordset(NULL::public.tb_compensacion_regla, v_snapshot);
    RETURN;
  END IF;
  SELECT pv.id INTO v_version FROM public.tb_compensacion_plan_version pv
  WHERE pv.id_plan = p_id_plan AND pv.estado_version = 'PUBLICADA'
    AND pv.fecha_inicio <= p_fecha AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= p_fecha)
  ORDER BY pv.numero_version DESC LIMIT 1;
  RETURN QUERY SELECT r.* FROM public.tb_compensacion_regla r WHERE r.id_plan_version = v_version;
END;
$function$
