CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_liquidacion(p_id bigint DEFAULT NULL::bigint, p_id_periodo bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint, p_estado_liquidacion character varying DEFAULT NULL::character varying, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 50), 1), 200);
  v_total bigint;
  v_items jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('LIQUIDACIONES', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  WITH base AS (
    SELECT
      l.*,
      pe.periodo,
      pe.nombre AS periodo_nombre,
      c.nombre_completo AS colaborador_nombre,
      c.numero_documento AS colaborador_documento,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(t) ORDER BY t.fecha_inicio, t.id)
        FROM public.tb_compensacion_liquidacion_tramo t
        WHERE t.id_liquidacion = l.id
      ), '[]'::jsonb) AS tramos,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(d) ORDER BY d.categoria_snapshot, d.id)
        FROM public.tb_compensacion_liquidacion_detalle d
        WHERE d.id_liquidacion = l.id
      ), '[]'::jsonb) AS detalles
    FROM public.tb_compensacion_liquidacion l
    JOIN public.tb_compensacion_periodo pe ON pe.id = l.id_periodo
    JOIN public.tb_compensacion_colaborador c ON c.id = l.id_colaborador
    WHERE (p_id IS NULL OR l.id = p_id)
      AND (p_id_periodo IS NULL OR l.id_periodo = p_id_periodo)
      AND (p_id_colaborador IS NULL OR l.id_colaborador = p_id_colaborador)
      AND (
        p_estado_liquidacion IS NULL
        OR l.estado_liquidacion = UPPER(TRIM(p_estado_liquidacion))
      )
      AND (
        p_busqueda IS NULL
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'PROPIO' AND l.id_colaborador = v_id_colaborador_actor)
        OR (v_alcance = 'SEDE' AND EXISTS (
          SELECT 1
          FROM public.tb_compensacion_liquidacion_tramo lt
          WHERE lt.id_liquidacion = l.id
            AND (lt.asignacion_snapshot ->> 'id_sucursal')::bigint = v_id_sucursal_alcance
        ))
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), pagina AS (
    SELECT * FROM base
    ORDER BY periodo DESC, numero_calculo DESC, id DESC
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT conteo.total,
         COALESCE(
           jsonb_agg(to_jsonb(pagina) ORDER BY pagina.periodo DESC, pagina.id DESC)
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
