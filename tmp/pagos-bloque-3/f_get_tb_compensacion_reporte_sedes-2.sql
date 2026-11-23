CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_reporte_sedes(p_id_periodo bigint, p_id_sucursal bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_sucursal bigint;
  v_items jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_reporte_contexto(
    p_id_periodo, 'CONSULTAR', p_id_sucursal, NULL
  );
  v_id_sucursal := NULLIF(v_contexto ->> 'id_sucursal_efectiva', '')::bigint;

  WITH base AS (
    SELECT *
    FROM public.f_private_compensacion_reporte_liquidaciones(p_id_periodo)
    WHERE (v_id_sucursal IS NULL OR id_sucursal = v_id_sucursal)
  ), agrupado AS (
    SELECT
      id_sucursal,
      COALESCE(sucursal_nombre, 'Sin sede') AS sucursal_nombre,
      COUNT(*) AS total_colaboradores,
      SUM(total_sueldo) AS total_sueldo,
      SUM(total_bonos) AS total_bonos,
      SUM(total_comisiones) AS total_comisiones,
      SUM(total_descuentos) AS total_descuentos,
      SUM(total_pagar) AS total_pagar,
      SUM(total_pagado) AS total_pagado,
      SUM(total_pendiente) AS total_pendiente
    FROM base
    GROUP BY id_sucursal, sucursal_nombre
  )
  SELECT COALESCE(
    jsonb_agg(to_jsonb(agrupado) ORDER BY sucursal_nombre),
    '[]'::jsonb
  ) INTO v_items
  FROM agrupado;

  RETURN jsonb_build_object(
    'periodo', v_contexto -> 'periodo',
    'fuente', v_contexto -> 'fuente_reporte',
    'regla_atribucion_sede', 'Ultima asignacion vigente dentro del periodo',
    'items', v_items
  );
END;
$function$
