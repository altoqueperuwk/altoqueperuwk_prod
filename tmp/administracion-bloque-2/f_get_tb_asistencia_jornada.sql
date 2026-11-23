CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_jornada(p_fecha_desde date, p_fecha_hasta date, p_id_colaborador bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_estado_dia character varying DEFAULT NULL::character varying, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50)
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
  v_resumen jsonb;
BEGIN
  IF p_fecha_desde IS NULL OR p_fecha_hasta IS NULL THEN
    RAISE EXCEPTION 'El rango de fechas es obligatorio';
  END IF;

  IF p_fecha_hasta < p_fecha_desde THEN
    RAISE EXCEPTION 'La fecha hasta no puede ser anterior a la fecha desde';
  END IF;

  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'CONSULTAR'
  );
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  IF v_alcance = 'PROPIO'
     AND p_id_colaborador IS NOT NULL
     AND p_id_colaborador IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede consultar su propia asistencia';
  END IF;

  WITH base AS (
    SELECT
      aj.*,
      c.nombre_completo AS colaborador_nombre,
      c.numero_documento AS colaborador_documento,
      a.id_sucursal,
      s.nombre AS sucursal_nombre,
      a.id_cargo,
      ca.nombre AS cargo_nombre
    FROM public.tb_asistencia_jornada aj
    JOIN public.tb_compensacion_colaborador c ON c.id = aj.id_colaborador
    JOIN public.tb_compensacion_asignacion a ON a.id = aj.id_asignacion
    JOIN public.tb_sucursal s ON s.id = a.id_sucursal
    JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
    WHERE public.f_private_compensacion_equipo_visible(v_contexto,aj.id_colaborador,aj.fecha)
      AND aj.fecha BETWEEN p_fecha_desde AND p_fecha_hasta
      AND (p_id_colaborador IS NULL OR aj.id_colaborador = p_id_colaborador)
      AND (p_id_sucursal IS NULL OR a.id_sucursal = p_id_sucursal)
      AND (p_estado_dia IS NULL OR aj.estado_dia = UPPER(TRIM(p_estado_dia)))
      AND (
        p_busqueda IS NULL
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'SEDE' AND a.id_sucursal = v_id_sucursal_alcance)
        OR (v_alcance = 'PROPIO' AND aj.id_colaborador = v_id_colaborador_actor)
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'integrantes', COUNT(DISTINCT id_colaborador),
      'jornadas', COUNT(*),
      'tardanzas', COUNT(*) FILTER (WHERE minutos_tardanza > 0),
      'faltas_entrada', COUNT(*) FILTER (WHERE estado_dia = 'FALTA_ENTRADA'),
      'faltas_salida', COUNT(*) FILTER (WHERE estado_dia = 'FALTA_SALIDA'),
      'ausencias', COUNT(*) FILTER (WHERE estado_dia = 'AUSENTE'),
      'dias_completos', COUNT(*) FILTER (WHERE estado_dia = 'COMPLETO'),
      'pendientes', COUNT(*) FILTER (WHERE estado_dia = 'PENDIENTE')
    ) AS datos
    FROM base
  ), pagina AS (
    SELECT *
    FROM base
    ORDER BY fecha DESC, colaborador_nombre, id
    LIMIT v_tamano
    OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT
    conteo.total,
    resumen.datos,
    COALESCE(jsonb_agg(to_jsonb(pagina) ORDER BY pagina.fecha DESC,
      pagina.colaborador_nombre, pagina.id)
      FILTER (WHERE pagina.id IS NOT NULL), '[]'::jsonb)
  INTO v_total, v_resumen, v_items
  FROM conteo
  CROSS JOIN resumen
  LEFT JOIN pagina ON true
  GROUP BY conteo.total, resumen.datos;

  RETURN jsonb_build_object(
    'items', COALESCE(v_items, '[]'::jsonb),
    'resumen', COALESCE(v_resumen, '{}'::jsonb),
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
