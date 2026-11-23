-- 135. Atención Calificada: filtros independientes sobre la consulta vigente.
-- Mantiene la RPC anterior y las reglas de alcance, revisión y cálculo.
BEGIN;

CREATE FUNCTION public.f_get_compensacion_calificaciones_filtradas(
  p_busqueda character varying DEFAULT NULL,
  p_id_asesor bigint DEFAULT NULL,
  p_estrellas integer DEFAULT NULL,
  p_estado character varying DEFAULT NULL,
  p_desde date DEFAULT NULL,
  p_hasta date DEFAULT NULL,
  p_pagina integer DEFAULT 1,
  p_tamano integer DEFAULT 20,
  p_documento_cliente text DEFAULT NULL,
  p_nombre_cliente text DEFAULT NULL,
  p_colaborador text DEFAULT NULL,
  p_comentario text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $function$
DECLARE
  v_contexto jsonb;
  v_policy jsonb;
  v_configurar boolean;
  v_result jsonb;
  v_page integer := greatest(coalesce(p_pagina, 1), 1);
  v_size integer := least(greatest(coalesce(p_tamano, 20), 1), 100);
BEGIN
  v_contexto := public.f_private_compensacion_contexto('CALIFICACIONES', 'CONSULTAR');
  IF p_estrellas IS NOT NULL AND p_estrellas NOT BETWEEN 1 AND 5 THEN
    RAISE EXCEPTION 'Estrellas entre 1 y 5';
  END IF;
  IF p_desde > p_hasta THEN
    RAISE EXCEPTION 'Rango de fechas inválido';
  END IF;

  SELECT coalesce(configuracion->'validez_calificacion', '{"dni_obligatorio":true,"comentario_obligatorio":false,"asesor_obligatorio":false}'::jsonb)
  INTO v_policy
  FROM public.tb_compensacion_evento_tipo
  WHERE codigo = 'CALIFICACION_PRESENCIAL';
  v_configurar := coalesce((v_contexto->>'es_super_admin')::boolean, false);

  WITH visibles AS MATERIALIZED (
    SELECT ev.*, cb.nombre_completo beneficiario_nombre, cb.numero_documento beneficiario_documento,
      so.nombre sucursal_origen_nombre, ur.nombre usuario_registra_nombre,
      te.codigo tipo_codigo, te.nombre tipo_nombre, te.categoria, co.nombre concepto_nombre,
      public.f_private_compensacion_calificacion_valida(ev.datos, ev.descripcion, ev.id_colaborador_beneficiario,
        ev.criterios_validacion_snapshot->'validez_calificacion') valida
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    LEFT JOIN public.tb_compensacion_colaborador cb ON cb.id = ev.id_colaborador_beneficiario
    LEFT JOIN public.tb_sucursal so ON so.id = ev.id_sucursal_origen
    LEFT JOIN public.tb_compensacion_concepto co ON co.id = te.id_concepto
    JOIN public.tb_usuario ur ON ur.id = ev.id_usuario_registra
    WHERE (public.f_private_compensacion_equipo_visible(v_contexto,
        coalesce(ev.id_colaborador_beneficiario, ev.id_colaborador_responsable),
        (ev.fecha_evento AT TIME ZONE 'America/Lima')::date)
        OR coalesce((v_contexto->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario, ev.id_colaborador_responsable), false))
      AND te.codigo IN ('CALIFICACION_PRESENCIAL', 'REGISTRO_PRESENCIAL')
      AND (v_contexto->>'alcance' = 'GLOBAL'
        OR (v_contexto->>'alcance' = 'PROPIO' AND (v_contexto->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario, ev.id_colaborador_responsable))
        OR (v_contexto->>'alcance' = 'SEDE' AND ((v_contexto->>'id_sucursal_alcance')::bigint IN(ev.id_sucursal_origen, ev.id_sucursal_responsable)
          OR EXISTS (
            SELECT 1
            FROM public.tb_compensacion_asignacion a
            WHERE a.id_colaborador IN(ev.id_colaborador_beneficiario, ev.id_colaborador_responsable)
              AND a.id_sucursal = (v_contexto->>'id_sucursal_alcance')::bigint
              AND a.fecha_inicio <= (ev.fecha_evento AT TIME ZONE 'America/Lima')::date
              AND (a.fecha_fin IS NULL OR a.fecha_fin >= (ev.fecha_evento AT TIME ZONE 'America/Lima')::date)
          ))))
  ), asesores AS (
    SELECT DISTINCT id_colaborador_beneficiario id, beneficiario_nombre nombre
    FROM visibles
    WHERE id_colaborador_beneficiario IS NOT NULL
  ), filtradas AS MATERIALIZED (
    SELECT *
    FROM visibles
    WHERE (p_id_asesor IS NULL OR id_colaborador_beneficiario = p_id_asesor)
      AND (p_estrellas IS NULL OR datos->>'estrellas' = p_estrellas::text)
      AND (p_desde IS NULL OR (fecha_evento AT TIME ZONE 'America/Lima')::date >= p_desde)
      AND (p_hasta IS NULL OR (fecha_evento AT TIME ZONE 'America/Lima')::date <= p_hasta)
      AND (p_busqueda IS NULL OR beneficiario_nombre ILIKE '%' || btrim(p_busqueda) || '%'
        OR datos->>'cliente_documento' ILIKE '%' || btrim(p_busqueda) || '%' OR descripcion ILIKE '%' || btrim(p_busqueda) || '%')
      AND (NULLIF(btrim(p_documento_cliente), '') IS NULL OR datos->>'cliente_documento' = btrim(p_documento_cliente))
      AND (NULLIF(btrim(p_nombre_cliente), '') IS NULL OR datos->>'cliente_nombre' ILIKE '%' || btrim(p_nombre_cliente) || '%')
      AND (NULLIF(btrim(p_colaborador), '') IS NULL OR beneficiario_nombre ILIKE '%' || btrim(p_colaborador) || '%'
        OR beneficiario_documento = btrim(p_colaborador))
      AND (NULLIF(btrim(p_comentario), '') IS NULL OR descripcion ILIKE '%' || btrim(p_comentario) || '%'
        OR titulo ILIKE '%' || btrim(p_comentario) || '%')
      AND (p_estado IS NULL OR (p_estado = 'NO_VALIDA' AND NOT valida)
        OR (p_estado = 'APROBADO' AND estado_evento IN ('APROBADO', 'LIQUIDADO')) OR estado_evento = p_estado)
  ), ranking AS (
    SELECT id_colaborador_beneficiario id, beneficiario_nombre nombre, count(*) cantidad
    FROM filtradas
    WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')
    GROUP BY id_colaborador_beneficiario, beneficiario_nombre
    ORDER BY cantidad DESC, beneficiario_nombre, id_colaborador_beneficiario
    LIMIT 10
  ), distribucion AS (
    SELECT s estrellas, count(f.id) cantidad
    FROM generate_series(1, 5) s
    LEFT JOIN filtradas f ON f.datos->>'estrellas' = s::text
    GROUP BY s
  ), pagina AS (
    SELECT * FROM filtradas
    ORDER BY fecha_evento DESC, id DESC
    LIMIT v_size OFFSET (v_page - 1) * v_size
  )
  SELECT jsonb_build_object(
    'politica', v_policy,
    'puede_configurar', v_configurar,
    'puede_administrar', coalesce((v_contexto->>'es_super_admin')::boolean, false),
    'asesores', coalesce((SELECT jsonb_agg(to_jsonb(a) ORDER BY nombre, id) FROM asesores a), '[]'::jsonb),
    'ranking', coalesce((SELECT jsonb_agg(to_jsonb(r) ORDER BY cantidad DESC, nombre, id) FROM ranking r), '[]'::jsonb),
    'distribucion', (SELECT jsonb_agg(to_jsonb(d) ORDER BY estrellas DESC) FROM distribucion d),
    'total', (SELECT count(*) FROM filtradas),
    'pagina', v_page,
    'tamano_pagina', v_size,
    'total_paginas', (SELECT ceil(count(*)::numeric / v_size)::integer FROM filtradas),
    'resumen', (SELECT jsonb_build_object(
      'pendientes', count(*) FILTER (WHERE estado_evento = 'PENDIENTE'),
      'aprobados', count(*) FILTER (WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')),
      'no_validas', count(*) FILTER (WHERE NOT valida),
      'importe_aprobado', coalesce(sum(importe_aprobado) FILTER (WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')), 0)
    ) FROM filtradas),
    'items', coalesce((
      SELECT jsonb_agg(to_jsonb(p) || jsonb_build_object(
        'referencias', coalesce((SELECT jsonb_agg(to_jsonb(ref)) FROM public.tb_compensacion_evento_referencia ref WHERE ref.id_evento = p.id), '[]'::jsonb),
        'revisiones', coalesce((SELECT jsonb_agg(to_jsonb(rev) || jsonb_build_object('usuario_revisor_nombre', u.nombre) ORDER BY numero_paso)
          FROM public.tb_compensacion_evento_revision rev
          JOIN public.tb_usuario u ON u.id = rev.id_usuario_revisor
          WHERE rev.id_evento = p.id), '[]'::jsonb))
        ORDER BY p.fecha_evento DESC, p.id DESC)
      FROM pagina p), '[]'::jsonb)
  ) INTO v_result;
  RETURN v_result;
END;
$function$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_calificaciones_filtradas(character varying, bigint, integer, character varying, date, date, integer, integer, text, text, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_calificaciones_filtradas(character varying, bigint, integer, character varying, date, date, integer, integer, text, text, text, text) TO authenticated, service_role;
NOTIFY pgrst, 'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_compensacion_calificaciones_filtradas')
ORDER BY n.nspname, p.proname;
