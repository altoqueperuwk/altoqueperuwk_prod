CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_reporte_financiero(p_id_periodo bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_sucursal bigint;
  v_id_colaborador bigint;
  v_resumen jsonb;
  v_items jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_reporte_contexto(
    p_id_periodo, 'CONSULTAR', p_id_sucursal, p_id_colaborador
  );
  v_id_sucursal := NULLIF(v_contexto ->> 'id_sucursal_efectiva', '')::bigint;
  v_id_colaborador := NULLIF(v_contexto ->> 'id_colaborador_efectivo', '')::bigint;

  WITH base AS (
    SELECT *
    FROM public.f_private_compensacion_reporte_liquidaciones(p_id_periodo)
    WHERE (v_id_sucursal IS NULL OR id_sucursal = v_id_sucursal)
      AND (v_id_colaborador IS NULL OR id_colaborador = v_id_colaborador)
  )
  SELECT jsonb_build_object(
    'total_colaboradores', COUNT(*),
    'total_sueldo_bruto', COALESCE(SUM(total_sueldo), 0),
    'total_bonos', COALESCE(SUM(total_bonos), 0),
    'total_comisiones', COALESCE(SUM(total_comisiones), 0),
    'total_ingresos', COALESCE(SUM(total_sueldo + total_bonos + total_comisiones), 0),
    'total_descuentos', COALESCE(SUM(total_descuentos), 0),
    'total_pagar', COALESCE(SUM(total_pagar), 0),
    'total_pagado', COALESCE(SUM(total_pagado), 0),
    'total_pendiente', COALESCE(SUM(total_pendiente), 0)
  ), COALESCE(jsonb_agg(to_jsonb(base) ORDER BY colaborador_nombre, id_colaborador), '[]'::jsonb)
  INTO v_resumen, v_items
  FROM base;

  RETURN jsonb_build_object(
    'periodo', v_contexto -> 'periodo',
    'estado_periodo', v_contexto -> 'estado_periodo',
    'fuente', v_contexto -> 'fuente_reporte',
    'id_cierre', v_contexto -> 'id_cierre_vigente',
    'filtros', jsonb_build_object(
      'id_sucursal', v_id_sucursal,
      'id_colaborador', v_id_colaborador
    ),
    'resumen', v_resumen,
    'items', v_items
  );
END;
$function$
