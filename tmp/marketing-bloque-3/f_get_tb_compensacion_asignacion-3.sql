CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_asignacion(p_id_colaborador bigint, p_id bigint DEFAULT NULL::bigint, p_fecha_referencia date DEFAULT CURRENT_DATE)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_validar_colaborador(
    p_id_colaborador,
    'CONSULTAR',
    p_fecha_referencia
  );

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', a.id,
    'id_colaborador', a.id_colaborador,
    'colaborador_nombre', c.nombre_completo,
    'id_cargo', a.id_cargo,
    'cargo_nombre', ca.nombre,
    'id_sucursal', a.id_sucursal,
    'sucursal_nombre', s.nombre,
    'id_jornada', a.id_jornada,
    'jornada_nombre', j.nombre,
    'id_plan', a.id_plan,
    'plan_nombre', p.nombre,
    'fecha_inicio', a.fecha_inicio,
    'fecha_fin', a.fecha_fin,
    'modalidad', a.modalidad,
    'observacion', a.observacion,
    'id_estado', a.id_estado,
    'estado_nombre', e.nombre,
    'es_vigente', (
      a.fecha_inicio <= COALESCE(p_fecha_referencia, CURRENT_DATE)
      AND (
        a.fecha_fin IS NULL
        OR a.fecha_fin >= COALESCE(p_fecha_referencia, CURRENT_DATE)
      )
    ),
    'id_usuario', a.id_usuario,
    'fecha_registro', a.fecha_registro,
    'fecha_actualizacion', a.fecha_actualizacion
  )
  FROM public.tb_compensacion_asignacion a
  JOIN public.tb_compensacion_colaborador c ON c.id = a.id_colaborador
  JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
  JOIN public.tb_sucursal s ON s.id = a.id_sucursal
  JOIN public.tb_compensacion_jornada j ON j.id = a.id_jornada
  JOIN public.tb_compensacion_plan p ON p.id = a.id_plan
  JOIN public.tb_estado e ON e.id = a.id_estado
  WHERE a.id_colaborador = p_id_colaborador
    AND (p_id IS NULL OR a.id = p_id)
  ORDER BY a.fecha_inicio DESC, a.id DESC;
END;
$function$
