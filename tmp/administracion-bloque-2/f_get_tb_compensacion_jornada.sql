CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_jornada(p_id bigint DEFAULT NULL::bigint, p_busqueda character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint)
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
    'id', j.id,
    'codigo', j.codigo,
    'nombre', j.nombre,
    'modalidad', j.modalidad,
    'hora_entrada', j.hora_entrada,
    'hora_salida', j.hora_salida,
    'minutos_tolerancia', j.minutos_tolerancia,
    'minutos_descanso', j.minutos_descanso,
    'dias_semana', to_jsonb(j.dias_semana),
    'cruza_medianoche', j.cruza_medianoche,
    'id_estado', j.id_estado,
    'estado_nombre', e.nombre,
    'fecha_registro', j.fecha_registro,
    'fecha_actualizacion', j.fecha_actualizacion
  )
  FROM public.tb_compensacion_jornada j
  JOIN public.tb_estado e ON e.id = j.id_estado
  WHERE (p_id IS NULL OR j.id = p_id)
    AND (
      p_busqueda IS NULL
      OR j.codigo ILIKE '%' || TRIM(p_busqueda) || '%'
      OR j.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
    )
    AND (p_id_estado IS NULL OR j.id_estado = p_id_estado)
  ORDER BY j.nombre, j.id;
END;
$function$
