CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_carga(p_id bigint DEFAULT NULL::bigint, p_estado_carga character varying DEFAULT NULL::character varying, p_fecha_desde date DEFAULT NULL::date, p_fecha_hasta date DEFAULT NULL::date)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'CONSULTAR'
  );

  IF (v_contexto ->> 'alcance') = 'PROPIO' THEN
    RAISE EXCEPTION 'La consulta de cargas requiere alcance SEDE o GLOBAL';
  END IF;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', ca.id,
    'nombre_archivo', ca.nombre_archivo,
    'ruta_archivo', CASE
      WHEN (v_contexto ->> 'alcance') = 'GLOBAL' THEN ca.ruta_archivo
      ELSE NULL
    END,
    'hash_archivo', ca.hash_archivo,
    'formato', ca.formato,
    'mime_type', ca.mime_type,
    'tamano_bytes', ca.tamano_bytes,
    'version_plantilla', ca.version_plantilla,
    'nombre_hoja', ca.nombre_hoja,
    'fecha_desde', ca.fecha_desde,
    'fecha_hasta', ca.fecha_hasta,
    'zona_horaria', ca.zona_horaria,
    'estado_carga', ca.estado_carga,
    'total_filas', ca.total_filas,
    'total_validas', ca.total_validas,
    'total_invalidas', ca.total_invalidas,
    'total_duplicadas', ca.total_duplicadas,
    'resumen_error', ca.resumen_error,
    'id_usuario_confirma', ca.id_usuario_confirma,
    'fecha_confirmacion', ca.fecha_confirmacion,
    'id_usuario', ca.id_usuario,
    'fecha_registro', ca.fecha_registro,
    'fecha_actualizacion', ca.fecha_actualizacion
  )
  FROM public.tb_asistencia_carga ca
  WHERE (p_id IS NULL OR ca.id = p_id)
    AND (
      p_estado_carga IS NULL
      OR ca.estado_carga = UPPER(TRIM(p_estado_carga))
    )
    AND (p_fecha_desde IS NULL OR ca.fecha_hasta >= p_fecha_desde)
    AND (p_fecha_hasta IS NULL OR ca.fecha_desde <= p_fecha_hasta)
  ORDER BY ca.fecha_registro DESC, ca.id DESC;
END;
$function$
