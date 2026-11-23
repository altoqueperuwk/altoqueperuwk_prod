CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_solicitud(p_id bigint DEFAULT NULL::bigint, p_id_colaborador bigint DEFAULT NULL::bigint, p_estado_solicitud character varying DEFAULT NULL::character varying, p_fecha_desde date DEFAULT NULL::date, p_fecha_hasta date DEFAULT NULL::date, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50)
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
  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'CONSULTAR'
  );
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(
    v_contexto ->> 'id_colaborador',
    ''
  )::bigint;
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  WITH base AS (
    SELECT
      so.*,
      so.id_usuario_solicita = (v_contexto ->> 'id_usuario')::bigint AS es_solicitud_propia,
      (COALESCE((v_contexto ->> 'es_super_admin')::boolean,false) OR (v_alcance='SEDE' AND so.id_colaborador IS DISTINCT FROM v_id_colaborador_actor
        AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=so.id_colaborador AND u.id_rol NOT IN (1,3))))
        AND so.id_usuario_solicita <> (v_contexto ->> 'id_usuario')::bigint AS puede_resolver,
      aj.fecha,
      aj.entrada_real,
      aj.salida_real,
      aj.estado_dia,
      aj.version AS jornada_version,
      c.nombre_completo AS colaborador_nombre,
      c.numero_documento AS colaborador_documento,
      a.id_sucursal,
      s.nombre AS sucursal_nombre,
      us.nombre AS usuario_solicita_nombre,
      ur.nombre AS usuario_resuelve_nombre
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    JOIN public.tb_compensacion_colaborador c ON c.id = so.id_colaborador
    JOIN public.tb_compensacion_asignacion a ON a.id = aj.id_asignacion
    JOIN public.tb_sucursal s ON s.id = a.id_sucursal
    JOIN public.tb_usuario us ON us.id = so.id_usuario_solicita
    LEFT JOIN public.tb_usuario ur ON ur.id = so.id_usuario_resuelve
    WHERE (p_id IS NULL OR so.id = p_id)
      AND (p_id_colaborador IS NULL OR so.id_colaborador = p_id_colaborador)
      AND (
        p_estado_solicitud IS NULL
        OR so.estado_solicitud = UPPER(TRIM(p_estado_solicitud))
      )
      AND (p_fecha_desde IS NULL OR aj.fecha >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR aj.fecha <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
        OR so.motivo ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'SEDE' AND a.id_sucursal = v_id_sucursal_alcance
          AND public.f_private_compensacion_equipo_visible(v_contexto,so.id_colaborador,aj.fecha))
        OR (v_alcance = 'PROPIO' AND so.id_colaborador = v_id_colaborador_actor)
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'pendientes', COUNT(*) FILTER (WHERE estado_solicitud = 'PENDIENTE'),
      'aprobadas', COUNT(*) FILTER (WHERE estado_solicitud = 'APROBADA'),
      'rechazadas', COUNT(*) FILTER (WHERE estado_solicitud = 'RECHAZADA'),
      'anuladas', COUNT(*) FILTER (WHERE estado_solicitud = 'ANULADA')
    ) AS datos
    FROM base
  ), pagina AS (
    SELECT *
    FROM base
    ORDER BY fecha_solicitud DESC, id DESC
    LIMIT v_tamano
    OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT
    conteo.total,
    resumen.datos,
    COALESCE(
      jsonb_agg(to_jsonb(pagina) ORDER BY pagina.fecha_solicitud DESC, pagina.id DESC)
        FILTER (WHERE pagina.id IS NOT NULL),
      '[]'::jsonb
    )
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
