CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_pago_pendiente(p_id_periodo bigint, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 100)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_sucursal_alcance bigint;
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 100), 1), 500);
  v_total bigint;
  v_items jsonb;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.tb_compensacion_periodo WHERE id = p_id_periodo) THEN
    RAISE EXCEPTION 'El periodo no existe';
  END IF;

  v_contexto := public.f_private_compensacion_contexto('LIQUIDACIONES', 'PAGAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  IF v_alcance = 'PROPIO' THEN
    RAISE EXCEPTION 'El registro de pagos requiere alcance de sede o global';
  END IF;

  WITH base AS (
    SELECT
      l.id,
      l.id_periodo,
      l.id_colaborador,
      l.estado_liquidacion,
      l.total_pagar,
      l.total_pagado,
      l.total_pagar - l.total_pagado AS saldo_pendiente,
      c.nombre_completo,
      c.numero_documento,
      cp.id AS id_cuenta_pago,
      b.nombre AS banco,
      cp.tipo_cuenta,
      cp.moneda,
      cp.numero_cuenta,
      cp.numero_cci,
      cp.titular,
      public.f_private_compensacion_pago_resumen(l.id) AS resumen_pago
    FROM public.tb_compensacion_liquidacion l
    JOIN public.tb_compensacion_colaborador c ON c.id = l.id_colaborador
    LEFT JOIN LATERAL (
      SELECT x.*
      FROM public.tb_compensacion_cuenta_pago x
      JOIN public.tb_estado e ON e.id = x.id_estado
      WHERE x.id_colaborador = l.id_colaborador
        AND x.moneda = 'PEN'
        AND x.es_principal
        AND UPPER(e.nombre) = 'ACTIVO'
        AND x.fecha_inicio <= CURRENT_DATE
        AND (x.fecha_fin IS NULL OR x.fecha_fin >= CURRENT_DATE)
      ORDER BY x.fecha_inicio DESC, x.id DESC
      LIMIT 1
    ) cp ON true
    LEFT JOIN public.tb_banco b ON b.id = cp.id_banco
    WHERE l.id_periodo = p_id_periodo
      AND l.estado_liquidacion IN ('APROBADA', 'PAGO_PARCIAL')
      AND l.total_pagado < l.total_pagar
      AND (
        p_busqueda IS NULL
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'SEDE' AND EXISTS (
          SELECT 1
          FROM public.tb_compensacion_liquidacion_tramo t
          WHERE t.id_liquidacion = l.id
            AND (t.asignacion_snapshot ->> 'id_sucursal')::bigint = v_id_sucursal_alcance
        ))
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), pagina AS (
    SELECT * FROM base
    ORDER BY nombre_completo, id
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT conteo.total,
         COALESCE(
           jsonb_agg(to_jsonb(pagina) ORDER BY pagina.nombre_completo, pagina.id)
             FILTER (WHERE pagina.id IS NOT NULL),
           '[]'::jsonb
         )
  INTO v_total, v_items
  FROM conteo
  LEFT JOIN pagina ON true
  GROUP BY conteo.total;

  RETURN jsonb_build_object(
    'items', COALESCE(v_items, '[]'::jsonb),
    'total', COALESCE(v_total, 0),
    'pagina', v_pagina,
    'tamano_pagina', v_tamano,
    'total_paginas', CASE
      WHEN COALESCE(v_total, 0) = 0 THEN 0
      ELSE CEIL(v_total::numeric / v_tamano)::integer
    END
  );
END;
$function$
