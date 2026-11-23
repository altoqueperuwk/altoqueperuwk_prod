-- Jefatura, bloque 2. Requiere SQL82/83. No altera tablas, tarifas ni pagos.

CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_validar_alcance(
  p_id_evento bigint,
  p_accion character varying,
  p_bloquear boolean DEFAULT false
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_periodo_bloqueado date;
BEGIN
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE ev.id=p_id_evento AND t.categoria='LLAMADA') THEN
    v_contexto:=public.f_private_compensacion_llamada_contexto(p_accion);
  ELSE
    v_contexto := public.f_private_compensacion_evento_contexto(
      (SELECT id_tipo_evento FROM public.tb_compensacion_evento WHERE id=p_id_evento), p_accion);
  END IF;
  IF COALESCE(p_bloquear, false) THEN
    -- Mismo orden que Cierres: periodo antes del evento, evitando inversion de locks.
    SELECT periodo_imputacion INTO v_periodo_bloqueado
    FROM public.tb_compensacion_evento WHERE id=p_id_evento;
    PERFORM pe.id FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo=v_periodo_bloqueado ORDER BY pe.id FOR UPDATE;
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento
    FOR UPDATE;
    IF v_evento.periodo_imputacion IS DISTINCT FROM v_periodo_bloqueado THEN
      RAISE EXCEPTION 'El periodo del evento cambio durante la revision. Intente nuevamente';
    END IF;
  ELSE
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento;
  END IF;

  IF v_evento.id IS NULL THEN
    RAISE EXCEPTION 'El evento de compensacion no existe';
  END IF;

  IF upper(btrim(p_accion)) IN ('REGISTRAR','APROBAR') AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_tipo t WHERE t.id=v_evento.id_tipo_evento AND t.codigo='BONO_PUNTUALIDAD'
  ) THEN
    RAISE EXCEPTION 'El bono de puntualidad se calcula automaticamente desde Asistencia';
  END IF;

  IF EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo
    WHERE id=v_evento.id_tipo_evento AND codigo='PROPUESTA_INNOVACION') THEN
    PERFORM public.f_private_compensacion_innovacion_actor(v_evento, v_contexto, p_accion);
  END IF;

  -- Jefatura revisa la primera operacion del equipo; adicionales y reversas son administrativos.
  -- Se aplica tambien a RPC genericas para impedir saltarse la pantalla especializada.
  IF upper(btrim(p_accion)) IN ('APROBAR','REVISAR')
     AND NOT COALESCE((v_contexto->>'es_super_admin')::boolean,false)
     AND v_evento.datos ? 'id_referido'
     AND EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo t
       WHERE t.id=v_evento.id_tipo_evento AND t.categoria='REFERIDO') THEN
    RAISE EXCEPTION 'Las operaciones adicionales del referido requieren Administracion';
  END IF;

  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(
    v_contexto ->> 'id_colaborador',
    ''
  )::bigint;
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,coalesce(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable),(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date) THEN
    IF NOT coalesce(v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable),false) THEN
      RAISE EXCEPTION 'El registro no pertenece a su equipo vigente';
    END IF;
  END IF;
  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('REGISTRAR','EDITAR')
    AND v_evento.id_usuario_registra IS DISTINCT FROM (v_contexto->>'id_usuario')::bigint
    AND v_evento.id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede modificar registros propios; la supervision no concede edicion del equipo';
  END IF;
  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('APROBAR','REVISAR') THEN
    IF v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable) OR v_evento.id_usuario_registra=(v_contexto->>'id_usuario')::bigint THEN
      RAISE EXCEPTION 'Jefatura no puede resolver ingresos propios ni registros que ella misma creo';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN public.tb_usuario u ON u.id=c.id_usuario
      WHERE a.id_colaborador=v_evento.id_colaborador_beneficiario AND a.id_sucursal=v_id_sucursal_alcance
        AND u.id_rol=4 AND a.fecha_inicio<=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date)) THEN
      RAISE EXCEPTION 'Jefatura solo puede resolver registros del personal ATC de su sede';
    END IF;
  END IF;

  IF v_alcance = 'PROPIO'
     AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_beneficiario
     AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo puede acceder a sus propios eventos';
  END IF;

  IF v_alcance = 'SEDE'
     AND v_evento.id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance
     AND v_evento.id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance
     AND NOT EXISTS (
       SELECT 1
       FROM public.tb_compensacion_asignacion a
       WHERE a.id_colaborador IN (
           v_evento.id_colaborador_beneficiario,
           v_evento.id_colaborador_responsable
         )
         AND a.id_sucursal = v_id_sucursal_alcance
         AND a.fecha_inicio <= v_evento.fecha_evento::date
         AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_evento.fecha_evento::date)
     ) THEN
    RAISE EXCEPTION 'El evento no pertenece a su sede autorizada';
  END IF;

  RETURN v_contexto || jsonb_build_object(
    'id_evento', v_evento.id,
    'estado_evento', v_evento.estado_evento
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_evidencia_colaboradores()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb;
BEGIN
  ctx:=public.f_private_compensacion_contexto('CATALOGO_EVIDENCIAS','CONSULTAR');
  RETURN coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'id_usuario',c.id_usuario,'nombre_completo',c.nombre_completo,
    'numero_documento',c.numero_documento) ORDER BY c.nombre_completo,c.id)
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado e ON e.id=c.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE public.f_private_compensacion_equipo_visible(ctx,c.id,(now() AT TIME ZONE 'America/Lima')::date) AND (ctx->>'alcance'='GLOBAL'
      OR (ctx->>'alcance'='PROPIO' AND c.id=(ctx->>'id_colaborador')::bigint)
      OR (ctx->>'alcance'='SEDE' AND EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
        JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
        WHERE a.id_colaborador=c.id AND a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint
          AND a.fecha_inicio<=CURRENT_DATE AND (a.fecha_fin IS NULL OR a.fecha_fin>=CURRENT_DATE))))
  ),'[]'::jsonb);
END;
$$;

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
    WHERE (public.f_private_compensacion_equipo_visible(v_contexto,coalesce(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable),(ev.fecha_evento AT TIME ZONE 'America/Lima')::date) OR coalesce((v_contexto->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable),false))
      AND te.categoria IN ('CALIFICACION', 'LLAMADA', 'TARJETA_TERCERO', 'REFERIDO', 'OTRO')
      AND (te.codigo<>'PROPUESTA_INNOVACION' OR COALESCE((v_contexto->>'es_super_admin')::boolean,false)
        OR ev.id_colaborador_beneficiario=v_id_colaborador_actor)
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
          AND (tipo_codigo<>'PROPUESTA_INNOVACION' OR public.f_private_compensacion_innovacion_comprobada(id))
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
           jsonb_agg((to_jsonb(pagina) || CASE WHEN pagina.tipo_codigo='PROPUESTA_INNOVACION'
             AND NOT public.f_private_compensacion_innovacion_comprobada(pagina.id)
             THEN jsonb_build_object('importe_aprobado',NULL) ELSE '{}'::jsonb END)
             ORDER BY pagina.fecha_evento DESC, pagina.id DESC)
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

CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificaciones(
  p_busqueda varchar DEFAULT NULL,p_id_asesor bigint DEFAULT NULL,p_estrellas integer DEFAULT NULL,
  p_estado varchar DEFAULT NULL,p_desde date DEFAULT NULL,p_hasta date DEFAULT NULL,
  p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_contexto jsonb; v_policy jsonb; v_configurar boolean; v_result jsonb;
  v_page integer:=greatest(coalesce(p_pagina,1),1); v_size integer:=least(greatest(coalesce(p_tamano,20),1),100);
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('CALIFICACIONES','CONSULTAR');
  IF p_estrellas IS NOT NULL AND p_estrellas NOT BETWEEN 1 AND 5 THEN RAISE EXCEPTION 'Estrellas entre 1 y 5'; END IF;
  IF p_desde>p_hasta THEN RAISE EXCEPTION 'Rango de fechas inválido'; END IF;
  SELECT coalesce(configuracion->'validez_calificacion','{"dni_obligatorio":true,"comentario_obligatorio":false,"asesor_obligatorio":false}'::jsonb)
    INTO v_policy FROM public.tb_compensacion_evento_tipo WHERE codigo='CALIFICACION_PRESENCIAL';
  v_configurar:=coalesce((v_contexto->>'es_super_admin')::boolean,false);
  WITH visibles AS MATERIALIZED (
    SELECT ev.*,cb.nombre_completo beneficiario_nombre,cb.numero_documento beneficiario_documento,
      so.nombre sucursal_origen_nombre,ur.nombre usuario_registra_nombre,
      te.codigo tipo_codigo,te.nombre tipo_nombre,te.categoria,co.nombre concepto_nombre,
      public.f_private_compensacion_calificacion_valida(ev.datos,ev.descripcion,ev.id_colaborador_beneficiario,
        ev.criterios_validacion_snapshot->'validez_calificacion') valida
    FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
    LEFT JOIN public.tb_compensacion_colaborador cb ON cb.id=ev.id_colaborador_beneficiario
    LEFT JOIN public.tb_sucursal so ON so.id=ev.id_sucursal_origen
    LEFT JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
    JOIN public.tb_usuario ur ON ur.id=ev.id_usuario_registra
    WHERE (public.f_private_compensacion_equipo_visible(v_contexto,coalesce(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable),(ev.fecha_evento AT TIME ZONE 'America/Lima')::date) OR coalesce((v_contexto->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable),false))
      AND te.codigo='CALIFICACION_PRESENCIAL'
      AND (v_contexto->>'alcance'='GLOBAL'
        OR (v_contexto->>'alcance'='PROPIO' AND (v_contexto->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable))
        OR (v_contexto->>'alcance'='SEDE' AND ((v_contexto->>'id_sucursal_alcance')::bigint IN(ev.id_sucursal_origen,ev.id_sucursal_responsable)
          OR EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a WHERE a.id_colaborador IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable)
            AND a.id_sucursal=(v_contexto->>'id_sucursal_alcance')::bigint
            AND a.fecha_inicio<=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date
            AND (a.fecha_fin IS NULL OR a.fecha_fin>=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date)))))
  ), asesores AS (
    SELECT DISTINCT id_colaborador_beneficiario id,beneficiario_nombre nombre FROM visibles WHERE id_colaborador_beneficiario IS NOT NULL
  ), filtradas AS MATERIALIZED (
    SELECT * FROM visibles WHERE (p_id_asesor IS NULL OR id_colaborador_beneficiario=p_id_asesor)
      AND (p_estrellas IS NULL OR datos->>'estrellas'=p_estrellas::text)
      AND (p_desde IS NULL OR (fecha_evento AT TIME ZONE 'America/Lima')::date>=p_desde)
      AND (p_hasta IS NULL OR (fecha_evento AT TIME ZONE 'America/Lima')::date<=p_hasta)
      AND (p_busqueda IS NULL OR beneficiario_nombre ILIKE '%'||btrim(p_busqueda)||'%'
        OR datos->>'cliente_documento' ILIKE '%'||btrim(p_busqueda)||'%' OR descripcion ILIKE '%'||btrim(p_busqueda)||'%')
      AND (p_estado IS NULL OR (p_estado='NO_VALIDA' AND NOT valida)
        OR (p_estado='APROBADO' AND estado_evento IN('APROBADO','LIQUIDADO')) OR estado_evento=p_estado)
  ), ranking AS (
    SELECT id_colaborador_beneficiario id,beneficiario_nombre nombre,count(*) cantidad FROM filtradas
    WHERE estado_evento IN('APROBADO','LIQUIDADO') GROUP BY id_colaborador_beneficiario,beneficiario_nombre
    ORDER BY cantidad DESC,beneficiario_nombre,id_colaborador_beneficiario LIMIT 10
  ), distribucion AS (
    SELECT s estrellas,count(f.id) cantidad FROM generate_series(1,5) s LEFT JOIN filtradas f ON f.datos->>'estrellas'=s::text GROUP BY s
  ), pagina AS (
    SELECT * FROM filtradas ORDER BY fecha_evento DESC,id DESC LIMIT v_size OFFSET (v_page-1)*v_size
  )
  SELECT jsonb_build_object(
    'politica',v_policy,'puede_configurar',v_configurar,
    'puede_administrar',coalesce((v_contexto->>'es_super_admin')::boolean,false),
    'asesores',coalesce((SELECT jsonb_agg(to_jsonb(a) ORDER BY nombre,id) FROM asesores a),'[]'::jsonb),
    'ranking',coalesce((SELECT jsonb_agg(to_jsonb(r) ORDER BY cantidad DESC,nombre,id) FROM ranking r),'[]'::jsonb),
    'distribucion',(SELECT jsonb_agg(to_jsonb(d) ORDER BY estrellas DESC) FROM distribucion d),
    'total',(SELECT count(*) FROM filtradas),'pagina',v_page,'tamano_pagina',v_size,
    'total_paginas',(SELECT ceil(count(*)::numeric/v_size)::integer FROM filtradas),
    'resumen',(SELECT jsonb_build_object('pendientes',count(*) FILTER(WHERE estado_evento='PENDIENTE'),
      'aprobados',count(*) FILTER(WHERE estado_evento IN('APROBADO','LIQUIDADO')),
      'no_validas',count(*) FILTER(WHERE NOT valida),
      'importe_aprobado',coalesce(sum(importe_aprobado) FILTER(WHERE estado_evento IN('APROBADO','LIQUIDADO')),0)) FROM filtradas),
    'items',coalesce((SELECT jsonb_agg(to_jsonb(p)||jsonb_build_object(
      'referencias',coalesce((SELECT jsonb_agg(to_jsonb(ref)) FROM public.tb_compensacion_evento_referencia ref WHERE ref.id_evento=p.id),'[]'::jsonb),
      'revisiones',coalesce((SELECT jsonb_agg(to_jsonb(rev)||jsonb_build_object('usuario_revisor_nombre',u.nombre) ORDER BY numero_paso)
        FROM public.tb_compensacion_evento_revision rev JOIN public.tb_usuario u ON u.id=rev.id_usuario_revisor WHERE rev.id_evento=p.id),'[]'::jsonb))
      ORDER BY p.fecha_evento DESC,p.id DESC) FROM pagina p),'[]'::jsonb)) INTO v_result;
  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento(
  p_id_tipo_evento bigint,
  p_fecha_evento timestamp with time zone,
  p_id_colaborador_beneficiario bigint DEFAULT NULL,
  p_id_colaborador_responsable bigint DEFAULT NULL,
  p_id_sucursal_origen bigint DEFAULT NULL,
  p_id_sucursal_responsable bigint DEFAULT NULL,
  p_periodo_imputacion date DEFAULT NULL,
  p_fuente character varying DEFAULT 'MANUAL',
  p_clave_origen character varying DEFAULT NULL,
  p_titulo character varying DEFAULT NULL,
  p_descripcion text DEFAULT NULL,
  p_datos jsonb DEFAULT '{}'::jsonb,
  p_evidencia jsonb DEFAULT '[]'::jsonb,
  p_referencias jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_id_actor bigint;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_id_sucursal_origen bigint := p_id_sucursal_origen;
  v_id bigint;
  v_ref jsonb;
  v_tarifa_registro jsonb;
BEGIN
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=p_id_tipo_evento AND categoria='LLAMADA') THEN
    v_contexto:=public.f_private_compensacion_llamada_contexto('REGISTRAR');
  ELSE
    v_contexto := public.f_private_compensacion_evento_contexto(p_id_tipo_evento, 'REGISTRAR');
  END IF;
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  SELECT t.* INTO v_tipo
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE t.id = p_id_tipo_evento
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_tipo.id IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento no existe o esta inactivo';
  END IF;

  IF v_tipo.codigo = 'BONO_PUNTUALIDAD' THEN
    RAISE EXCEPTION 'El bono de puntualidad se calcula automaticamente desde Asistencia; no se registra manualmente';
  END IF;

  IF v_tipo.codigo = 'TIKTOK_LIVE' THEN
    RAISE EXCEPTION 'TikTok Live requiere el registro automático de cliente nuevo con captura';
  END IF;
  IF v_tipo.codigo='REGISTRO_PRESENCIAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
    JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    WHERE c.id=p_id_colaborador_beneficiario AND a.fecha_inicio<=p_fecha_evento::date AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_fecha_evento::date)) THEN
    RAISE EXCEPTION 'El registro presencial de Jefatura se calcula desde sus calificaciones aprobadas';
  END IF;

  IF v_tipo.categoria NOT IN ('CALIFICACION', 'LLAMADA', 'TARJETA_TERCERO', 'REFERIDO', 'OTRO') THEN
    RAISE EXCEPTION 'El tipo corresponde a otro flujo funcional';
  END IF;

  IF p_fecha_evento IS NULL THEN
    RAISE EXCEPTION 'La fecha del evento es obligatoria';
  END IF;

  IF v_tipo.codigo='PROPUESTA_INNOVACION' THEN
    IF NULLIF(btrim(p_titulo),'') IS NULL OR NULLIF(btrim(p_descripcion),'') IS NULL THEN
      RAISE EXCEPTION 'La propuesta requiere titulo y descripcion';
    END IF;
    IF v_id_colaborador_actor IS NULL OR p_id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor
      OR (p_id_colaborador_responsable IS NOT NULL AND p_id_colaborador_responsable IS DISTINCT FROM v_id_colaborador_actor) THEN
      RAISE EXCEPTION 'Solo puede proponer una innovacion propia';
    END IF;
    IF COALESCE((v_contexto->>'es_super_admin')::boolean,false) THEN
      RAISE EXCEPTION 'Administracion evalua propuestas; no recibe este bono';
    END IF;
  END IF;

  IF v_tipo.requiere_beneficiario AND p_id_colaborador_beneficiario IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento requiere un colaborador beneficiario';
  END IF;

  IF v_tipo.requiere_responsable AND p_id_colaborador_responsable IS NULL THEN
    RAISE EXCEPTION 'El tipo de evento requiere un colaborador responsable';
  END IF;

  IF p_id_colaborador_beneficiario IS NULL AND p_id_colaborador_responsable IS NULL THEN
    RAISE EXCEPTION 'Debe indicar al menos un colaborador vinculado';
  END IF;

  IF p_datos IS NULL OR jsonb_typeof(p_datos) <> 'object' THEN
    RAISE EXCEPTION 'Los datos deben enviarse como un objeto JSON';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia debe enviarse como un arreglo JSON';
  END IF;

  IF p_referencias IS NULL OR jsonb_typeof(p_referencias) <> 'array' THEN
    RAISE EXCEPTION 'Las referencias deben enviarse como un arreglo JSON';
  END IF;

  SELECT COALESCE(
    v_id_sucursal_origen,
    (
      SELECT a.id_sucursal
      FROM public.tb_compensacion_asignacion a
      WHERE a.id_colaborador = COALESCE(
          p_id_colaborador_beneficiario,
          p_id_colaborador_responsable
        )
        AND a.fecha_inicio <= p_fecha_evento::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin >= p_fecha_evento::date)
      ORDER BY a.fecha_inicio DESC, a.id DESC
      LIMIT 1
    )
  ) INTO v_id_sucursal_origen;

  IF v_alcance = 'PROPIO'
     AND v_id_colaborador_actor IS DISTINCT FROM p_id_colaborador_beneficiario
     AND v_id_colaborador_actor IS DISTINCT FROM p_id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo puede registrar eventos propios';
  END IF;

  -- Un responsable propio no autoriza atribuir un bono manual a otra persona.
  IF v_alcance='PROPIO' AND v_tipo.categoria='OTRO' AND (
    p_id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor
    OR (p_id_colaborador_responsable IS NOT NULL AND p_id_colaborador_responsable IS DISTINCT FROM v_id_colaborador_actor)
  ) THEN RAISE EXCEPTION 'Solo puede registrar bonos con beneficiario propio'; END IF;

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,coalesce(p_id_colaborador_beneficiario,p_id_colaborador_responsable),(p_fecha_evento AT TIME ZONE 'America/Lima')::date) THEN
    RAISE EXCEPTION 'El beneficiario no pertenece a su equipo vigente';
  END IF;
  IF v_alcance = 'SEDE' AND v_id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance
     AND p_id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance THEN
    RAISE EXCEPTION 'Solo puede registrar eventos de su sede autorizada';
  END IF;
  IF v_alcance='SEDE' AND v_tipo.categoria='OTRO' AND p_id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Los bonos personales de Jefatura deben tener beneficiario propio';
  END IF;

  IF v_tipo.categoria='LLAMADA' THEN
    IF v_alcance='PROPIO' AND (p_id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor
      OR (p_id_colaborador_responsable IS NOT NULL AND p_id_colaborador_responsable IS DISTINCT FROM v_id_colaborador_actor)) THEN
      RAISE EXCEPTION 'Solo puede registrar sus propias llamadas';
    END IF;
    IF v_alcance<>'GLOBAL' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id_colaborador=p_id_colaborador_beneficiario AND a.id_sucursal=(v_contexto->>'id_sucursal_alcance')::bigint
        AND a.id_sucursal IS NOT DISTINCT FROM v_id_sucursal_origen
        AND (p_id_sucursal_responsable IS NULL OR p_id_sucursal_responsable=a.id_sucursal)
        AND a.fecha_inicio<=(p_fecha_evento AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(p_fecha_evento AT TIME ZONE 'America/Lima')::date)) THEN
      RAISE EXCEPTION 'Solo puede registrar llamadas de su sede';
    END IF;
  END IF;
  -- Sin tarifa no se registra una promesa de pago ambigua. No se publica nada.
  IF p_id_colaborador_beneficiario IS NOT NULL AND v_tipo.id_concepto IS NOT NULL THEN
    v_tarifa_registro := public.f_private_compensacion_evento_tarifa_registro(
      p_id_tipo_evento, p_id_colaborador_beneficiario, p_fecha_evento
    );
  END IF;

  INSERT INTO public.tb_compensacion_evento (
    id_tipo_evento, id_colaborador_beneficiario, id_colaborador_responsable,
    id_sucursal_origen, id_sucursal_responsable, fecha_evento,
    periodo_imputacion, fuente, clave_origen, titulo, descripcion,
    datos, evidencia, estado_evento, id_usuario_registra, criterios_validacion_snapshot
  ) VALUES (
    p_id_tipo_evento, p_id_colaborador_beneficiario, p_id_colaborador_responsable,
    v_id_sucursal_origen, p_id_sucursal_responsable, p_fecha_evento,
    COALESCE(p_periodo_imputacion, date_trunc('month', p_fecha_evento)::date),
    UPPER(TRIM(COALESCE(p_fuente, 'MANUAL'))), NULLIF(TRIM(p_clave_origen), ''),
    NULLIF(TRIM(p_titulo), ''), NULLIF(TRIM(p_descripcion), ''),
    p_datos, p_evidencia, 'BORRADOR', v_id_actor, COALESCE(v_tarifa_registro, '{}'::jsonb)
  ) RETURNING id INTO v_id;

  FOR v_ref IN SELECT value FROM jsonb_array_elements(p_referencias)
  LOOP
    IF jsonb_typeof(v_ref) <> 'object' THEN
      RAISE EXCEPTION 'Cada referencia debe ser un objeto JSON';
    END IF;

    INSERT INTO public.tb_compensacion_evento_referencia (
      id_evento, tipo_referencia, id_cliente, id_operacion,
      identificador_externo, datos_snapshot, id_usuario
    ) VALUES (
      v_id,
      UPPER(TRIM(COALESCE(v_ref ->> 'tipo_referencia', 'OTRA'))),
      NULLIF(v_ref ->> 'id_cliente', '')::bigint,
      NULLIF(v_ref ->> 'id_operacion', '')::bigint,
      NULLIF(TRIM(v_ref ->> 'identificador_externo'), ''),
      COALESCE(v_ref -> 'datos_snapshot', '{}'::jsonb),
      v_id_actor
    );
  END LOOP;

  RETURN jsonb_build_object(
    'id', v_id,
    'estado_evento', 'BORRADOR',
    'mensaje', 'Evento registrado como borrador'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'La clave de origen o alguna referencia ya fue registrada';
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_tarjeta_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb; puede_capturar boolean; tipo bigint;
BEGIN
  ctx := public.f_private_compensacion_contexto('TARJETAS','CONSULTAR');
  puede_capturar:=COALESCE((ctx->>'puede_registrar')::boolean,false);
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint AND id_rol=3 AND NOT coalesce(flag_super_admin,false)) THEN
    SELECT id INTO tipo FROM public.tb_compensacion_evento_tipo WHERE codigo='SEGURIDAD_TARJETA';
    BEGIN
      PERFORM public.f_private_compensacion_evento_tarifa_registro(tipo,(ctx->>'id_colaborador')::bigint,now());
    EXCEPTION WHEN raise_exception THEN puede_capturar:=false;
    END;
  END IF;
  RETURN jsonb_build_object(
    'id_usuario',(ctx->>'id_usuario')::bigint,
    'id_colaborador',NULLIF(ctx->>'id_colaborador','')::bigint,
    'puede_registrar',puede_capturar,
    'puede_aprobar',COALESCE((ctx->>'puede_aprobar')::boolean,false),
    'puede_revisar',COALESCE((ctx->>'puede_revisar')::boolean,false)
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_referido(
  p_id bigint DEFAULT NULL,
  p_id_colaborador_referente bigint DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL,
  p_estado_referido character varying DEFAULT NULL,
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
  v_contexto := public.f_private_compensacion_contexto('REFERIDOS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  WITH base AS (
    SELECT
      r.*,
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
        OR r.documento_referido_snapshot ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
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
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ctx jsonb; v_admin boolean;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR');
 v_admin:=COALESCE((v_ctx->>'es_super_admin')::boolean,false);
 RETURN jsonb_build_object('id_usuario',(v_ctx->>'id_usuario')::bigint,
   'id_colaborador',NULLIF(v_ctx->>'id_colaborador','')::bigint,
   'puede_registrar',COALESCE((v_ctx->>'puede_registrar')::boolean,false),
   'puede_agregar_efectivizacion',v_admin,'puede_revertir',v_admin,
   'puede_aprobar',COALESCE((v_ctx->>'puede_aprobar')::boolean,false),
   'puede_revisar',COALESCE((v_ctx->>'puede_revisar')::boolean,false));
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_efectivizacion(p_id bigint,p_id_operacion bigint)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth SET timezone='America/Lima'
AS $$
DECLARE v_ref public.tb_compensacion_referido%ROWTYPE; v_op public.tb_operacion_proceso%ROWTYPE;
 v_parent public.tb_compensacion_evento%ROWTYPE; v_evento jsonb; v_clave varchar; v_id bigint; v_periodo date; v_config jsonb; v_tasa numeric;
BEGIN
 IF NOT coalesce((public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR')->>'es_super_admin')::boolean,false) THEN
   RAISE EXCEPTION 'Las efectivizaciones adicionales requieren Administracion';
 END IF;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'REGISTRAR',false);
 SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
 v_periodo:=date_trunc('month',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro) AT TIME ZONE 'America/Lima')::date;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=v_periodo ORDER BY id FOR UPDATE;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
 IF v_ref.estado_referido<>'VALIDADO' THEN RAISE EXCEPTION 'Primero valida el referido'; END IF;
 v_clave:='REFERIDO_OPERACION:'||p_id::text||':'||p_id_operacion::text;
 PERFORM pg_advisory_xact_lock(hashtextextended('referido_operacion:'||p_id_operacion::text,0));
 SELECT id INTO v_id FROM public.tb_compensacion_evento WHERE fuente='CLIENTE' AND clave_origen=v_clave;
 IF FOUND THEN RETURN jsonb_build_object('id',v_id,'reintento',true); END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=v_periodo AND estado_periodo='CERRADO') THEN RAISE EXCEPTION 'El periodo de la operacion ya se encuentra cerrado'; END IF;
 SELECT * INTO v_parent FROM public.tb_compensacion_evento WHERE id=v_ref.id_evento;
 SELECT configuracion INTO v_config FROM public.tb_compensacion_evento_tipo WHERE id=v_parent.id_tipo_evento;
 IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN RAISE EXCEPTION 'Falta configurar el porcentaje requerido'; END IF;
 v_tasa:=COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
 SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
 IF NOT public.f_private_compensacion_referido_elegible(v_op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa) THEN RAISE EXCEPTION 'Operacion no elegible: solo efectivizacion pagada del mismo cliente con porcentaje de 1%%'; END IF;
 IF v_periodo IS DISTINCT FROM date_trunc('month',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro) AT TIME ZONE 'America/Lima')::date THEN RAISE EXCEPTION 'La fecha de operacion cambio. Intenta nuevamente'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_operacion=p_id_operacion) OR EXISTS(
   SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
   JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
   WHERE er.id_operacion=p_id_operacion AND t.categoria='REFERIDO' AND e.estado_evento NOT IN ('RECHAZADO','ANULADO')) THEN
   RAISE EXCEPTION 'La operacion ya esta vinculada a un referido';
 END IF;
 v_evento:=public.f_post_tb_compensacion_evento(
   p_id_tipo_evento=>v_parent.id_tipo_evento,
   p_fecha_evento=>COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),
   p_id_colaborador_beneficiario=>v_ref.id_colaborador_referente,p_periodo_imputacion=>v_periodo,
   p_fuente=>'CLIENTE',p_clave_origen=>v_clave,p_titulo=>'Efectivizacion de referido',
   p_datos=>jsonb_build_object('id_referido',p_id,'cliente_nombre',v_ref.nombre_referido_snapshot,'cliente_documento',v_ref.documento_referido_snapshot),
   p_evidencia=>jsonb_build_array(jsonb_build_object('tipo','OPERACION_VINCULADA','id_operacion',p_id_operacion)),
   p_referencias=>jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE','id_cliente',v_ref.id_cliente),
     jsonb_build_object('tipo_referencia','OPERACION','id_operacion',p_id_operacion,
     'datos_snapshot',jsonb_build_object('nombre_banco',v_op.nombre_banco_cliente,'monto_deposito',v_op.monto_deposito_cliente,
       'fecha_operacion',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro)))));
 RETURN public.f_post_tb_compensacion_evento_enviar((v_evento->>'id')::bigint);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_operaciones(
  p_id bigint DEFAULT NULL, p_dni varchar DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_ctx jsonb; v_ref public.tb_compensacion_referido%ROWTYPE;
 v_dni varchar; v_candidate jsonb; v_items jsonb;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR');
 IF NOT COALESCE((v_ctx->>'es_super_admin')::boolean,false) AND (v_ctx->>'alcance'<>'SEDE' OR p_id IS NULL) THEN
   RAISE EXCEPTION 'Abre un referido autorizado; la consulta general requiere Administracion';
 END IF;
 IF p_id IS NOT NULL THEN
   SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
   IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
   PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'CONSULTAR',false);
   v_dni:=v_ref.documento_referido_snapshot;
   v_candidate:=public.f_get_compensacion_referido_operacion(p_id);
 ELSE
   v_dni:=btrim(p_dni);
 END IF;
 IF v_dni IS NULL OR v_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;
 SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.fecha DESC,q.id DESC),'[]'::jsonb) INTO v_items FROM (
   SELECT op.id,op.tipo_servicio servicio,op.nombre_banco_cliente banco,
     op.monto_deposito_cliente monto,op.nombre_estado estado,op.comision_servicio porcentaje,
     COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) fecha,
     op.codigo_operacion_deposito_cliente codigo,
     COALESCE((v_candidate->>'id')::bigint=op.id,false) seleccionable,
     CASE WHEN (v_candidate->>'id')::bigint=op.id THEN 'Siguiente operacion elegible para validar'
       WHEN upper(btrim(op.nombre_estado)) IS DISTINCT FROM 'PAGADO' THEN 'No esta pagada; no acredita una efectivizacion completada'
       WHEN p_id IS NULL THEN 'Consulta informativa; registra o abre el referido para evaluar el bono'
       ELSE 'No es la siguiente operacion elegible: revisar tipo, tasa del 1% o vinculacion previa'
     END motivo
   FROM public.tb_operacion_proceso op
   WHERE op.dni_cliente=v_dni AND (p_id IS NULL OR op.id_cliente=v_ref.id_cliente)
     AND (p_id IS NOT NULL OR v_ctx->>'alcance'='GLOBAL' OR EXISTS (
       SELECT 1 FROM public.tb_usuario u WHERE u.id IN (op.id_usuario,op.id_usuario_gestor)
         AND ((v_ctx->>'alcance'='SEDE' AND u.id_sucursal=(v_ctx->>'id_sucursal_alcance')::bigint)
           OR (v_ctx->>'alcance'='PROPIO' AND u.id=(v_ctx->>'id_usuario')::bigint))
     ))
   ORDER BY COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) DESC,op.id DESC LIMIT 100
 ) q;
 RETURN jsonb_build_object('dni',v_dni,'items',v_items,'limite',100);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_operacion(p_id bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, auth
AS $$
DECLARE v_referido public.tb_compensacion_referido%ROWTYPE; v_config jsonb; v_resultado jsonb; v_tasa numeric;
BEGIN
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  PERFORM public.f_private_compensacion_evento_validar_alcance(v_referido.id_evento,'CONSULTAR',false);
  IF v_referido.estado_referido NOT IN ('PENDIENTE','VALIDADO') THEN RETURN NULL; END IF;
  SELECT t.configuracion INTO v_config FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id=v_referido.id_evento;
  IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN
    RAISE EXCEPTION 'Falta configurar el porcentaje requerido del referido';
  END IF;
  v_tasa := COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
  SELECT jsonb_build_object('id',op.id,'codigo',op.codigo_operacion_deposito_cliente,
    'banco',op.nombre_banco_cliente,'monto',op.monto_deposito_cliente,
    'conversacion',(SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=v_referido.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1),
    'fecha',COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro))
  INTO v_resultado FROM public.tb_operacion_proceso op
  WHERE public.f_private_compensacion_referido_elegible(op,v_referido.id_cliente,v_referido.fecha_referencia,v_tasa)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=op.id AND (ro.id_evento IS DISTINCT FROM v_referido.id_evento OR v_referido.estado_referido<>'PENDIENTE'))
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
      JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
      WHERE er.id_operacion=op.id AND t.categoria='REFERIDO' AND (er.id_evento<>v_referido.id_evento OR v_referido.estado_referido<>'PENDIENTE'))
    AND (v_referido.estado_referido<>'PENDIENTE' OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=v_referido.id_evento AND er.id_operacion IS NOT NULL)
      OR EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=v_referido.id_evento AND er.id_operacion=op.id))
  ORDER BY COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro),op.id LIMIT 1;
  RETURN v_resultado;
END;
$$;

-- Revision de primera operacion y sustento en una transaccion; nunca calcula una tarifa nueva.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_validar(
  p_id bigint,p_id_operacion bigint,p_conversacion text DEFAULT NULL,p_comentario text DEFAULT NULL
) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE caso public.tb_compensacion_referido%ROWTYPE; ctx jsonb; existente text; enlace text:=nullif(btrim(p_conversacion),'');
  fecha_operacion timestamptz; periodo_original date;
BEGIN
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id;
  IF caso.id IS NULL THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'Selecciona una operacion elegible'; END IF;
  SELECT periodo_imputacion INTO periodo_original FROM public.tb_compensacion_evento WHERE id=caso.id_evento;
  SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) INTO fecha_operacion FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo IN(periodo_original,date_trunc('month',fecha_operacion AT TIME ZONE 'America/Lima')::date) ORDER BY id FOR UPDATE;
  ctx:=public.f_private_compensacion_evento_validar_alcance(caso.id_evento,'APROBAR',true);
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
  PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
  IF periodo_original IS DISTINCT FROM (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=caso.id_evento)
    OR fecha_operacion IS DISTINCT FROM (SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) FROM public.tb_operacion_proceso WHERE id=p_id_operacion) THEN
    RAISE EXCEPTION 'El referido o la operacion cambiaron; actualiza antes de validar';
  END IF;
  IF caso.estado_referido<>'PENDIENTE' THEN RAISE EXCEPTION 'Solo se valida un referido pendiente'; END IF;
  SELECT identificador_externo INTO existente FROM public.tb_compensacion_evento_referencia
    WHERE id_evento=caso.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1;
  IF enlace IS NULL THEN enlace:=existente; END IF;
  IF enlace IS NULL OR length(enlace)>250 OR enlace !~ '^https://[^[:space:]]+$' THEN
    RAISE EXCEPTION 'Adjunta el enlace HTTPS de la conversacion que sustenta el referido';
  END IF;
  IF existente IS NOT NULL AND existente IS DISTINCT FROM enlace THEN RAISE EXCEPTION 'El referido ya tiene otra conversacion vinculada'; END IF;
  IF existente IS NULL THEN
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,identificador_externo,id_usuario)
    VALUES(caso.id_evento,'PANCAKE',enlace,(ctx->>'id_usuario')::bigint);
  END IF;
  RETURN public.f_post_tb_compensacion_referido_resolver(p_id,'APROBADO',p_id_operacion,p_comentario);
END;
$$;

REVOKE ALL ON FUNCTION public.f_post_compensacion_referido_validar(bigint,bigint,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_referido_validar(bigint,bigint,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atencion_safetypay_insertar()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, auth
AS $$
BEGIN
  -- En /operaciones/interbank, la pestana SafetyPay usa ruta_origen=safetypay.
  -- Solo la raiz original acredita al creador, nunca una derivada o su gestor.
  IF NEW.id_operacion_padre IS NOT NULL
     OR upper(btrim(coalesce(NEW.tipo_servicio, ''))) <> 'EFECTIVIZACION'
     OR lower(btrim(coalesce(NEW.ruta_origen, ''))) <> 'safetypay' THEN
    RETURN NEW;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_usuario u
    JOIN public.tb_estado e ON e.id = u.id_estado
    WHERE u.id = NEW.id_usuario
      AND u.auth_user_id = auth.uid()
      AND u.id_rol IN(3,4)
      AND upper(btrim(e.nombre)) = 'ACTIVO'
  ) THEN
    RETURN NEW;
  END IF;

  -- Jefatura necesita identidad, asignacion y permiso SafetyPay vigentes.
  -- Sin ese permiso no se altera el registro bancario ni se concede acceso nuevo.
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=NEW.id_usuario AND id_rol=3) THEN
    BEGIN
      IF public.f_private_compensacion_safetypay_usuario() IS DISTINCT FROM NEW.id_usuario THEN RETURN NEW; END IF;
    EXCEPTION WHEN raise_exception THEN RETURN NEW;
    END;
  END IF;
  IF NEW.fecha_deposito_cliente IS NULL THEN
    RAISE EXCEPTION 'La operacion SafetyPay de ATC requiere fecha_deposito_cliente para registrar su atencion'
      USING ERRCODE = '23502';
  END IF;

  INSERT INTO public.tb_compensacion_atencion (
    id_operacion_raiz, id_operacion_pagada, id_usuario_asesor,
    fecha_atencion, operacion_snapshot
  ) VALUES (
    -- El pago actualiza esta misma operacion. El ID identifica la fila aunque
    -- todavia este pendiente; la validez se consulta en vivo con el helper de 44.
    NEW.id, NEW.id, NEW.id_usuario, NEW.fecha_deposito_cliente,
    jsonb_build_object(
      'id', NEW.id, 'raiz', NEW.id, 'asesor', NEW.id_usuario,
      'codigo', NEW.codigo_operacion_deposito_cliente,
      'cliente', NEW.nombre_cliente, 'dni', NEW.dni_cliente,
      'servicio', NEW.tipo_servicio, 'monto', NEW.monto_deposito_cliente,
      'fecha', NEW.fecha_deposito_cliente,
      'fuente_fecha', 'FECHA_DEPOSITO_CLIENTE_V1',
      'fuente_vinculo', 'SAFETYPAY_AUTOMATICO_V1',
      'pagada', upper(btrim(coalesce(NEW.nombre_estado, ''))) = 'PAGADO'
    )
  ) ON CONFLICT (id_operacion_raiz) WHERE estado = 'VIGENTE' DO NOTHING;

  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_safetypay_filas(p_mes date)
RETURNS TABLE(id bigint, cliente text, documento text, codigo_cliente text, tarjeta text,
  banco text, codigo text, monto numeric, operacion text, colaborador text, fecha timestamptz,
  estado text, duplicado boolean)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; asignacion public.tb_compensacion_asignacion%ROWTYPE;
  inicio date:=date_trunc('month',p_mes)::date; fin date:=(date_trunc('month',p_mes)+interval '1 month')::date;
BEGIN
  IF p_mes IS NULL THEN RAISE EXCEPTION 'Selecciona un mes'; END IF;
  ctx:=public.f_private_compensacion_safetypay_panel_contexto();
  SELECT a.* INTO asignacion FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE a.id_colaborador=(ctx->>'id_colaborador')::bigint AND (ctx->>'alcance'<>'SEDE' OR a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint) AND a.fecha_inicio<fin
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=fin-1)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF ctx->>'alcance'<>'GLOBAL' AND asignacion.id IS NULL THEN RETURN; END IF;
  RETURN QUERY WITH base AS (
    SELECT public.f_private_compensacion_equipo_visible(ctx,c.id,(coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date) visible_equipo,
      op.id,op.nombre_cliente::text cliente,op.dni_cliente::text documento,
      nullif(a.operacion_snapshot#>>'{safetypay,codigo_cliente}','') codigo_cliente,
      -- Solo last4 se propaga al CTE: busqueda, orden y JSON nunca usan el PAN.
      nullif(right(regexp_replace(coalesce(op.numero_tarjeta,''),'[^0-9]','','g'),4),'')::text tarjeta,
      coalesce(nullif(a.operacion_snapshot#>>'{safetypay,banco}',''),nullif(op.nombre_banco_cliente,''),'Sin banco') banco,
      coalesce(op.nombre_comunidad,'Sin codigo')::text codigo,op.monto_deposito_cliente monto,
      op.codigo_operacion_deposito_cliente::text operacion,
      coalesce(c.nombre_completo,op.nombre_usuario,'Sin colaborador')::text colaborador,
      coalesce(op.fecha_deposito_cliente,op.fecha_registro) fecha,
      coalesce(op.nombre_estado,'Pendiente')::text estado
    FROM public.tb_operacion_proceso op
    JOIN public.tb_compensacion_colaborador c ON c.id_usuario=op.id_usuario
    JOIN LATERAL (
      SELECT ax.id_sucursal,ax.id_plan FROM public.tb_compensacion_asignacion ax
      JOIN public.tb_estado ex ON ex.id=ax.id_estado AND upper(btrim(ex.nombre))='ACTIVO'
      WHERE ax.id_colaborador=c.id
        AND ax.fecha_inicio<=(coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date
        AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=(coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date)
      ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1
    ) sede ON (ctx->>'alcance'='GLOBAL' OR sede.id_sucursal=asignacion.id_sucursal)
    LEFT JOIN LATERAL (SELECT atn.operacion_snapshot FROM public.tb_compensacion_atencion atn
      WHERE atn.id_operacion_raiz=op.id ORDER BY (atn.estado='VIGENTE') DESC,atn.id DESC LIMIT 1) a ON true
    WHERE (ctx->>'alcance'<>'PROPIO' OR op.id_usuario=(ctx->>'id_usuario')::bigint)
      AND op.id_operacion_padre IS NULL AND lower(btrim(coalesce(op.ruta_origen,'')))='safetypay'
      AND upper(btrim(coalesce(op.tipo_servicio,'')))='EFECTIVIZACION'
      AND (coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date>=inicio
      AND (coalesce(op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date<fin
      AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)
  ) SELECT b.id,b.cliente,b.documento,b.codigo_cliente,b.tarjeta,b.banco,b.codigo,b.monto,b.operacion,b.colaborador,b.fecha,b.estado,b.duplicado
  FROM (SELECT base.*,base.codigo_cliente IS NOT NULL AND count(*) OVER(PARTITION BY base.banco,base.codigo_cliente)>1 duplicado FROM base) b
  WHERE b.visible_equipo;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_clientes_nuevos(p_mes date,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20,
  p_tipo_documento bigint DEFAULT NULL,p_documento text DEFAULT '',p_estado text DEFAULT '',p_desde date DEFAULT NULL,p_hasta date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE usuario bigint; resultado jsonb; ctx jsonb; es_jefe boolean;
BEGIN
  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  ctx:=public.f_private_compensacion_atencion_contexto()||jsonb_build_object('id_colaborador',
    (SELECT id FROM public.tb_compensacion_colaborador WHERE id_usuario=usuario LIMIT 1));
  SELECT id_rol=3 AND NOT coalesce(flag_super_admin,false) INTO es_jefe FROM public.tb_usuario WHERE id=usuario;
  IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Consulta o paginacion invalida'; END IF;
  IF p_tipo_documento IS NOT NULL AND p_tipo_documento NOT IN(1,2) THEN RAISE EXCEPTION 'Tipo de documento invalido'; END IF;
  IF coalesce(p_estado,'') NOT IN('','ESPERANDO_OPERACION','OPERACION_PENDIENTE','BONO_HABILITADO','BLOQUEADO','EN_REVISION') THEN RAISE EXCEPTION 'Estado invalido'; END IF;
  IF p_desde IS NOT NULL AND p_hasta IS NOT NULL AND p_desde>p_hasta THEN RAISE EXCEPTION 'Desde no puede ser posterior a Hasta'; END IF;
  WITH live AS MATERIALIZED (
    SELECT j FROM public.tb_compensacion_colaborador col
      CROSS JOIN LATERAL public.f_private_compensacion_tiktok_clientes(col.id) j
      WHERE (col.id_usuario=usuario OR es_jefe) AND EXISTS(SELECT 1 FROM public.tb_cliente cliente_live WHERE cliente_live.id_usuario=col.id_usuario
        AND (cliente_live.fecha_registro AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
        AND (cliente_live.fecha_registro AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
        AND public.f_private_compensacion_equipo_visible(ctx,col.id,(cliente_live.fecha_registro AT TIME ZONE 'America/Lima')::date))
  ), clientes AS MATERIALIZED (
    SELECT c.id,c.nombre,c.numero_documento documento,c.tipo_documento,c.celular,c.id_comunidad,c.fecha_registro,
      (SELECT nombre_completo FROM public.tb_compensacion_colaborador WHERE id_usuario=c.id_usuario LIMIT 1) registrado_por,
      c.id_usuario=usuario propio,
      c.id_usuario=usuario AND now()<=c.fecha_registro+interval '168 hours' AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=c.id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=c.numero_documento) puede_editar,
      c.fecha_registro+interval '168 hours' vence,
      CASE WHEN canal.es_live AND live.j IS NULL THEN 'EN_REVISION'
        WHEN live.j IS NOT NULL THEN live.j->>'estado'
        WHEN pagada.id IS NOT NULL AND bono.id_regla IS NULL THEN 'EN_REVISION'
        WHEN pagada.id IS NOT NULL THEN 'BONO_HABILITADO'
        WHEN EXISTS(SELECT 1 FROM public.tb_operacion_proceso x
          WHERE x.id_cliente=c.id AND x.fecha_pagado IS NULL AND upper(btrim(x.nombre_estado))='PAGADO'
            AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(x.id)->>'es_final')::boolean) THEN 'EN_REVISION'
        WHEN now()>c.fecha_registro+interval '168 hours' THEN 'BLOQUEADO'
        WHEN pendiente.id IS NOT NULL THEN 'OPERACION_PENDIENTE' ELSE 'ESPERANDO_OPERACION' END estado,
      coalesce(pagada.codigo_operacion_deposito_cliente,pendiente.codigo_operacion_deposito_cliente) operacion,
      coalesce(pagada.id,pendiente.id) id_operacion,
      coalesce(pagada.tipo_servicio,pendiente.tipo_servicio) servicio,
      coalesce(pagada.monto_deposito_cliente,pendiente.monto_deposito_cliente) monto,
      coalesce(pagada.estado_operacion,pendiente.estado_operacion,'Sin operación') estado_operacion,
      pagada.fecha_efectiva,
      CASE WHEN live.j IS NOT NULL THEN (live.j->>'ganancia')::numeric
        WHEN canal.es_live THEN NULL WHEN pagada.id IS NULL THEN 0::numeric ELSE bono.ganancia END ganancia,
      CASE WHEN canal.es_live THEN 'TIKTOK_LIVE' ELSE 'GENERAL' END canal,
      CASE WHEN canal.es_live THEN (live.j->>'id_regla')::bigint ELSE bono.id_regla END id_regla
    FROM public.tb_cliente c
    LEFT JOIN live ON (live.j->>'id')::bigint=c.id
    CROSS JOIN LATERAL (SELECT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento ev
      JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.id_cliente=c.id
      JOIN public.tb_compensacion_colaborador col ON col.id=ev.id_colaborador_beneficiario AND col.id_usuario=c.id_usuario
      WHERE ev.fuente='CLIENTE' AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'
    ) es_live) canal
    LEFT JOIN LATERAL (
      SELECT op.*,(public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz fecha_efectiva,
        public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'estado' estado_operacion
      FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
        AND upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
      ORDER BY (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz,op.id LIMIT 1
    ) pagada ON true
    LEFT JOIN LATERAL (
      SELECT op.*,public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'estado' estado_operacion
      FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
        AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'es_final')::boolean
        AND NOT (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
        AND op.fecha_registro BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
      ORDER BY op.fecha_registro,op.id LIMIT 1
    ) pendiente ON true
    LEFT JOIN LATERAL (
      SELECT r.id id_regla,round(least(
        CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100
          ELSE coalesce(r.monto,0) END,
        coalesce(r.tope_importe,CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100
          ELSE coalesce(r.monto,0) END)),2) ganancia
      FROM public.tb_compensacion_colaborador col
      JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=col.id
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      CROSS JOIN LATERAL public.f_private_compensacion_reglas_fecha(a.id_plan,(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date) r
      JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto
      JOIN public.tb_estado er ON er.id=r.id_estado AND upper(btrim(er.nombre))='ACTIVO'
      WHERE pagada.id IS NOT NULL AND col.id_usuario=c.id_usuario
        AND a.fecha_inicio<=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date)
        AND co.codigo='COMISION_REGISTRO_EFECTIVIZACION'
        AND r.configuracion->>'fuente_operacion'='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'
        AND (r.id_cargo IS NULL OR r.id_cargo=a.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=a.id_sucursal)
        AND r.tipo_calculo IN('FIJO','POR_UNIDAD','PORCENTAJE')
        AND (r.valor_minimo IS NULL OR greatest(coalesce(pagada.monto_deposito_cliente,0),0)>=r.valor_minimo)
        AND (r.valor_maximo IS NULL OR greatest(coalesce(pagada.monto_deposito_cliente,0),0)<=r.valor_maximo)
      ORDER BY ((r.id_cargo IS NOT NULL)::integer+(r.id_sucursal IS NOT NULL)::integer) DESC,r.prioridad DESC,r.id DESC
      LIMIT 1
    ) bono ON true
    WHERE (c.id_usuario=usuario OR (es_jefe AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador propietario
        WHERE propietario.id_usuario=c.id_usuario AND public.f_private_compensacion_equipo_visible(ctx,propietario.id,(c.fecha_registro AT TIME ZONE 'America/Lima')::date))))
      AND (c.fecha_registro AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
      AND (c.fecha_registro AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
  ), filtradas AS(SELECT * FROM clientes c WHERE (p_tipo_documento IS NULL OR c.tipo_documento=p_tipo_documento)
    AND (coalesce(btrim(p_documento),'')='' OR strpos(c.documento,btrim(p_documento))>0
      OR strpos(lower(coalesce(c.nombre,'')),lower(btrim(p_documento)))>0)
    AND (coalesce(p_estado,'')='' OR c.estado=p_estado)
    AND (p_desde IS NULL OR (c.fecha_registro AT TIME ZONE 'America/Lima')::date>=p_desde)
    AND (p_hasta IS NULL OR (c.fecha_registro AT TIME ZONE 'America/Lima')::date<=p_hasta)),
  pagina AS(SELECT * FROM filtradas ORDER BY fecha_registro DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
  SELECT jsonb_build_object('asOf',now(),'dataState',CASE WHEN EXISTS(SELECT 1 FROM clientes WHERE estado='EN_REVISION') THEN 'partial' ELSE 'complete' END,
    'en_revision',(SELECT count(*) FROM clientes WHERE estado='EN_REVISION'),'items',coalesce((SELECT jsonb_agg(to_jsonb(p) ORDER BY fecha_registro DESC,id DESC) FROM pagina p),'[]'::jsonb),
    'total_comision',(SELECT coalesce(sum(ganancia),0) FROM clientes WHERE estado='BONO_HABILITADO'),
    'total',(SELECT count(*) FROM filtradas),'habilitados',(SELECT count(*) FROM clientes WHERE estado='BONO_HABILITADO'),
    'esperando',(SELECT count(*) FROM clientes WHERE estado IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')),
    'bloqueados',(SELECT count(*) FROM clientes WHERE estado='BLOQUEADO')) INTO resultado;
  RETURN resultado;
END;
$$;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
 pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_evento_validar_alcance','f_get_compensacion_evidencia_colaboradores','f_get_tb_compensacion_evento','f_get_compensacion_calificaciones','f_post_tb_compensacion_evento','f_get_compensacion_tarjeta_contexto','f_get_tb_compensacion_referido','f_get_compensacion_referido_contexto','f_post_compensacion_referido_efectivizacion','f_get_compensacion_referido_operaciones','f_get_compensacion_referido_operacion','f_post_compensacion_referido_validar','f_private_compensacion_atencion_safetypay_insertar','f_private_compensacion_atc_safetypay_filas','f_get_compensacion_clientes_nuevos')
ORDER BY n.nspname,p.proname;
