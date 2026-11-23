CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_plan_version(p_id_plan bigint, p_fecha_inicio date, p_fecha_fin date DEFAULT NULL::date, p_nombre character varying DEFAULT NULL::character varying, p_observacion text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_numero_version integer;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF p_fecha_inicio IS NULL THEN
    RAISE EXCEPTION 'La fecha de inicio es obligatoria';
  END IF;

  IF p_fecha_fin IS NOT NULL AND p_fecha_fin < p_fecha_inicio THEN
    RAISE EXCEPTION 'La fecha fin no puede ser anterior a la fecha de inicio';
  END IF;

  PERFORM 1
  FROM public.tb_compensacion_plan
  WHERE id = p_id_plan
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'El plan no existe';
  END IF;

  SELECT COALESCE(MAX(numero_version), 0) + 1
  INTO v_numero_version
  FROM public.tb_compensacion_plan_version
  WHERE id_plan = p_id_plan;

  INSERT INTO public.tb_compensacion_plan_version (
    id_plan,
    numero_version,
    nombre,
    fecha_inicio,
    fecha_fin,
    estado_version,
    observacion,
    id_usuario
  ) VALUES (
    p_id_plan,
    v_numero_version,
    NULLIF(TRIM(p_nombre), ''),
    p_fecha_inicio,
    p_fecha_fin,
    'BORRADOR',
    NULLIF(TRIM(p_observacion), ''),
    v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(pv)
    FROM public.tb_compensacion_plan_version pv
    WHERE pv.id = v_id
  );
END;
$function$
