-- 132. Referidos: filtros independientes sobre SQL128; preserva RPC anterior.
-- Preparado para desarrollo; instalar solo tras aprobación.
BEGIN;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_referidos_filtrados(p_id bigint DEFAULT NULL::bigint, p_id_colaborador_referente bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_estado_referido character varying DEFAULT NULL::character varying, p_fecha_desde date DEFAULT NULL::date, p_fecha_hasta date DEFAULT NULL::date, p_busqueda character varying DEFAULT NULL::character varying, p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50, p_documento_cliente text DEFAULT NULL, p_nombre_cliente text DEFAULT NULL, p_colaborador text DEFAULT NULL)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO pg_catalog, public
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
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  WITH base AS (
    SELECT
      r.*,
      public.f_private_compensacion_referido_match(r.id) AS coincidencia,
      ev.estado_evento,
      ev.periodo_imputacion,
      ev.fecha_actualizacion AS version_evento,
      (ev.datos->'declaracion_referido'->>'monto')::numeric AS monto_declarado,
      ev.datos->'declaracion_referido'->>'banco' AS banco_declarado,
      CASE WHEN r.estado_referido='VALIDADO' THEN COALESCE((SELECT sum(ro.importe_comision)
        FROM public.tb_compensacion_referido_operacion ro JOIN public.tb_compensacion_evento e ON e.id=ro.id_evento
        WHERE ro.id_referido=r.id AND e.estado_evento IN ('APROBADO','LIQUIDADO')),0) ELSE ev.importe_aprobado END AS importe_aprobado,
      ev.id_regla_aplicada,
      ev.id_sucursal_origen,
      ev.id_usuario_registra,
      s.nombre AS sucursal_nombre,
      c.nombre_completo AS referente_nombre,
      c.numero_documento AS referente_documento,
      cl.nombre AS cliente_nombre_actual,
      cl.numero_documento AS cliente_documento_actual,
      (SELECT count(*) FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
        WHERE t.categoria='REFERIDO' AND e.datos->>'id_referido'=r.id::text AND e.estado_evento='PENDIENTE') AS efectivizaciones_pendientes,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(ro) ORDER BY ro.fecha_operacion_snapshot, ro.id)
        FROM public.tb_compensacion_referido_operacion ro
        WHERE ro.id_referido = r.id
      ), '[]'::jsonb) AS operaciones
    FROM public.tb_compensacion_referido r
    JOIN public.tb_compensacion_evento ev ON ev.id = r.id_evento
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    JOIN public.tb_compensacion_colaborador c ON c.id = r.id_colaborador_referente
    JOIN public.tb_cliente cl ON cl.id = r.id_cliente
    LEFT JOIN public.tb_sucursal s ON s.id = ev.id_sucursal_origen
    WHERE public.f_private_compensacion_equipo_visible(v_contexto,r.id_colaborador_referente,(r.fecha_referencia AT TIME ZONE 'America/Lima')::date)
      AND te.categoria = 'REFERIDO'
      AND (p_id IS NULL OR r.id = p_id)
      AND (
        p_id_colaborador_referente IS NULL
        OR r.id_colaborador_referente = p_id_colaborador_referente
      )
      AND (p_id_sucursal IS NULL OR ev.id_sucursal_origen = p_id_sucursal)
      AND (
        p_estado_referido IS NULL
        OR r.estado_referido = UPPER(TRIM(p_estado_referido))
      )
      AND (p_fecha_desde IS NULL OR (r.fecha_referencia AT TIME ZONE 'America/Lima')::date >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR (r.fecha_referencia AT TIME ZONE 'America/Lima')::date <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR r.nombre_referido_snapshot ILIKE '%' || TRIM(p_busqueda) || '%'
        OR r.documento_referido_snapshot = btrim(p_busqueda)
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento = btrim(p_busqueda)
      )
      AND (NULLIF(btrim(p_documento_cliente),'') IS NULL OR r.documento_referido_snapshot = btrim(p_documento_cliente))
      AND (NULLIF(btrim(p_nombre_cliente),'') IS NULL OR r.nombre_referido_snapshot ILIKE '%' || btrim(p_nombre_cliente) || '%')
      AND (NULLIF(btrim(p_colaborador),'') IS NULL OR c.nombre_completo ILIKE '%' || btrim(p_colaborador) || '%' OR c.numero_documento = btrim(p_colaborador))
      AND (
        v_alcance = 'GLOBAL'
        OR (
          v_alcance = 'PROPIO'
          AND r.id_colaborador_referente = v_id_colaborador_actor
        )
        OR (
          v_alcance = 'SEDE'
          AND (
            ev.id_sucursal_origen = v_id_sucursal_alcance
            OR EXISTS (
              SELECT 1
              FROM public.tb_compensacion_asignacion a
              WHERE a.id_colaborador = r.id_colaborador_referente
                AND a.id_sucursal = v_id_sucursal_alcance
                AND a.fecha_inicio <= r.fecha_referencia::date
                AND (a.fecha_fin IS NULL OR a.fecha_fin >= r.fecha_referencia::date)
            )
          )
        )
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'pendientes', COUNT(*) FILTER (WHERE estado_referido = 'PENDIENTE'),
      'validados', COUNT(*) FILTER (WHERE estado_referido = 'VALIDADO'),
      'rechazados', COUNT(*) FILTER (WHERE estado_referido = 'RECHAZADO'),
      'anulados', COUNT(*) FILTER (WHERE estado_referido = 'ANULADO'),
      'efectivizaciones_pendientes', COALESCE(SUM(efectivizaciones_pendientes),0),
      'importe_validado', COALESCE(SUM(importe_aprobado) FILTER (
        WHERE estado_referido = 'VALIDADO'
      ), 0)
    ) AS datos
    FROM base
  ), pagina AS (
    SELECT * FROM base
    ORDER BY fecha_referencia DESC, id DESC
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT conteo.total, resumen.datos,
         COALESCE(
           jsonb_agg(to_jsonb(pagina) ORDER BY pagina.fecha_referencia DESC, pagina.id DESC)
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
$function$;

REVOKE ALL ON FUNCTION public.f_get_compensacion_referidos_filtrados(bigint,bigint,bigint,character varying,date,date,character varying,integer,integer,text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_referidos_filtrados(bigint,bigint,bigint,character varying,date,date,character varying,integer,integer,text,text,text) TO authenticated;
NOTIFY pgrst, 'reload schema';
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_get_compensacion_referidos_filtrados')
ORDER BY n.nspname, p.proname;
