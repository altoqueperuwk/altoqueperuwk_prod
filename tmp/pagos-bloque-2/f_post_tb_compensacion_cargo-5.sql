CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_cargo(p_codigo character varying, p_nombre character varying, p_descripcion text DEFAULT NULL::text, p_orden integer DEFAULT 0, p_id_estado bigint DEFAULT NULL::bigint)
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
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar el cargo';
  END IF;

  INSERT INTO public.tb_compensacion_cargo (
    codigo, nombre, descripcion, orden, id_estado, id_usuario
  ) VALUES (
    UPPER(TRIM(p_codigo)), TRIM(p_nombre), NULLIF(TRIM(p_descripcion), ''),
    COALESCE(p_orden, 0), v_id_estado, v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT jsonb_build_object(
      'id', c.id,
      'codigo', c.codigo,
      'nombre', c.nombre,
      'descripcion', c.descripcion,
      'orden', c.orden,
      'id_estado', c.id_estado,
      'fecha_registro', c.fecha_registro
    )
    FROM public.tb_compensacion_cargo c
    WHERE c.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe un cargo con ese codigo';
END;
$function$
