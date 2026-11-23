CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_acceso(p_id_usuario bigint DEFAULT NULL::bigint, p_recurso character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint)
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
    RAISE EXCEPTION 'Solo un acceso global puede consultar permisos de compensaciones';
  END IF;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', a.id,
    'id_usuario', a.id_usuario,
    'usuario_nombre', u.nombre,
    'recurso', a.recurso,
    'alcance', a.alcance,
    'id_sucursal', a.id_sucursal,
    'sucursal_nombre', s.nombre,
    'puede_consultar', a.puede_consultar,
    'puede_registrar', a.puede_registrar,
    'puede_editar', a.puede_editar,
    'puede_revisar', a.puede_revisar,
    'puede_aprobar', a.puede_aprobar,
    'puede_pagar', a.puede_pagar,
    'puede_cerrar', a.puede_cerrar,
    'puede_configurar', a.puede_configurar,
    'id_estado', a.id_estado,
    'estado_nombre', e.nombre,
    'id_usuario_registra', a.id_usuario_registra,
    'fecha_registro', a.fecha_registro,
    'fecha_actualizacion', a.fecha_actualizacion
  )
  FROM public.tb_compensacion_acceso a
  JOIN public.tb_usuario u ON u.id = a.id_usuario
  JOIN public.tb_estado e ON e.id = a.id_estado
  LEFT JOIN public.tb_sucursal s ON s.id = a.id_sucursal
  WHERE (p_id_usuario IS NULL OR a.id_usuario = p_id_usuario)
    AND (p_recurso IS NULL OR a.recurso = UPPER(TRIM(p_recurso)))
    AND (p_id_estado IS NULL OR a.id_estado = p_id_estado)
  ORDER BY u.nombre, a.recurso;
END;
$function$
