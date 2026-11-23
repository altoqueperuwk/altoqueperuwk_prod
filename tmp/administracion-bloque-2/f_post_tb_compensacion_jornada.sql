CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_jornada(p_codigo character varying, p_nombre character varying, p_modalidad character varying, p_hora_entrada time without time zone, p_hora_salida time without time zone, p_minutos_tolerancia integer DEFAULT 0, p_minutos_descanso integer DEFAULT 0, p_dias_semana smallint[] DEFAULT ARRAY[(1)::smallint, (2)::smallint, (3)::smallint, (4)::smallint, (5)::smallint], p_cruza_medianoche boolean DEFAULT false, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_id_estado bigint;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF NULLIF(TRIM(p_codigo), '') IS NULL OR NULLIF(TRIM(p_nombre), '') IS NULL THEN
    RAISE EXCEPTION 'Codigo y nombre son obligatorios';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (SELECT e.id FROM public.tb_estado e WHERE UPPER(e.nombre) = 'ACTIVO' ORDER BY e.id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar la jornada';
  END IF;

  INSERT INTO public.tb_compensacion_jornada (
    codigo, nombre, modalidad, hora_entrada, hora_salida,
    minutos_tolerancia, minutos_descanso, dias_semana, cruza_medianoche,
    id_estado, id_usuario
  ) VALUES (
    UPPER(TRIM(p_codigo)), TRIM(p_nombre),
    UPPER(TRIM(COALESCE(p_modalidad, 'TIEMPO_COMPLETO'))),
    p_hora_entrada, p_hora_salida, COALESCE(p_minutos_tolerancia, 0),
    COALESCE(p_minutos_descanso, 0),
    COALESCE(p_dias_semana, ARRAY[1, 2, 3, 4, 5]::smallint[]),
    COALESCE(p_cruza_medianoche, false), v_id_estado, v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(j)
    FROM public.tb_compensacion_jornada j
    WHERE j.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe una jornada con ese codigo';
END;
$function$
