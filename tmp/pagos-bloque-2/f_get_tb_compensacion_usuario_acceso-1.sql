CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_usuario_acceso(p_busqueda character varying DEFAULT NULL::character varying)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONSULTAR'
  );

  IF NOT COALESCE((v_contexto ->> 'es_super_admin')::boolean, false)
     AND v_contexto ->> 'alcance' <> 'GLOBAL' THEN
    RAISE EXCEPTION 'Solo un acceso global puede consultar usuarios para permisos';
  END IF;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', u.id,
    'nombre', u.nombre,
    'username', u.username,
    'rol_nombre', r.nombre,
    'id_sucursal', u.id_sucursal,
    'sucursal_nombre', s.nombre
  )
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id = u.id_estado
  LEFT JOIN public.tb_rol r ON r.id = u.id_rol
  LEFT JOIN public.tb_sucursal s ON s.id = u.id_sucursal
  WHERE UPPER(BTRIM(e.nombre)) = 'ACTIVO'
    AND (
      p_busqueda IS NULL
      OR u.nombre ILIKE '%' || BTRIM(p_busqueda) || '%'
      OR u.username ILIKE '%' || BTRIM(p_busqueda) || '%'
      OR u.email ILIKE '%' || BTRIM(p_busqueda) || '%'
    )
  ORDER BY u.nombre, u.id;
END;
$function$
