CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_marcacion(p_id_carga bigint, p_estado_validacion character varying DEFAULT NULL::character varying, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50)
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

  WITH base AS (
    SELECT
      m.*,
      c.nombre_completo AS colaborador_nombre,
      c.numero_documento AS colaborador_documento
    FROM public.tb_asistencia_marcacion m
    JOIN public.tb_asistencia_carga carga ON carga.id = m.id_carga
    LEFT JOIN public.tb_compensacion_colaborador c ON c.id = m.id_colaborador
    WHERE m.id_carga = p_id_carga
      AND (
        p_estado_validacion IS NULL
        OR m.estado_validacion = UPPER(TRIM(p_estado_validacion))
      )
      AND (
        p_busqueda IS NULL
        OR COALESCE(c.nombre_completo, m.nombre_origen, '')
           ILIKE '%' || TRIM(p_busqueda) || '%'
        OR COALESCE(c.numero_documento, m.documento_origen, '')
           ILIKE '%' || TRIM(p_busqueda) || '%'
        OR COALESCE(m.codigo_huellero, '') ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (
          v_alcance = 'PROPIO'
          AND m.id_colaborador = v_id_colaborador_actor
        )
        OR (
          v_alcance = 'SEDE' AND public.f_private_compensacion_equipo_visible(v_contexto,m.id_colaborador,(m.fecha_hora_marcacion AT TIME ZONE carga.zona_horaria)::date)
          AND EXISTS (
            SELECT 1
            FROM public.tb_compensacion_asignacion a
            WHERE a.id_colaborador = m.id_colaborador
              AND a.id_sucursal = v_id_sucursal_alcance
              AND a.fecha_inicio <= COALESCE(
                (m.fecha_hora_marcacion AT TIME ZONE carga.zona_horaria)::date,
                CURRENT_DATE
              )
              AND (
                a.fecha_fin IS NULL
                OR a.fecha_fin >= COALESCE(
                  (m.fecha_hora_marcacion AT TIME ZONE carga.zona_horaria)::date,
                  CURRENT_DATE
                )
              )
          )
        )
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), pagina AS (
    SELECT *
    FROM base
    ORDER BY numero_fila, id
    LIMIT v_tamano
    OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT
    conteo.total,
    COALESCE(jsonb_agg(to_jsonb(pagina) ORDER BY pagina.numero_fila, pagina.id)
      FILTER (WHERE pagina.id IS NOT NULL), '[]'::jsonb)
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
