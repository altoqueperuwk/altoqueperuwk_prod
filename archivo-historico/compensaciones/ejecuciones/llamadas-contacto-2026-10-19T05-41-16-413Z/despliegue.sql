-- Revisar respaldo y ejecutar expresamente en el destino autorizado.
BEGIN;
CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_evento(
  p_id bigint DEFAULT NULL,
  p_categoria character varying DEFAULT NULL,
  p_estado_evento character varying DEFAULT NULL,
  p_id_tipo_evento bigint DEFAULT NULL,
  p_id_colaborador bigint DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL,
  p_fecha_desde date DEFAULT NULL,
  p_fecha_hasta date DEFAULT NULL,
  p_busqueda character varying DEFAULT NULL,
  p_pagina integer DEFAULT 1,
  p_tamano_pagina integer DEFAULT 50
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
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
  IF p_categoria='LLAMADA' THEN
    v_contexto:=public.f_private_compensacion_llamada_contexto('CONSULTAR');
  ELSIF p_id IS NOT NULL THEN
    v_contexto:=public.f_private_compensacion_evento_contexto(
      (SELECT id_tipo_evento FROM public.tb_compensacion_evento WHERE id=p_id),'CONSULTAR');
  ELSIF p_id_tipo_evento IS NOT NULL THEN
    v_contexto:=public.f_private_compensacion_evento_contexto(p_id_tipo_evento,'CONSULTAR');
  ELSIF p_categoria IS NOT NULL THEN
    v_contexto:=public.f_private_compensacion_contexto((CASE upper(btrim(p_categoria))
      WHEN 'CALIFICACION' THEN 'CALIFICACIONES' WHEN 'TARJETA_TERCERO' THEN 'TARJETAS'
      WHEN 'REFERIDO' THEN 'REFERIDOS' ELSE 'EVIDENCIAS' END)::varchar,'CONSULTAR');
  ELSE
    v_contexto := public.f_private_compensacion_contexto('EVIDENCIAS', 'CONSULTAR');
  END IF;
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  WITH base AS (
    SELECT
      ev.*,
      te.codigo AS tipo_codigo,
      te.nombre AS tipo_nombre,
      te.categoria,
      co.codigo AS concepto_codigo,
      co.nombre AS concepto_nombre,
      cb.nombre_completo AS beneficiario_nombre,
      cb.numero_documento AS beneficiario_documento,
      cr.nombre_completo AS responsable_nombre,
      so.nombre AS sucursal_origen_nombre,
      sr.nombre AS sucursal_responsable_nombre,
      ur.nombre AS usuario_registra_nombre,
      COALESCE((
        SELECT jsonb_agg(to_jsonb(ref) ORDER BY ref.id)
        FROM public.tb_compensacion_evento_referencia ref
        WHERE ref.id_evento = ev.id
      ), '[]'::jsonb) AS referencias,
      COALESCE((
        SELECT jsonb_agg(
          to_jsonb(rev) || jsonb_build_object('usuario_revisor_nombre', uv.nombre)
          ORDER BY rev.numero_paso
        )
        FROM public.tb_compensacion_evento_revision rev
        JOIN public.tb_usuario uv ON uv.id = rev.id_usuario_revisor
        WHERE rev.id_evento = ev.id
      ), '[]'::jsonb) AS revisiones
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    LEFT JOIN public.tb_compensacion_concepto co ON co.id = te.id_concepto
    LEFT JOIN public.tb_compensacion_colaborador cb ON cb.id = ev.id_colaborador_beneficiario
    LEFT JOIN public.tb_compensacion_colaborador cr ON cr.id = ev.id_colaborador_responsable
    LEFT JOIN public.tb_sucursal so ON so.id = ev.id_sucursal_origen
    LEFT JOIN public.tb_sucursal sr ON sr.id = ev.id_sucursal_responsable
    JOIN public.tb_usuario ur ON ur.id = ev.id_usuario_registra
    WHERE te.categoria IN ('CALIFICACION', 'LLAMADA', 'TARJETA_TERCERO', 'REFERIDO', 'OTRO')
      AND (p_id IS NULL OR ev.id = p_id)
      AND (p_id_tipo_evento IS NULL OR ev.id_tipo_evento = p_id_tipo_evento)
      AND (p_categoria IS NULL OR te.categoria = UPPER(TRIM(p_categoria)))
      AND (p_estado_evento IS NULL OR ev.estado_evento = UPPER(TRIM(p_estado_evento)))
      AND (
        p_id_colaborador IS NULL
        OR ev.id_colaborador_beneficiario = p_id_colaborador
        OR ev.id_colaborador_responsable = p_id_colaborador
      )
      AND (
        p_id_sucursal IS NULL
        OR ev.id_sucursal_origen = p_id_sucursal
        OR ev.id_sucursal_responsable = p_id_sucursal
      )
      AND (p_fecha_desde IS NULL OR (ev.fecha_evento AT TIME ZONE 'America/Lima')::date >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR (ev.fecha_evento AT TIME ZONE 'America/Lima')::date <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR te.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.titulo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.descripcion ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.datos->>'cliente_documento' ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.datos->>'cliente_nombre' ILIKE '%' || TRIM(p_busqueda) || '%'
        OR cb.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR cb.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
        OR (te.categoria='LLAMADA' AND (ur.nombre ILIKE '%' || TRIM(p_busqueda) || '%' OR ur.username ILIKE '%' || TRIM(p_busqueda) || '%'))
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (
          v_alcance = 'PROPIO'
          AND v_id_colaborador_actor IN (
            ev.id_colaborador_beneficiario,
            ev.id_colaborador_responsable
          )
        )
        OR (
          v_alcance = 'SEDE'
          AND (
            v_id_sucursal_alcance IN (
              ev.id_sucursal_origen,
              ev.id_sucursal_responsable
            )
            OR EXISTS (
              SELECT 1
              FROM public.tb_compensacion_asignacion a
              WHERE a.id_colaborador IN (
                  ev.id_colaborador_beneficiario,
                  ev.id_colaborador_responsable
                )
                AND a.id_sucursal = v_id_sucursal_alcance
                AND a.fecha_inicio <= ev.fecha_evento::date
                AND (a.fecha_fin IS NULL OR a.fecha_fin >= ev.fecha_evento::date)
            )
          )
        )
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'borradores', COUNT(*) FILTER (WHERE estado_evento = 'BORRADOR'),
      'pendientes', COUNT(*) FILTER (WHERE estado_evento = 'PENDIENTE'),
      'aprobados', COUNT(*) FILTER (WHERE estado_evento = 'APROBADO'),
      'rechazados', COUNT(*) FILTER (WHERE estado_evento = 'RECHAZADO'),
      'anulados', COUNT(*) FILTER (WHERE estado_evento = 'ANULADO'),
      'importe_aprobado', COALESCE(SUM(importe_aprobado) FILTER (
        WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')
      ), 0)
    ) AS datos
    FROM base
  ), pagina AS (
    SELECT * FROM base
    ORDER BY fecha_evento DESC, id DESC
    LIMIT v_tamano OFFSET (v_pagina - 1) * v_tamano
  )
  SELECT conteo.total, resumen.datos,
         COALESCE(
           jsonb_agg(to_jsonb(pagina) ORDER BY pagina.fecha_evento DESC, pagina.id DESC)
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
$$;
-- Registro de llamada + celular opcional del cliente, en la misma transacción.
-- Dependencias: 02, 27 y 37 vigentes. Sin cambios estructurales ni tarifas.
-- Conserva la firma original de f_post_compensacion_llamada_registrar para otros clientes.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada_contacto(
  p_dni varchar,
  p_nombre varchar,
  p_clave uuid,
  p_celular text DEFAULT NULL,
  p_id_colaborador bigint DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth
AS $$
DECLARE
  v_ctx jsonb;
  v_key text;
  v_phone text := nullif(btrim(p_celular),'');
  v_old public.tb_compensacion_evento%ROWTYPE;
  v_result jsonb;
  v_cliente bigint;
BEGIN
  v_ctx:=public.f_private_compensacion_llamada_contexto('REGISTRAR');
  IF v_phone IS NOT NULL AND v_phone !~ '^[0-9]{7,15}$' THEN
    RAISE EXCEPTION 'Ingresa un celular de 7 a 15 digitos o dejalo vacio';
  END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_key:='LLAMADA:'||(v_ctx->>'id_usuario')||':'||p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_key,0));
  SELECT * INTO v_old FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=v_key;
  -- La RPC existente valida identidad, beneficiario, sede, DNI, nombre e
  -- idempotencia, crea/actualiza tb_cliente y envía la llamada a revisión.
  v_result:=public.f_post_compensacion_llamada_registrar(p_dni,p_nombre,p_clave,p_id_colaborador);
  IF v_old.id IS NOT NULL THEN
    IF nullif(v_old.datos->>'cliente_celular','') IS DISTINCT FROM v_phone THEN
      RAISE EXCEPTION 'La clave ya corresponde a otra llamada o celular';
    END IF;
    RETURN v_result;
  END IF;
  SELECT ref.id_cliente INTO v_cliente FROM public.tb_compensacion_evento_referencia ref
  WHERE ref.id_evento=(v_result->>'id')::bigint AND ref.tipo_referencia='CLIENTE' ORDER BY ref.id LIMIT 1;
  IF v_cliente IS NULL THEN RAISE EXCEPTION 'No se pudo vincular el cliente de la llamada'; END IF;
  -- Vacío significa no informado: no elimina un celular existente.
  IF v_phone IS NOT NULL THEN
    PERFORM public.f_patch_tb_cliente(p_id=>v_cliente,p_celular=>v_phone::bigint);
  END IF;
  UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('cliente_celular',v_phone)
  WHERE id=(v_result->>'id')::bigint;
  RETURN v_result;
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_llamada_contacto(varchar,varchar,uuid,text,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_llamada_contacto(varchar,varchar,uuid,text,bigint) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_compensacion_llamada_contacto')
ORDER BY n.nspname,p.proname;

NOTIFY pgrst,'reload schema';
COMMIT;
