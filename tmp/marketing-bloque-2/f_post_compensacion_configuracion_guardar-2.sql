CREATE OR REPLACE FUNCTION public.f_post_compensacion_configuracion_guardar(p_id_plan_version bigint, p_cambios jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_contexto jsonb; v_plan bigint; v_resultado jsonb; v_reglas jsonb;
  v_penalidades jsonb;
  v_desde date := (statement_timestamp() AT TIME ZONE 'America/Lima')::date;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('CONFIGURACION', 'CONFIGURAR');
  SELECT p.id INTO v_plan FROM public.tb_compensacion_plan p
  JOIN public.tb_compensacion_plan_version pv ON pv.id_plan = p.id
  WHERE pv.id = p_id_plan_version AND p.codigo = 'PLAN_COMPENSACIONES_GENERAL'
  FOR UPDATE OF p;
  IF v_plan IS NULL THEN RAISE EXCEPTION 'Configuracion no disponible'; END IF;
  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_periodo pe
    WHERE v_desde BETWEEN pe.fecha_inicio AND pe.fecha_fin
      AND pe.estado_periodo IN ('APROBADO', 'CERRADO')
  ) THEN RAISE EXCEPTION 'El periodo de aplicacion ya esta aprobado o cerrado'; END IF;
  v_resultado := public.f_post_compensacion_parametros_guardar(p_id_plan_version, p_cambios);
  SELECT COALESCE(jsonb_agg(to_jsonb(r) ORDER BY r.id), '[]'::jsonb) INTO v_reglas
  FROM public.tb_compensacion_regla r WHERE r.id_plan_version = p_id_plan_version;
  SELECT COALESCE(jsonb_agg(to_jsonb(pt) ORDER BY pt.id), '[]'::jsonb) INTO v_penalidades
  FROM public.tb_compensacion_penalidad_tipo pt WHERE pt.id_plan_version = p_id_plan_version;
  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_regla r JOIN public.tb_estado e ON e.id = r.id_estado
    WHERE r.id_plan_version = p_id_plan_version AND UPPER(e.nombre) = 'ACTIVO'
  ) THEN RAISE EXCEPTION 'Agrega tarifas antes de guardar la configuracion'; END IF;
  SELECT ce.id INTO v_id FROM public.tb_compensacion_configuracion_efectiva ce
  WHERE ce.id_plan = v_plan AND ce.fecha_desde = v_desde AND ce.reglas_snapshot = v_reglas
    AND ce.penalidades_snapshot = v_penalidades
  ORDER BY ce.id DESC LIMIT 1;
  IF v_id IS NULL OR EXISTS (
    SELECT 1 FROM public.tb_compensacion_configuracion_efectiva ce
    WHERE ce.id_plan = v_plan AND ce.fecha_desde = v_desde AND ce.id > v_id
  ) THEN
    INSERT INTO public.tb_compensacion_configuracion_efectiva
      (id_plan, id_plan_version_origen, fecha_desde, reglas_snapshot, penalidades_snapshot, id_usuario)
    VALUES (v_plan, p_id_plan_version, v_desde, v_reglas, v_penalidades, (v_contexto->>'id_usuario')::bigint)
    RETURNING id INTO v_id;
  END IF;
  RETURN v_resultado || jsonb_build_object('tarifas_desde', v_desde, 'id_guardado', v_id,
    'horarios_desde', CASE WHEN EXISTS (
      SELECT 1 FROM jsonb_array_elements(p_cambios) x
      WHERE x->>'tipo' IN ('ENTRADA','SALIDA','TOLERANCIA','REFRIGERIO')
    ) THEN v_desde ELSE NULL END);
END;
$function$
