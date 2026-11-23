CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_regla(p_id bigint DEFAULT NULL::bigint, p_id_plan_version bigint DEFAULT NULL::bigint, p_id_concepto bigint DEFAULT NULL::bigint, p_id_cargo bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_estado bigint DEFAULT NULL::bigint)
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
    'id', r.id,
    'id_plan_version', r.id_plan_version,
    'plan_nombre', p.nombre,
    'numero_version', pv.numero_version,
    'estado_version', pv.estado_version,
    'id_concepto', r.id_concepto,
    'concepto_codigo', c.codigo,
    'concepto_nombre', c.nombre,
    'categoria', c.categoria,
    'naturaleza', c.naturaleza,
    'id_cargo', r.id_cargo,
    'cargo_nombre', ca.nombre,
    'id_sucursal', r.id_sucursal,
    'sucursal_nombre', s.nombre,
    'tipo_calculo', r.tipo_calculo,
    'monto', r.monto,
    'porcentaje', r.porcentaje,
    'valor_minimo', r.valor_minimo,
    'valor_maximo', r.valor_maximo,
    'tope_importe', r.tope_importe,
    'prioridad', r.prioridad,
    'configuracion', r.configuracion,
    'id_estado', r.id_estado,
    'estado_nombre', e.nombre,
    'fecha_registro', r.fecha_registro,
    'fecha_actualizacion', r.fecha_actualizacion
  )
  FROM public.tb_compensacion_regla r
  JOIN public.tb_compensacion_plan_version pv ON pv.id = r.id_plan_version
  JOIN public.tb_compensacion_plan p ON p.id = pv.id_plan
  JOIN public.tb_compensacion_concepto c ON c.id = r.id_concepto
  LEFT JOIN public.tb_compensacion_cargo ca ON ca.id = r.id_cargo
  LEFT JOIN public.tb_sucursal s ON s.id = r.id_sucursal
  JOIN public.tb_estado e ON e.id = r.id_estado
  WHERE (p_id IS NULL OR r.id = p_id)
    AND (p_id_plan_version IS NULL OR r.id_plan_version = p_id_plan_version)
    AND (p_id_concepto IS NULL OR r.id_concepto = p_id_concepto)
    AND (p_id_cargo IS NULL OR r.id_cargo = p_id_cargo)
    AND (p_id_sucursal IS NULL OR r.id_sucursal = p_id_sucursal)
    AND (p_id_estado IS NULL OR r.id_estado = p_id_estado)
  ORDER BY p.nombre, pv.numero_version DESC, c.orden, r.prioridad, r.id;
END;
$function$
