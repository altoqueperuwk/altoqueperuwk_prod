CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_meta_sede(p_id bigint DEFAULT NULL::bigint, p_id_plan_version bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_codigo_indicador character varying DEFAULT NULL::character varying, p_periodo date DEFAULT NULL::date, p_id_estado bigint DEFAULT NULL::bigint)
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
    'id', m.id,
    'id_plan_version', m.id_plan_version,
    'id_plan', pv.id_plan,
    'plan_nombre', p.nombre,
    'numero_version', pv.numero_version,
    'estado_version', pv.estado_version,
    'id_sucursal', m.id_sucursal,
    'sucursal_nombre', s.nombre,
    'codigo_indicador', m.codigo_indicador,
    'periodo', m.periodo,
    'valor_meta', m.valor_meta,
    'unidad', m.unidad,
    'configuracion', m.configuracion,
    'id_estado', m.id_estado,
    'estado_nombre', e.nombre,
    'fecha_registro', m.fecha_registro,
    'fecha_actualizacion', m.fecha_actualizacion
  )
  FROM public.tb_compensacion_meta_sede m
  JOIN public.tb_compensacion_plan_version pv ON pv.id = m.id_plan_version
  JOIN public.tb_compensacion_plan p ON p.id = pv.id_plan
  JOIN public.tb_sucursal s ON s.id = m.id_sucursal
  JOIN public.tb_estado e ON e.id = m.id_estado
  WHERE (p_id IS NULL OR m.id = p_id)
    AND (p_id_plan_version IS NULL OR m.id_plan_version = p_id_plan_version)
    AND (p_id_sucursal IS NULL OR m.id_sucursal = p_id_sucursal)
    AND (
      p_codigo_indicador IS NULL
      OR m.codigo_indicador = UPPER(TRIM(p_codigo_indicador))
    )
    AND (p_periodo IS NULL OR m.periodo = date_trunc('month', p_periodo)::date)
    AND (p_id_estado IS NULL OR m.id_estado = p_id_estado)
  ORDER BY m.periodo DESC, p.nombre, s.nombre, m.codigo_indicador;
END;
$function$
