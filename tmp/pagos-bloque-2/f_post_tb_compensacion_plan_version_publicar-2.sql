CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_plan_version_publicar(p_id bigint, p_observacion text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_actual public.tb_compensacion_plan_version%ROWTYPE;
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
    RAISE EXCEPTION 'Solo se puede publicar una version en borrador';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_regla r
    JOIN public.tb_estado e ON e.id = r.id_estado
    WHERE r.id_plan_version = p_id
      AND UPPER(e.nombre) = 'ACTIVO'
  ) THEN
    RAISE EXCEPTION 'La version debe contener al menos una regla activa';
  END IF;

  -- Serializa publicaciones del mismo plan. Sin este bloqueo, dos borradores
  -- concurrentes podrian superar la validacion de solapamiento a la vez.
  PERFORM 1
  FROM public.tb_compensacion_plan
  WHERE id = v_actual.id_plan
  FOR UPDATE;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_plan_version otra
    WHERE otra.id_plan = v_actual.id_plan
      AND otra.id <> v_actual.id
      AND otra.estado_version = 'PUBLICADA'
      AND daterange(
        otra.fecha_inicio,
        COALESCE(otra.fecha_fin, 'infinity'::date),
        '[]'
      ) && daterange(
        v_actual.fecha_inicio,
        COALESCE(v_actual.fecha_fin, 'infinity'::date),
        '[]'
      )
  ) THEN
    RAISE EXCEPTION 'La vigencia se superpone con otra version publicada del plan';
  END IF;

  UPDATE public.tb_compensacion_plan_version
  SET estado_version = 'PUBLICADA',
      observacion = COALESCE(NULLIF(TRIM(p_observacion), ''), observacion),
      fecha_publicacion = now(),
      id_usuario_publica = v_id_actor,
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT jsonb_build_object(
      'id', pv.id,
      'id_plan', pv.id_plan,
      'numero_version', pv.numero_version,
      'estado_version', pv.estado_version,
      'fecha_inicio', pv.fecha_inicio,
      'fecha_fin', pv.fecha_fin,
      'fecha_publicacion', pv.fecha_publicacion,
      'mensaje', 'Version publicada correctamente'
    )
    FROM public.tb_compensacion_plan_version pv
    WHERE pv.id = p_id
  );
END;
$function$
