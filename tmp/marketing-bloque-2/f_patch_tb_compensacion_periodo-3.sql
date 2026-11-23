CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_periodo(p_id bigint, p_nombre character varying DEFAULT NULL::character varying, p_zona_horaria character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_zona_horaria character varying;
BEGIN
  v_contexto := public.f_private_compensacion_validar_periodo(
    p_id,
    'LIQUIDACIONES',
    'EDITAR',
    ARRAY['ABIERTO']::character varying[],
    true,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF p_nombre IS NOT NULL AND NULLIF(TRIM(p_nombre), '') IS NULL THEN
    RAISE EXCEPTION 'El nombre del periodo no puede estar vacio';
  END IF;

  v_zona_horaria := NULLIF(TRIM(p_zona_horaria), '');

  IF p_zona_horaria IS NOT NULL AND v_zona_horaria IS NULL THEN
    RAISE EXCEPTION 'La zona horaria no puede estar vacia';
  END IF;

  IF v_zona_horaria IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM pg_timezone_names
    WHERE name = v_zona_horaria
  ) THEN
    RAISE EXCEPTION 'La zona horaria indicada no existe: %', v_zona_horaria;
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_liquidacion
    WHERE id_periodo = p_id
  ) THEN
    RAISE EXCEPTION 'No se puede editar un periodo que ya tiene liquidaciones';
  END IF;

  UPDATE public.tb_compensacion_periodo
  SET nombre = CASE
        WHEN p_nombre IS NULL THEN nombre
        ELSE TRIM(p_nombre)
      END,
      zona_horaria = COALESCE(v_zona_horaria, zona_horaria),
      id_usuario_actualiza = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(pe)
    FROM public.tb_compensacion_periodo pe
    WHERE pe.id = p_id
  );
END;
$function$
