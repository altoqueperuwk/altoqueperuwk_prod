CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_cierre(p_id bigint DEFAULT NULL::bigint, p_id_periodo bigint DEFAULT NULL::bigint, p_incluir_detalle boolean DEFAULT false)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('CIERRES', 'CONSULTAR');

  IF (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La consulta de cierres mensuales requiere alcance GLOBAL';
  END IF;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', c.id,
    'id_periodo', c.id_periodo,
    'periodo', pe.periodo,
    'periodo_nombre', pe.nombre,
    'numero_version', c.numero_version,
    'estado_cierre', c.estado_cierre,
    'total_colaboradores', c.total_colaboradores,
    'total_sueldo', c.total_sueldo,
    'total_bonos', c.total_bonos,
    'total_comisiones', c.total_comisiones,
    'total_descuentos', c.total_descuentos,
    'total_pagar', c.total_pagar,
    'total_pagado', c.total_pagado,
    'total_pendiente', c.total_pendiente,
    'snapshot_resumen', c.snapshot_resumen,
    'hash_integridad', c.hash_integridad,
    'motivo_reapertura', c.motivo_reapertura,
    'id_cierre_anterior', c.id_cierre_anterior,
    'id_usuario_cierra', c.id_usuario_cierra,
    'fecha_cierre', c.fecha_cierre,
    'id_usuario_revierte', c.id_usuario_revierte,
    'fecha_reversion', c.fecha_reversion,
    'liquidaciones', CASE WHEN COALESCE(p_incluir_detalle, false) THEN (
      SELECT COALESCE(jsonb_agg(to_jsonb(cl) ORDER BY cl.id_colaborador, cl.id), '[]'::jsonb)
      FROM public.tb_compensacion_cierre_liquidacion cl
      WHERE cl.id_cierre = c.id
    ) ELSE NULL END
  )
  FROM public.tb_compensacion_cierre c
  JOIN public.tb_compensacion_periodo pe ON pe.id = c.id_periodo
  WHERE (p_id IS NULL OR c.id = p_id)
    AND (p_id_periodo IS NULL OR c.id_periodo = p_id_periodo)
  ORDER BY pe.periodo DESC, c.numero_version DESC, c.id DESC;
END;
$function$
