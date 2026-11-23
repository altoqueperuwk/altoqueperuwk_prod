CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_concepto(p_id bigint DEFAULT NULL::bigint, p_busqueda character varying DEFAULT NULL::character varying, p_categoria character varying DEFAULT NULL::character varying, p_naturaleza character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint)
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
    'id', c.id,
    'codigo', c.codigo,
    'nombre', c.nombre,
    'categoria', c.categoria,
    'naturaleza', c.naturaleza,
    'unidad', c.unidad,
    'requiere_evidencia', c.requiere_evidencia,
    'requiere_aprobacion', c.requiere_aprobacion,
    'permite_excepcion', c.permite_excepcion,
    'orden', c.orden,
    'id_estado', c.id_estado,
    'estado_nombre', e.nombre,
    'fecha_registro', c.fecha_registro,
    'fecha_actualizacion', c.fecha_actualizacion
  )
  FROM public.tb_compensacion_concepto c
  JOIN public.tb_estado e ON e.id = c.id_estado
  WHERE (p_id IS NULL OR c.id = p_id)
    AND (p_id_estado IS NULL OR c.id_estado = p_id_estado)
    AND (
      p_categoria IS NULL
      OR c.categoria = UPPER(TRIM(p_categoria))
    )
    AND (
      p_naturaleza IS NULL
      OR c.naturaleza = UPPER(TRIM(p_naturaleza))
    )
    AND (
      p_busqueda IS NULL
      OR c.codigo ILIKE '%' || TRIM(p_busqueda) || '%'
      OR c.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
    )
  ORDER BY c.orden, c.nombre, c.id;
END;
$function$
