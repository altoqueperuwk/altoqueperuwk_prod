CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_excepcion(p_id bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint, p_id_concepto bigint DEFAULT NULL::bigint, p_estado_aprobacion character varying DEFAULT NULL::character varying, p_fecha_referencia date DEFAULT CURRENT_DATE, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_fecha date := COALESCE(p_fecha_referencia, CURRENT_DATE);
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'COLABORADORES',
    'CONSULTAR'
  );
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(
    v_contexto ->> 'id_colaborador',
    ''
  )::bigint;
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', x.id,
    'id_colaborador', x.id_colaborador,
    'colaborador_nombre', c.nombre_completo,
    'colaborador_documento', c.numero_documento,
    'id_concepto', x.id_concepto,
    'concepto_codigo', co.codigo,
    'concepto_nombre', co.nombre,
    'concepto_naturaleza', co.naturaleza,
    'tipo_calculo', x.tipo_calculo,
    'monto', x.monto,
    'porcentaje', x.porcentaje,
    'configuracion', x.configuracion,
    'fecha_inicio', x.fecha_inicio,
    'fecha_fin', x.fecha_fin,
    'motivo', x.motivo,
    'estado_aprobacion', x.estado_aprobacion,
    'id_usuario_aprueba', x.id_usuario_aprueba,
    'fecha_aprobacion', x.fecha_aprobacion,
    'id_estado', x.id_estado,
    'estado_nombre', e.nombre,
    'es_vigente', (
      x.estado_aprobacion = 'APROBADA'
      AND x.fecha_inicio <= v_fecha
      AND (x.fecha_fin IS NULL OR x.fecha_fin >= v_fecha)
    ),
    'fecha_registro', x.fecha_registro,
    'fecha_actualizacion', x.fecha_actualizacion
  )
  FROM public.tb_compensacion_excepcion x
  JOIN public.tb_compensacion_colaborador c ON c.id = x.id_colaborador
  JOIN public.tb_compensacion_concepto co ON co.id = x.id_concepto
  JOIN public.tb_estado e ON e.id = x.id_estado
  WHERE (p_id IS NULL OR x.id = p_id)
    AND (p_id_colaborador IS NULL OR x.id_colaborador = p_id_colaborador)
    AND (p_id_concepto IS NULL OR x.id_concepto = p_id_concepto)
    AND (
      p_estado_aprobacion IS NULL
      OR x.estado_aprobacion = UPPER(TRIM(p_estado_aprobacion))
    )
    AND (p_id_estado IS NULL OR x.id_estado = p_id_estado)
    AND (
      v_alcance = 'GLOBAL'
      OR (
        v_alcance = 'PROPIO'
        AND x.id_colaborador = v_id_colaborador_actor
      )
      OR (
        v_alcance = 'SEDE'
        AND EXISTS (
          SELECT 1
          FROM public.tb_compensacion_asignacion a
          WHERE a.id_colaborador = x.id_colaborador
            AND a.id_sucursal = v_id_sucursal_alcance
            AND a.fecha_inicio <= v_fecha
            AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
        )
      )
    )
  ORDER BY x.fecha_inicio DESC, c.nombre_completo, co.orden, x.id DESC;
END;
$function$
