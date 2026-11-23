CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_conciliacion_periodo(p_id_periodo bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint, p_solo_diferencias boolean DEFAULT false)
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
  v_resumen jsonb;
  v_items jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_reporte_contexto(
    p_id_periodo, 'CONSULTAR', p_id_sucursal, p_id_colaborador
  );
  v_id_sucursal := NULLIF(v_contexto ->> 'id_sucursal_efectiva', '')::bigint;
  v_id_colaborador := NULLIF(v_contexto ->> 'id_colaborador_efectivo', '')::bigint;
  v_id_cierre := NULLIF(v_contexto ->> 'id_cierre_vigente', '')::bigint;

  WITH base AS (
    SELECT *
    FROM public.f_private_compensacion_reporte_liquidaciones(p_id_periodo)
    WHERE (v_id_sucursal IS NULL OR id_sucursal = v_id_sucursal)
      AND (v_id_colaborador IS NULL OR id_colaborador = v_id_colaborador)
  ), detalle AS (
    SELECT
      d.id_liquidacion,
      COALESCE(SUM(d.importe) FILTER (
        WHERE d.categoria = 'SUELDO' AND d.naturaleza = 'INGRESO'
      ), 0) AS sueldo,
      COALESCE(SUM(d.importe) FILTER (
        WHERE d.categoria = 'BONO' AND d.naturaleza = 'INGRESO'
      ), 0) AS bonos,
      COALESCE(SUM(d.importe) FILTER (
        WHERE d.categoria = 'COMISION' AND d.naturaleza = 'INGRESO'
      ), 0) AS comisiones,
      COALESCE(SUM(d.importe) FILTER (WHERE d.naturaleza = 'DESCUENTO'), 0)
        AS descuentos
    FROM public.f_private_compensacion_reporte_detalles(p_id_periodo) d
    JOIN base b ON b.id_liquidacion = d.id_liquidacion
    GROUP BY d.id_liquidacion
  ), movimientos AS (
    SELECT
      b.id_liquidacion,
      CASE WHEN p.value ->> 'tipo_movimiento' = 'REVERSA'
        THEN -(p.value ->> 'monto')::numeric
        ELSE (p.value ->> 'monto')::numeric
      END AS monto_neto
    FROM base b
    JOIN public.tb_compensacion_cierre_liquidacion cl
      ON cl.id_cierre = v_id_cierre
     AND cl.id_liquidacion = b.id_liquidacion
    CROSS JOIN LATERAL jsonb_array_elements(cl.detalle_snapshot -> 'pagos') p(value)
    WHERE v_id_cierre IS NOT NULL

    UNION ALL

    SELECT
      b.id_liquidacion,
      CASE p.tipo_movimiento WHEN 'PAGO' THEN p.monto ELSE -p.monto END
    FROM base b
    JOIN public.tb_compensacion_pago p ON p.id_liquidacion = b.id_liquidacion
    WHERE v_id_cierre IS NULL
  ), pagos AS (
    SELECT id_liquidacion, COALESCE(SUM(monto_neto), 0) AS total_pagado
    FROM movimientos
    GROUP BY id_liquidacion
  ), comparacion AS (
    SELECT
      b.*,
      COALESCE(d.sueldo, 0) AS sueldo_detalle,
      COALESCE(d.bonos, 0) AS bonos_detalle,
      COALESCE(d.comisiones, 0) AS comisiones_detalle,
      COALESCE(d.descuentos, 0) AS descuentos_detalle,
      COALESCE(p.total_pagado, 0) AS pagado_movimientos,
      diferencias.codigos AS diferencias,
      jsonb_array_length(diferencias.codigos) = 0 AS es_consistente
    FROM base b
    LEFT JOIN detalle d ON d.id_liquidacion = b.id_liquidacion
    LEFT JOIN pagos p ON p.id_liquidacion = b.id_liquidacion
    CROSS JOIN LATERAL (
      SELECT COALESCE(jsonb_agg(v.codigo ORDER BY v.codigo), '[]'::jsonb) AS codigos
      FROM (VALUES
        ('SUELDO', b.total_sueldo IS DISTINCT FROM COALESCE(d.sueldo, 0)),
        ('BONOS', b.total_bonos IS DISTINCT FROM COALESCE(d.bonos, 0)),
        ('COMISIONES', b.total_comisiones IS DISTINCT FROM COALESCE(d.comisiones, 0)),
        ('DESCUENTOS', b.total_descuentos IS DISTINCT FROM COALESCE(d.descuentos, 0)),
        ('TOTAL_PAGAR', b.total_pagar IS DISTINCT FROM (
          COALESCE(d.sueldo, 0) + COALESCE(d.bonos, 0)
          + COALESCE(d.comisiones, 0) - COALESCE(d.descuentos, 0)
        )),
        ('TOTAL_PAGADO', b.total_pagado IS DISTINCT FROM COALESCE(p.total_pagado, 0)),
        ('SALDO', b.total_pendiente IS DISTINCT FROM b.total_pagar - b.total_pagado)
      ) v(codigo, incumple)
      WHERE v.incumple
    ) diferencias
  ), filtrado AS (
    SELECT *
    FROM comparacion
    WHERE NOT COALESCE(p_solo_diferencias, false) OR NOT es_consistente
  )
  SELECT
    (SELECT jsonb_build_object(
      'liquidaciones', COUNT(*),
      'liquidaciones_consistentes', COUNT(*) FILTER (WHERE es_consistente),
      'liquidaciones_con_diferencias', COUNT(*) FILTER (WHERE NOT es_consistente),
      'total_sueldo', COALESCE(SUM(total_sueldo), 0),
      'total_bonos', COALESCE(SUM(total_bonos), 0),
      'total_comisiones', COALESCE(SUM(total_comisiones), 0),
      'total_descuentos', COALESCE(SUM(total_descuentos), 0),
      'total_pagar', COALESCE(SUM(total_pagar), 0),
      'total_pagado', COALESCE(SUM(total_pagado), 0),
      'total_pendiente', COALESCE(SUM(total_pendiente), 0)
    ) FROM comparacion),
    COALESCE((
      SELECT jsonb_agg(to_jsonb(f) ORDER BY colaborador_nombre, id_colaborador)
      FROM filtrado f
    ), '[]'::jsonb)
  INTO v_resumen, v_items;

  RETURN jsonb_build_object(
    'periodo', v_contexto -> 'periodo',
    'fuente', v_contexto -> 'fuente_reporte',
    'filtros', jsonb_build_object(
      'id_sucursal', v_id_sucursal,
      'id_colaborador', v_id_colaborador,
      'solo_diferencias', COALESCE(p_solo_diferencias, false)
    ),
    'resumen', v_resumen,
    'items', v_items
  );
END;
$function$
