CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_ajuste(p_id bigint DEFAULT NULL::bigint, p_id_periodo_destino bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint, p_estado_ajuste character varying DEFAULT NULL::character varying)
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
BEGIN
  v_contexto := public.f_private_compensacion_contexto('LIQUIDACIONES', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', a.id,
    'id_periodo_destino', a.id_periodo_destino,
    'periodo_destino', pe.periodo,
    'id_colaborador', a.id_colaborador,
    'colaborador_nombre', c.nombre_completo,
    'colaborador_documento', c.numero_documento,
    'id_concepto', a.id_concepto,
    'concepto_codigo', co.codigo,
    'concepto_nombre', co.nombre,
    'id_detalle_origen', a.id_detalle_origen,
    'naturaleza', a.naturaleza,
    'monto', a.monto,
    'motivo', a.motivo,
    'evidencia', a.evidencia,
    'estado_ajuste', a.estado_ajuste,
    'id_usuario_solicita', a.id_usuario_solicita,
    'fecha_solicitud', a.fecha_solicitud,
    'id_usuario_aprueba', a.id_usuario_aprueba,
    'fecha_aprobacion', a.fecha_aprobacion,
    'fecha_actualizacion', a.fecha_actualizacion
  )
  FROM public.tb_compensacion_ajuste a
  JOIN public.tb_compensacion_periodo pe ON pe.id = a.id_periodo_destino
  JOIN public.tb_compensacion_colaborador c ON c.id = a.id_colaborador
  JOIN public.tb_compensacion_concepto co ON co.id = a.id_concepto
  WHERE (p_id IS NULL OR a.id = p_id)
    AND (p_id_periodo_destino IS NULL OR a.id_periodo_destino = p_id_periodo_destino)
    AND (p_id_colaborador IS NULL OR a.id_colaborador = p_id_colaborador)
    AND (
      p_estado_ajuste IS NULL
      OR a.estado_ajuste = UPPER(TRIM(p_estado_ajuste))
    )
    AND (
      v_alcance = 'GLOBAL'
      OR (v_alcance = 'PROPIO' AND a.id_colaborador = v_id_colaborador_actor)
      OR (v_alcance = 'SEDE' AND EXISTS (
        SELECT 1
        FROM public.tb_compensacion_asignacion asi
        WHERE asi.id_colaborador = a.id_colaborador
          AND asi.id_sucursal = v_id_sucursal_alcance
          AND asi.fecha_inicio <= pe.fecha_fin
          AND (asi.fecha_fin IS NULL OR asi.fecha_fin >= pe.fecha_inicio)
      ))
    )
  ORDER BY pe.periodo DESC, a.fecha_solicitud DESC, a.id DESC;
END;
$function$
