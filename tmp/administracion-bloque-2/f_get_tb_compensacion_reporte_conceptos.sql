CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_reporte_conceptos(p_id_periodo bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint, p_categoria character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_sucursal bigint;
  v_id_colaborador bigint;
  v_items jsonb;
  v_total_ingresos numeric;
  v_total_descuentos numeric;
BEGIN
  v_contexto := public.f_private_compensacion_reporte_contexto(
    p_id_periodo, 'CONSULTAR', p_id_sucursal, p_id_colaborador
  );
  v_id_sucursal := NULLIF(v_contexto ->> 'id_sucursal_efectiva', '')::bigint;
  v_id_colaborador := NULLIF(v_contexto ->> 'id_colaborador_efectivo', '')::bigint;

  WITH base AS (
    SELECT *
    FROM public.f_private_compensacion_reporte_detalles(p_id_periodo)
    WHERE (v_id_sucursal IS NULL OR id_sucursal = v_id_sucursal)
      AND (v_id_colaborador IS NULL OR id_colaborador = v_id_colaborador)
      AND (
        NULLIF(BTRIM(p_categoria), '') IS NULL
        OR categoria = UPPER(TRIM(p_categoria))
      )
  ), agrupado AS (
    SELECT
      id_concepto,
      concepto_codigo,
      concepto_nombre,
      categoria,
      naturaleza,
      COUNT(*) AS total_lineas,
      COUNT(DISTINCT id_colaborador) AS total_colaboradores,
      SUM(importe) AS importe_total
    FROM base
    GROUP BY id_concepto, concepto_codigo, concepto_nombre, categoria, naturaleza
  )
  SELECT
    COALESCE(jsonb_agg(to_jsonb(agrupado) ORDER BY categoria, concepto_nombre), '[]'::jsonb),
    COALESCE(SUM(importe_total) FILTER (WHERE naturaleza = 'INGRESO'), 0),
    COALESCE(SUM(importe_total) FILTER (WHERE naturaleza = 'DESCUENTO'), 0)
  INTO v_items, v_total_ingresos, v_total_descuentos
  FROM agrupado;

  RETURN jsonb_build_object(
    'periodo', v_contexto -> 'periodo',
    'fuente', v_contexto -> 'fuente_reporte',
    'filtros', jsonb_build_object(
      'id_sucursal', v_id_sucursal,
      'id_colaborador', v_id_colaborador,
      'categoria', NULLIF(UPPER(TRIM(p_categoria)), '')
    ),
    'total_ingresos', v_total_ingresos,
    'total_descuentos', v_total_descuentos,
    'total_neto', v_total_ingresos - v_total_descuentos,
    'items', v_items
  );
END;
$function$
