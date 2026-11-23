CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_penalidad_tipo(p_id bigint DEFAULT NULL::bigint, p_id_plan_version bigint DEFAULT NULL::bigint, p_busqueda character varying DEFAULT NULL::character varying, p_id_cargo bigint DEFAULT NULL::bigint, p_id_estado bigint DEFAULT NULL::bigint)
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
    'id', t.id,
    'id_plan_version', t.id_plan_version,
    'id_plan', pv.id_plan,
    'plan_nombre', p.nombre,
    'numero_version', pv.numero_version,
    'estado_version', pv.estado_version,
    'codigo', t.codigo,
    'nombre', t.nombre,
    'descripcion', t.descripcion,
    'id_cargo', t.id_cargo,
    'cargo_nombre', ca.nombre,
    'id_concepto_descuento', t.id_concepto_descuento,
    'concepto_descuento_nombre', cd.nombre,
    'id_concepto_bono_reportante', t.id_concepto_bono_reportante,
    'concepto_bono_reportante_nombre', cb.nombre,
    'monto_referencia', t.monto_referencia,
    'monto_bono_reportante', t.monto_bono_reportante,
    'requiere_respuesta', t.requiere_respuesta,
    'configuracion', t.configuracion,
    'id_estado', t.id_estado,
    'estado_nombre', e.nombre,
    'fecha_registro', t.fecha_registro,
    'fecha_actualizacion', t.fecha_actualizacion
  )
  FROM public.tb_compensacion_penalidad_tipo t
  JOIN public.tb_compensacion_plan_version pv ON pv.id = t.id_plan_version
  JOIN public.tb_compensacion_plan p ON p.id = pv.id_plan
  LEFT JOIN public.tb_compensacion_cargo ca ON ca.id = t.id_cargo
  JOIN public.tb_compensacion_concepto cd ON cd.id = t.id_concepto_descuento
  LEFT JOIN public.tb_compensacion_concepto cb
    ON cb.id = t.id_concepto_bono_reportante
  JOIN public.tb_estado e ON e.id = t.id_estado
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_id_plan_version IS NULL OR t.id_plan_version = p_id_plan_version)
    AND (p_id_cargo IS NULL OR t.id_cargo = p_id_cargo)
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
    AND (
      p_busqueda IS NULL
      OR t.codigo ILIKE '%' || TRIM(p_busqueda) || '%'
      OR t.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
    )
  ORDER BY p.nombre, pv.numero_version DESC, t.nombre, t.id;
END;
$function$
