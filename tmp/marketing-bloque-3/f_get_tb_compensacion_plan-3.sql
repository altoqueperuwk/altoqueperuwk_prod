CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_plan(p_id bigint DEFAULT NULL::bigint, p_busqueda character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint)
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

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', p.id,
    'codigo', p.codigo,
    'nombre', p.nombre,
    'descripcion', p.descripcion,
    'id_estado', p.id_estado,
    'estado_nombre', e.nombre,
    'versiones', (
      SELECT COUNT(*)
      FROM public.tb_compensacion_plan_version pv
      WHERE pv.id_plan = p.id
    ),
    'version_publicada_actual', (
      SELECT jsonb_build_object(
        'id', pv.id,
        'numero_version', pv.numero_version,
        'fecha_inicio', pv.fecha_inicio,
        'fecha_fin', pv.fecha_fin
      )
      FROM public.tb_compensacion_plan_version pv
      WHERE pv.id_plan = p.id
        AND pv.estado_version = 'PUBLICADA'
        AND pv.fecha_inicio <= CURRENT_DATE
        AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= CURRENT_DATE)
      ORDER BY pv.fecha_inicio DESC, pv.numero_version DESC
      LIMIT 1
    ),
    'id_usuario', p.id_usuario,
    'fecha_registro', p.fecha_registro,
    'fecha_actualizacion', p.fecha_actualizacion
  )
  FROM public.tb_compensacion_plan p
  JOIN public.tb_estado e ON e.id = p.id_estado
  WHERE (p_id IS NULL OR p.id = p_id)
    AND (p_id_estado IS NULL OR p.id_estado = p_id_estado)
    AND (
      p_busqueda IS NULL
      OR p.codigo ILIKE '%' || TRIM(p_busqueda) || '%'
      OR p.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
    )
  ORDER BY p.nombre, p.id;
END;
$function$
