CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_reporte_pagos(p_id_periodo bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_sucursal bigint;
  v_id_colaborador bigint;
  v_id_cierre bigint;
  v_items jsonb;
  v_resumen jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_reporte_contexto(
    p_id_periodo, 'CONSULTAR', p_id_sucursal, p_id_colaborador
  );
  v_id_sucursal := NULLIF(v_contexto ->> 'id_sucursal_efectiva', '')::bigint;
  v_id_colaborador := NULLIF(v_contexto ->> 'id_colaborador_efectivo', '')::bigint;
  v_id_cierre := NULLIF(v_contexto ->> 'id_cierre_vigente', '')::bigint;

  WITH liquidaciones AS (
    SELECT *
    FROM public.f_private_compensacion_reporte_liquidaciones(p_id_periodo)
    WHERE (v_id_sucursal IS NULL OR id_sucursal = v_id_sucursal)
      AND (v_id_colaborador IS NULL OR id_colaborador = v_id_colaborador)
  ), movimientos AS (
    SELECT
      l.id_liquidacion,
      l.id_colaborador,
      l.colaborador_nombre,
      l.id_sucursal,
      l.sucursal_nombre,
      (p.value ->> 'id')::bigint AS id_pago,
      p.value ->> 'tipo_movimiento' AS tipo_movimiento,
      p.value ->> 'componente' AS componente,
      (p.value ->> 'monto')::numeric AS monto,
      CASE WHEN p.value ->> 'tipo_movimiento' = 'REVERSA'
        THEN -(p.value ->> 'monto')::numeric
        ELSE (p.value ->> 'monto')::numeric
      END AS monto_neto,
      p.value ->> 'moneda' AS moneda,
      (p.value ->> 'fecha_pago')::timestamp with time zone AS fecha_pago,
      p.value ->> 'medio_pago' AS medio_pago,
      p.value ->> 'referencia' AS referencia,
      NULLIF(p.value ->> 'id_cuenta_pago', '')::bigint AS id_cuenta_pago,
      NULLIF(p.value ->> 'id_pago_origen', '')::bigint AS id_pago_origen,
      p.value ->> 'observacion' AS observacion,
      'CIERRE'::text AS fuente
    FROM liquidaciones l
    JOIN public.tb_compensacion_cierre_liquidacion cl
      ON cl.id_cierre = v_id_cierre
     AND cl.id_liquidacion = l.id_liquidacion
    CROSS JOIN LATERAL jsonb_array_elements(cl.detalle_snapshot -> 'pagos') p(value)
    WHERE v_id_cierre IS NOT NULL

    UNION ALL

    SELECT
      l.id_liquidacion,
      l.id_colaborador,
      l.colaborador_nombre,
      l.id_sucursal,
      l.sucursal_nombre,
      p.id,
      p.tipo_movimiento::text,
      p.componente::text,
      p.monto,
      CASE WHEN p.tipo_movimiento = 'REVERSA' THEN -p.monto ELSE p.monto END,
      p.moneda::text,
      p.fecha_pago,
      p.medio_pago::text,
      p.referencia::text,
      p.id_cuenta_pago,
      p.id_pago_origen,
      p.observacion,
      'VIGENTE'::text
    FROM liquidaciones l
    JOIN public.tb_compensacion_pago p ON p.id_liquidacion = l.id_liquidacion
    WHERE v_id_cierre IS NULL
  )
  SELECT
    COALESCE(jsonb_agg(to_jsonb(movimientos) ORDER BY fecha_pago, id_pago), '[]'::jsonb),
    jsonb_build_object(
      'total_movimientos', COUNT(*),
      'total_pagos', COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 'PAGO'), 0),
      'total_reversas', COALESCE(SUM(monto) FILTER (WHERE tipo_movimiento = 'REVERSA'), 0),
      'total_neto', COALESCE(SUM(monto_neto), 0)
    )
  INTO v_items, v_resumen
  FROM movimientos;

  RETURN jsonb_build_object(
    'periodo', v_contexto -> 'periodo',
    'fuente', v_contexto -> 'fuente_reporte',
    'nota_cierre', CASE WHEN v_id_cierre IS NULL THEN NULL
      ELSE 'Los movimientos corresponden al snapshot del cierre y no cambian por pagos posteriores'
    END,
    'resumen', v_resumen,
    'items', v_items
  );
END;
$function$
