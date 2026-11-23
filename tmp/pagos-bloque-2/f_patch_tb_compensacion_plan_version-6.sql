CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_plan_version(p_id bigint, p_nombre character varying DEFAULT NULL::character varying, p_fecha_inicio date DEFAULT NULL::date, p_fecha_fin date DEFAULT NULL::date, p_limpiar_fecha_fin boolean DEFAULT false, p_observacion text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_actual public.tb_compensacion_plan_version%ROWTYPE;
  v_fecha_inicio date;
  v_fecha_fin date;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_actual
  FROM public.tb_compensacion_plan_version
  WHERE id = p_id
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'La version del plan no existe';
  END IF;

  IF v_actual.estado_version <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se puede editar una version en borrador';
  END IF;

  v_fecha_inicio := COALESCE(p_fecha_inicio, v_actual.fecha_inicio);
  v_fecha_fin := CASE
    WHEN COALESCE(p_limpiar_fecha_fin, false) THEN NULL
    ELSE COALESCE(p_fecha_fin, v_actual.fecha_fin)
  END;

  IF v_fecha_fin IS NOT NULL AND v_fecha_fin < v_fecha_inicio THEN
    RAISE EXCEPTION 'La fecha fin no puede ser anterior a la fecha de inicio';
  END IF;

  UPDATE public.tb_compensacion_plan_version
  SET nombre = CASE
        WHEN p_nombre IS NULL THEN nombre
        ELSE NULLIF(TRIM(p_nombre), '')
      END,
      fecha_inicio = v_fecha_inicio,
      fecha_fin = v_fecha_fin,
      observacion = CASE
        WHEN p_observacion IS NULL THEN observacion
        ELSE NULLIF(TRIM(p_observacion), '')
      END,
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(pv)
    FROM public.tb_compensacion_plan_version pv
    WHERE pv.id = p_id
  );
END;
$function$
