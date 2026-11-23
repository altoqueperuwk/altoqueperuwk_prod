CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_usuario_elegible(p_busqueda character varying DEFAULT NULL::character varying, p_id_colaborador bigint DEFAULT NULL::bigint)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_usuario_actor bigint;
  v_id_sucursal_alcance bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'COLABORADORES',
    CASE WHEN p_id_colaborador IS NULL THEN 'REGISTRAR' ELSE 'EDITAR' END
  );
  v_alcance := v_contexto ->> 'alcance';
  v_id_usuario_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  IF p_id_colaborador IS NOT NULL
     AND NOT EXISTS (
       SELECT 1
       FROM public.tb_compensacion_colaborador
       WHERE id = p_id_colaborador
     ) THEN
    RAISE EXCEPTION 'El colaborador indicado no existe';
  END IF;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', u.id,
    'username', u.username,
    'nombre', u.nombre,
    'email', u.email,
    'id_rol', u.id_rol,
    'rol_nombre', r.nombre,
    'id_sucursal', u.id_sucursal,
    'sucursal_nombre', s.nombre,
    'id_estado', u.id_estado,
    'estado_nombre', e.nombre,
    'id_colaborador', c.id
  )
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id = u.id_estado
  LEFT JOIN public.tb_rol r ON r.id = u.id_rol
  LEFT JOIN public.tb_sucursal s ON s.id = u.id_sucursal
  LEFT JOIN public.tb_compensacion_colaborador c ON c.id_usuario = u.id
  WHERE (c.id IS NULL OR c.id = p_id_colaborador)
    AND (
      v_alcance = 'GLOBAL'
      OR (v_alcance = 'SEDE' AND u.id_sucursal = v_id_sucursal_alcance)
      OR (v_alcance = 'PROPIO' AND u.id = v_id_usuario_actor)
    )
    AND (
      UPPER(BTRIM(e.nombre)) = 'ACTIVO'
      OR c.id = p_id_colaborador
    )
    AND (
      p_busqueda IS NULL
      OR u.nombre ILIKE '%' || BTRIM(p_busqueda) || '%'
      OR u.username ILIKE '%' || BTRIM(p_busqueda) || '%'
      OR u.email ILIKE '%' || BTRIM(p_busqueda) || '%'
    )
  ORDER BY u.nombre, u.id;
END;
$function$
