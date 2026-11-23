CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_plan_version(p_id bigint DEFAULT NULL::bigint, p_id_plan bigint DEFAULT NULL::bigint, p_estado_version character varying DEFAULT NULL::character varying, p_fecha_referencia date DEFAULT NULL::date)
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
    'id', pv.id,
    'id_plan', pv.id_plan,
    'plan_codigo', p.codigo,
    'plan_nombre', p.nombre,
    'numero_version', pv.numero_version,
    'nombre', pv.nombre,
    'fecha_inicio', pv.fecha_inicio,
    'fecha_fin', pv.fecha_fin,
    'estado_version', pv.estado_version,
    'observacion', pv.observacion,
    'fecha_publicacion', pv.fecha_publicacion,
    'id_usuario_publica', pv.id_usuario_publica,
    'cantidad_reglas', (
      SELECT COUNT(*)
      FROM public.tb_compensacion_regla r
      WHERE r.id_plan_version = pv.id
    ),
    'es_vigente', (
      pv.estado_version = 'PUBLICADA'
      AND pv.fecha_inicio <= COALESCE(p_fecha_referencia, CURRENT_DATE)
      AND (
        pv.fecha_fin IS NULL
        OR pv.fecha_fin >= COALESCE(p_fecha_referencia, CURRENT_DATE)
      )
    ),
    'id_usuario', pv.id_usuario,
    'fecha_registro', pv.fecha_registro,
    'fecha_actualizacion', pv.fecha_actualizacion
  )
  FROM public.tb_compensacion_plan_version pv
  JOIN public.tb_compensacion_plan p ON p.id = pv.id_plan
  WHERE (p_id IS NULL OR pv.id = p_id)
    AND (p_id_plan IS NULL OR pv.id_plan = p_id_plan)
    AND (
      p_estado_version IS NULL
      OR pv.estado_version = UPPER(TRIM(p_estado_version))
    )
    AND (
      p_fecha_referencia IS NULL
      OR (
        pv.fecha_inicio <= p_fecha_referencia
        AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= p_fecha_referencia)
      )
    )
  ORDER BY p.nombre, pv.numero_version DESC;
END;
$function$
