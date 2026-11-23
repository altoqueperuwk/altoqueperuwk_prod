CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_exportacion(p_id_periodo bigint, p_tipo_reporte character varying DEFAULT NULL::character varying, p_formato character varying DEFAULT NULL::character varying, p_estado_exportacion character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_limite integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_usuario bigint;
  v_alcance text;
  v_id_sucursal bigint;
  v_total bigint;
  v_items jsonb;
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_limite integer := LEAST(GREATEST(COALESCE(p_limite, 50), 1), 200);
BEGIN
  v_contexto := public.f_private_compensacion_reporte_contexto(
    p_id_periodo, 'CONSULTAR', NULL, NULL
  );
  v_id_usuario := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal := NULLIF(v_contexto ->> 'id_sucursal_efectiva', '')::bigint;

  WITH base AS (
    SELECT e.*
    FROM public.tb_compensacion_exportacion e
    WHERE e.id_periodo = p_id_periodo
      AND (p_tipo_reporte IS NULL OR e.tipo_reporte = UPPER(TRIM(p_tipo_reporte)))
      AND (p_formato IS NULL OR e.formato = UPPER(TRIM(p_formato)))
      AND (
        p_estado_exportacion IS NULL
        OR e.estado_exportacion = UPPER(TRIM(p_estado_exportacion))
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'SEDE'
            AND NULLIF(e.filtros ->> 'id_sucursal', '')::bigint = v_id_sucursal)
        OR (v_alcance = 'PROPIO' AND e.id_usuario = v_id_usuario)
      )
  ), pagina AS (
    SELECT * FROM base
    ORDER BY fecha_registro DESC, id DESC
    OFFSET (v_pagina - 1) * v_limite
    LIMIT v_limite
  )
  SELECT
    (SELECT COUNT(*) FROM base),
    COALESCE((SELECT jsonb_agg(to_jsonb(p) ORDER BY fecha_registro DESC, id DESC)
              FROM pagina p), '[]'::jsonb)
  INTO v_total, v_items;

  RETURN jsonb_build_object(
    'pagina', v_pagina,
    'limite', v_limite,
    'total', v_total,
    'total_paginas', CASE WHEN v_total = 0 THEN 0
      ELSE CEIL(v_total::numeric / v_limite)::integer
    END,
    'items', v_items
  );
END;
$function$
