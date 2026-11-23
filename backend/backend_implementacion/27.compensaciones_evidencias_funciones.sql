-- ============================================================================
-- COMPENSACIONES - EVIDENCIAS, EVENTOS Y REVISIONES
-- ============================================================================
-- Objetivo:
--   Administrar la bandeja comun de calificaciones, llamadas, tarjetas de
--   terceros y referidos. Las evidencias nuevas con beneficiario y concepto
--   capturan la tarifa al registrarse; el importe se confirma al aprobar.
--   Las evidencias anteriores conservan el calculo compatible por regla publicada.
--
-- Dependencias:
--   17.compensaciones_personal_configuracion.sql
--   18.compensaciones_asistencia_evidencias.sql
--   20.compensaciones_seguridad_personal_funciones.sql
--   22.compensaciones_matriz_funciones.sql
--   23.compensaciones_metas_excepciones_penalidades_funciones.sql
-- ============================================================================

-- ============================================================================
-- 1. VALIDACION PRIVADA DE ALCANCE
-- ============================================================================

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

  -- Referidos: jefatura registra, la revision pertenece exclusivamente a administracion.
  -- Se aplica tambien a RPC genericas para impedir saltarse la pantalla especializada.
  IF upper(btrim(p_accion)) IN ('APROBAR','REVISAR')
     AND NOT COALESCE((v_contexto->>'es_super_admin')::boolean,false)
     AND EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo t
       WHERE t.id=v_evento.id_tipo_evento AND t.categoria='REFERIDO') THEN
    RAISE EXCEPTION 'Solo el administrador puede aprobar o rechazar referidos';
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

  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('APROBAR','REVISAR') THEN
    IF v_evento.id_colaborador_beneficiario=v_id_colaborador_actor OR v_evento.id_usuario_registra=(v_contexto->>'id_usuario')::bigint THEN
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

REVOKE ALL ON FUNCTION public.f_private_compensacion_evento_validar_alcance(
  bigint, character varying, boolean
) FROM PUBLIC, anon, authenticated;

-- ============================================================================
-- 2. TIPOS DE EVENTO
-- ============================================================================

-- Selector minimo de beneficiarios: no requiere acceso a la ficha de Personal.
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
    WHERE ctx->>'alcance'='GLOBAL'
      OR (ctx->>'alcance'='PROPIO' AND c.id=(ctx->>'id_colaborador')::bigint)
      OR (ctx->>'alcance'='SEDE' AND EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
        JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
        WHERE a.id_colaborador=c.id AND a.id_sucursal=(ctx->>'id_sucursal_alcance')::bigint
          AND a.fecha_inicio<=CURRENT_DATE AND (a.fecha_fin IS NULL OR a.fecha_fin>=CURRENT_DATE)))
  ),'[]'::jsonb);
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_evidencia_colaboradores() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_evidencia_colaboradores() TO authenticated;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_evento_tipo(
  p_id bigint DEFAULT NULL,
  p_categoria character varying DEFAULT NULL,
  p_busqueda character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
)
RETURNS SETOF jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
BEGIN
  BEGIN
    v_contexto := public.f_private_compensacion_contexto(
      'CATALOGO_EVIDENCIAS',
      'CONSULTAR'
    );
  EXCEPTION
    WHEN raise_exception THEN
      v_contexto := public.f_private_compensacion_contexto(
        'CONFIGURACION',
        'CONSULTAR'
      );
  END;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', t.id,
    'codigo', t.codigo,
    'nombre', t.nombre,
    'categoria', t.categoria,
    'id_concepto', t.id_concepto,
    'concepto_codigo', c.codigo,
    'concepto_nombre', c.nombre,
    'requiere_beneficiario', t.requiere_beneficiario,
    'requiere_responsable', t.requiere_responsable,
    'requiere_cliente', t.requiere_cliente,
    'requiere_operacion', t.requiere_operacion,
    'configuracion', t.configuracion,
    'id_estado', t.id_estado,
    'estado_nombre', es.nombre,
    'fecha_registro', t.fecha_registro,
    'fecha_actualizacion', t.fecha_actualizacion
  )
  FROM public.tb_compensacion_evento_tipo t
  LEFT JOIN public.tb_compensacion_concepto c ON c.id = t.id_concepto
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE (p_id IS NULL OR t.id = p_id)
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
    AND (p_categoria IS NULL OR t.categoria = UPPER(TRIM(p_categoria)))
    AND (
      p_busqueda IS NULL
      OR t.codigo ILIKE '%' || TRIM(p_busqueda) || '%'
      OR t.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
    )
  ORDER BY t.categoria, t.nombre, t.id;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_tipo(
  p_codigo character varying,
  p_nombre character varying,
  p_categoria character varying,
  p_id_concepto bigint DEFAULT NULL,
  p_requiere_beneficiario boolean DEFAULT true,
  p_requiere_responsable boolean DEFAULT false,
  p_requiere_cliente boolean DEFAULT false,
  p_requiere_operacion boolean DEFAULT false,
  p_configuracion jsonb DEFAULT '{}'::jsonb,
  p_id_estado bigint DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_id_estado bigint;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF NULLIF(TRIM(p_codigo), '') IS NULL OR NULLIF(TRIM(p_nombre), '') IS NULL THEN
    RAISE EXCEPTION 'Codigo y nombre son obligatorios';
  END IF;

  IF p_configuracion IS NULL OR jsonb_typeof(p_configuracion) <> 'object' THEN
    RAISE EXCEPTION 'La configuracion debe ser un objeto JSON';
  END IF;

  IF p_id_concepto IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_concepto WHERE id = p_id_concepto
  ) THEN
    RAISE EXCEPTION 'El concepto seleccionado no existe';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' ORDER BY id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar el tipo de evento';
  END IF;

  INSERT INTO public.tb_compensacion_evento_tipo (
    codigo, nombre, categoria, id_concepto,
    requiere_beneficiario, requiere_responsable,
    requiere_cliente, requiere_operacion,
    configuracion, id_estado, id_usuario
  ) VALUES (
    UPPER(TRIM(p_codigo)), TRIM(p_nombre), UPPER(TRIM(p_categoria)), p_id_concepto,
    COALESCE(p_requiere_beneficiario, true),
    COALESCE(p_requiere_responsable, false),
    COALESCE(p_requiere_cliente, false),
    COALESCE(p_requiere_operacion, false),
    p_configuracion, v_id_estado, v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (SELECT to_jsonb(t) FROM public.tb_compensacion_evento_tipo t WHERE t.id = v_id);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe un tipo de evento con ese codigo';
END;
$$;

CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_evento_tipo(
  p_id bigint,
  p_codigo character varying DEFAULT NULL,
  p_nombre character varying DEFAULT NULL,
  p_categoria character varying DEFAULT NULL,
  p_id_concepto bigint DEFAULT NULL,
  p_limpiar_concepto boolean DEFAULT false,
  p_requiere_beneficiario boolean DEFAULT NULL,
  p_requiere_responsable boolean DEFAULT NULL,
  p_requiere_cliente boolean DEFAULT NULL,
  p_requiere_operacion boolean DEFAULT NULL,
  p_configuracion jsonb DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF NOT EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id = p_id) THEN
    RAISE EXCEPTION 'El tipo de evento no existe';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento
    WHERE id_tipo_evento = p_id
      AND estado_evento IN ('PENDIENTE', 'APROBADO', 'LIQUIDADO')
  ) THEN
    RAISE EXCEPTION 'No se puede editar un tipo usado por eventos enviados o valorizados';
  END IF;

  IF p_configuracion IS NOT NULL AND jsonb_typeof(p_configuracion) <> 'object' THEN
    RAISE EXCEPTION 'La configuracion debe ser un objeto JSON';
  END IF;

  IF p_id_concepto IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_concepto WHERE id = p_id_concepto
  ) THEN
    RAISE EXCEPTION 'El concepto seleccionado no existe';
  END IF;

  UPDATE public.tb_compensacion_evento_tipo
  SET codigo = CASE WHEN p_codigo IS NULL THEN codigo ELSE UPPER(TRIM(p_codigo)) END,
      nombre = CASE WHEN p_nombre IS NULL THEN nombre ELSE TRIM(p_nombre) END,
      categoria = CASE WHEN p_categoria IS NULL THEN categoria ELSE UPPER(TRIM(p_categoria)) END,
      id_concepto = CASE
        WHEN COALESCE(p_limpiar_concepto, false) THEN NULL
        ELSE COALESCE(p_id_concepto, id_concepto)
      END,
      requiere_beneficiario = COALESCE(p_requiere_beneficiario, requiere_beneficiario),
      requiere_responsable = COALESCE(p_requiere_responsable, requiere_responsable),
      requiere_cliente = COALESCE(p_requiere_cliente, requiere_cliente),
      requiere_operacion = COALESCE(p_requiere_operacion, requiere_operacion),
      configuracion = COALESCE(p_configuracion, configuracion),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (SELECT to_jsonb(t) FROM public.tb_compensacion_evento_tipo t WHERE t.id = p_id);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe un tipo de evento con ese codigo';
END;
$$;

-- ============================================================================
-- 3. BANDEJA DE EVENTOS
-- ============================================================================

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

-- ============================================================================
-- 4. REGISTRO Y EDICION DE EVENTOS
-- ============================================================================

-- Captura interna de la tarifa al registrar. No recibe configuracion del cliente.
-- Las tablas versionadas quedan como fuente de compatibilidad, no se vuelven
-- a consultar al aprobar una evidencia nueva que tenga esta captura.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_tarifa_registro(
  p_id_tipo_evento bigint,
  p_id_colaborador bigint,
  p_fecha timestamp with time zone
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_fecha date := (p_fecha AT TIME ZONE 'America/Lima')::date;
  v_asignacion public.tb_compensacion_asignacion%ROWTYPE;
  v_regla public.tb_compensacion_regla%ROWTYPE;
  v_concepto bigint;
BEGIN
  SELECT id_concepto INTO v_concepto
  FROM public.tb_compensacion_evento_tipo WHERE id = p_id_tipo_evento;
  SELECT a.* INTO v_asignacion
  FROM public.tb_compensacion_asignacion a
  JOIN public.tb_estado es ON es.id = a.id_estado AND UPPER(es.nombre) = 'ACTIVO'
  WHERE a.id_colaborador = p_id_colaborador
    AND a.fecha_inicio <= v_fecha AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
  ORDER BY a.fecha_inicio DESC, a.id DESC LIMIT 1;
  SELECT r.* INTO v_regla
  FROM public.f_private_compensacion_reglas_colaborador_fecha(v_asignacion.id_plan, v_fecha, p_id_colaborador) r
  JOIN public.tb_estado es ON es.id = r.id_estado AND UPPER(es.nombre) = 'ACTIVO'
  WHERE r.id_concepto = v_concepto
    AND (r.id_cargo IS NULL OR r.id_cargo = v_asignacion.id_cargo)
    AND (r.id_sucursal IS NULL OR r.id_sucursal = v_asignacion.id_sucursal)
  ORDER BY ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC, r.id DESC LIMIT 1;
  IF v_regla.id IS NULL OR v_regla.tipo_calculo = 'FORMULA' THEN
    RAISE EXCEPTION 'No hay una tarifa aplicable para registrar esta evidencia';
  END IF;
  RETURN jsonb_build_object(
    'politica_tarifa', 'REGISTRO_V1',
    'validez_calificacion', (SELECT configuracion->'validez_calificacion' FROM public.tb_compensacion_evento_tipo WHERE id=p_id_tipo_evento),
    'fecha_captura_tarifa', statement_timestamp(),
    'id_tipo_evento_registro', p_id_tipo_evento,
    'id_beneficiario_registro', p_id_colaborador,
    'id_asignacion_registro', v_asignacion.id,
    'regla_registro', to_jsonb(v_regla)
  );
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_evento_tarifa_registro(bigint,bigint,timestamptz)
  FROM PUBLIC, anon, authenticated;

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

CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_evento(
  p_id bigint,
  p_titulo character varying DEFAULT NULL,
  p_descripcion text DEFAULT NULL,
  p_datos jsonb DEFAULT NULL,
  p_evidencia jsonb DEFAULT NULL,
  p_periodo_imputacion date DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id, 'EDITAR', true
  );

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;

  IF v_evento.estado_evento <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden editar eventos en borrador';
  END IF;

  IF p_datos IS NOT NULL AND jsonb_typeof(p_datos) <> 'object' THEN
    RAISE EXCEPTION 'Los datos deben enviarse como un objeto JSON';
  END IF;

  IF p_evidencia IS NOT NULL AND jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia debe enviarse como un arreglo JSON';
  END IF;

  UPDATE public.tb_compensacion_evento
  SET titulo = CASE WHEN p_titulo IS NULL THEN titulo ELSE NULLIF(TRIM(p_titulo), '') END,
      descripcion = CASE WHEN p_descripcion IS NULL THEN descripcion ELSE NULLIF(TRIM(p_descripcion), '') END,
      datos = COALESCE(p_datos, datos),
      evidencia = COALESCE(p_evidencia, evidencia),
      periodo_imputacion = COALESCE(p_periodo_imputacion, periodo_imputacion),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (SELECT to_jsonb(ev) FROM public.tb_compensacion_evento ev WHERE ev.id = p_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_referencia(
  p_id_evento bigint,
  p_tipo_referencia character varying,
  p_id_cliente bigint DEFAULT NULL,
  p_id_operacion bigint DEFAULT NULL,
  p_identificador_externo character varying DEFAULT NULL,
  p_datos_snapshot jsonb DEFAULT '{}'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_estado character varying;
  v_id bigint;
BEGIN
  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id_evento, 'EDITAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT estado_evento INTO v_estado
  FROM public.tb_compensacion_evento
  WHERE id = p_id_evento;

  IF v_estado <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden agregar referencias a eventos en borrador';
  END IF;

  IF p_id_cliente IS NULL
     AND p_id_operacion IS NULL
     AND NULLIF(TRIM(p_identificador_externo), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar un cliente, operacion o identificador externo';
  END IF;

  IF p_datos_snapshot IS NULL OR jsonb_typeof(p_datos_snapshot) <> 'object' THEN
    RAISE EXCEPTION 'El snapshot debe enviarse como un objeto JSON';
  END IF;

  INSERT INTO public.tb_compensacion_evento_referencia (
    id_evento, tipo_referencia, id_cliente, id_operacion,
    identificador_externo, datos_snapshot, id_usuario
  ) VALUES (
    p_id_evento, UPPER(TRIM(p_tipo_referencia)), p_id_cliente, p_id_operacion,
    NULLIF(TRIM(p_identificador_externo), ''), p_datos_snapshot, v_id_actor
  ) RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(r)
    FROM public.tb_compensacion_evento_referencia r
    WHERE r.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'La referencia ya esta vinculada al evento';
END;
$$;

-- ============================================================================
-- 5. WORKFLOW DE REVISION
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_validar(p_id_evento bigint)
RETURNS void
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_cliente public.tb_cliente%ROWTYPE;
  v_operacion public.tb_operacion_proceso%ROWTYPE;
BEGIN
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id=v_evento.id_tipo_evento;
  IF v_evento.id IS NULL OR v_tipo.codigo<>'TIKTOK_LIVE' THEN RETURN; END IF;
  IF v_evento.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS' THEN
    RAISE EXCEPTION 'TikTok Live se evalúa automáticamente por cliente nuevo; no admite aprobación manual';
  END IF;

  IF (SELECT count(*) FROM public.tb_compensacion_evento_referencia
      WHERE id_evento=p_id_evento AND tipo_referencia='CLIENTE' AND id_cliente IS NOT NULL)<>1
     OR (SELECT count(*) FROM public.tb_compensacion_evento_referencia
      WHERE id_evento=p_id_evento AND tipo_referencia='OPERACION' AND id_operacion IS NOT NULL)<>1 THEN
    RAISE EXCEPTION 'TikTok Live requiere vincular exactamente un cliente y una operación';
  END IF;

  SELECT c.* INTO v_cliente
  FROM public.tb_cliente c
  JOIN public.tb_compensacion_evento_referencia r ON r.id_cliente=c.id
  WHERE r.id_evento=p_id_evento AND r.tipo_referencia='CLIENTE';
  SELECT op.* INTO v_operacion
  FROM public.tb_operacion_proceso op
  JOIN public.tb_compensacion_evento_referencia r ON r.id_operacion=op.id
  WHERE r.id_evento=p_id_evento AND r.tipo_referencia='OPERACION';
  IF v_cliente.id IS NULL OR v_operacion.id IS NULL OR v_operacion.id_cliente IS DISTINCT FROM v_cliente.id THEN
    RAISE EXCEPTION 'La operación debe pertenecer al cliente vinculado';
  END IF;
  IF upper(btrim(coalesce(v_operacion.nombre_estado,'')))<>'PAGADO' THEN
    RAISE EXCEPTION 'La operación de TikTok Live debe estar pagada';
  END IF;
  IF v_operacion.fecha_deposito_cliente IS NULL THEN
    RAISE EXCEPTION 'La operación no tiene fecha de depósito';
  END IF;
  IF NOT coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(v_operacion.id)->>'pagada')::boolean,false)
    OR (public.f_private_compensacion_cliente_nuevo_operacion_estado(v_operacion.id)->>'fecha_pago')::timestamptz
      NOT BETWEEN v_cliente.fecha_registro AND v_cliente.fecha_registro+interval '168 hours' THEN
    RAISE EXCEPTION 'TikTok Live requiere una operación final pagada dentro de siete días del registro del cliente';
  END IF;
  IF EXISTS (SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=v_operacion.id) THEN
    RAISE EXCEPTION 'La operación de TikTok Live fue eliminada';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM jsonb_array_elements(v_evento.evidencia) AS evidencia(item)
    JOIN storage.objects objeto
      ON objeto.bucket_id=evidencia.item->>'bucket'
     AND objeto.name=evidencia.item->>'path'
    WHERE evidencia.item->>'tipo'='IMAGEN_TIKTOK'
      AND objeto.bucket_id='compensaciones-tiktok-live'
  ) THEN
    RAISE EXCEPTION 'Adjunta una imagen de evidencia de TikTok Live antes de enviar';
  END IF;

END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_validar(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_operaciones(p_codigo text,p_dni text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_items jsonb;
  v_codigo text:=nullif(btrim(p_codigo),'');
  v_dni text:=nullif(btrim(p_dni),'');
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
  IF v_codigo IS NULL AND v_dni IS NULL THEN RAISE EXCEPTION 'Ingresa DNI o código de operación'; END IF;
  IF v_codigo IS NOT NULL AND (length(v_codigo)<3 OR length(v_codigo)>100) THEN
    RAISE EXCEPTION 'El código debe tener entre 3 y 100 caracteres';
  END IF;
  IF v_dni IS NOT NULL AND v_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  SELECT COALESCE(jsonb_agg(q.item ORDER BY q.fecha_deposito DESC,q.id DESC),'[]'::jsonb)
  INTO v_items
  FROM (
    SELECT op.id,op.fecha_deposito_cliente AS fecha_deposito,
      jsonb_build_object(
        'id',op.id,'codigo',op.codigo_operacion_deposito_cliente,'id_cliente',c.id,
        'dni',c.numero_documento,'cliente',c.nombre,
        'servicio',op.tipo_servicio,'monto',op.monto_deposito_cliente,
        'fecha_deposito',op.fecha_deposito_cliente,
        'estado',op.nombre_estado,
        'elegible',upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
          AND op.fecha_deposito_cliente IS NOT NULL
          AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean,false)
          AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
          AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)
          AND NOT EXISTS(
            SELECT 1 FROM public.tb_compensacion_evento_referencia er
            JOIN public.tb_compensacion_evento ev ON ev.id=er.id_evento
            JOIN public.tb_compensacion_evento_tipo et ON et.id=ev.id_tipo_evento
            WHERE er.id_operacion=op.id AND et.codigo='TIKTOK_LIVE'
              AND ev.estado_evento NOT IN ('RECHAZADO','ANULADO')
          ),
        'motivo',CASE
          WHEN upper(btrim(coalesce(op.nombre_estado,'')))<>'PAGADO' THEN 'La operación todavía no está pagada'
          WHEN op.fecha_deposito_cliente IS NULL THEN 'La operación no tiene fecha de depósito'
          WHEN NOT coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean,false)
            OR (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz NOT BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
            THEN 'La operación final debe pagarse dentro de siete días del registro del cliente'
          WHEN EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id) THEN 'La operación fue eliminada'
          WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento ev ON ev.id=er.id_evento JOIN public.tb_compensacion_evento_tipo et ON et.id=ev.id_tipo_evento WHERE er.id_operacion=op.id AND et.codigo='TIKTOK_LIVE' AND ev.estado_evento NOT IN ('RECHAZADO','ANULADO')) THEN 'La operación ya está vinculada a otro registro TikTok'
          ELSE NULL END
      ) AS item
    FROM public.tb_operacion_proceso op
    JOIN public.tb_cliente c ON c.id=op.id_cliente
    WHERE (v_dni IS NULL OR c.numero_documento=v_dni)
      AND (v_codigo IS NULL OR strpos(lower(coalesce(op.codigo_operacion_deposito_cliente,'')),lower(v_codigo))>0)
      AND (v_dni IS NULL OR op.dni_cliente IS NULL OR op.dni_cliente=v_dni)
      AND upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
      AND op.fecha_deposito_cliente IS NOT NULL
    ORDER BY op.fecha_deposito_cliente DESC NULLS LAST,op.id DESC
    LIMIT 10
  ) q;
  RETURN jsonb_build_object('items',v_items);
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_enviar(
  p_id bigint,
  p_comentario text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_id_actor bigint;
  v_paso integer;
BEGIN
  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id, 'REGISTRAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;

  IF v_evento.estado_evento <> 'BORRADOR' THEN
    RAISE EXCEPTION 'Solo se pueden enviar eventos en borrador';
  END IF;

  IF v_tipo.requiere_beneficiario AND v_evento.id_colaborador_beneficiario IS NULL THEN
    RAISE EXCEPTION 'Falta el colaborador beneficiario';
  END IF;

  IF v_tipo.requiere_responsable AND v_evento.id_colaborador_responsable IS NULL THEN
    RAISE EXCEPTION 'Falta el colaborador responsable';
  END IF;

  IF v_tipo.requiere_cliente AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND tipo_referencia = 'CLIENTE'
      AND (id_cliente IS NOT NULL OR (
        v_tipo.codigo IN ('LLAMADA_CONTACTO', 'SEGURIDAD_TARJETA')
        AND identificador_externo ~ '^[0-9]{8}$'
        AND length(btrim(COALESCE(datos_snapshot->>'nombre',''))) > 0
      ))
  ) THEN
    RAISE EXCEPTION 'El evento requiere una referencia de cliente';
  END IF;

  -- En REFERIDO la operacion aun no existe necesariamente al registrar; el
  -- resolver especializado la exige y la vincula antes de aprobar.
  IF v_tipo.requiere_operacion
     AND v_tipo.categoria <> 'REFERIDO'
     AND NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_referencia
    WHERE id_evento = p_id AND id_operacion IS NOT NULL
  ) THEN
    RAISE EXCEPTION 'El evento requiere una referencia de operacion';
  END IF;

  PERFORM public.f_private_compensacion_tiktok_validar(p_id);

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_concepto c
    WHERE c.id = v_tipo.id_concepto
      AND c.requiere_evidencia
      AND v_tipo.codigo <> 'PROPUESTA_INNOVACION'
      AND jsonb_array_length(v_evento.evidencia) = 0
  ) THEN
    RAISE EXCEPTION 'El concepto requiere evidencia antes de enviar';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision
  WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REGISTRO', 'ENVIADO', NULLIF(TRIM(p_comentario), ''),
    v_id_actor, jsonb_build_object('estado_anterior', 'BORRADOR')
  );

  UPDATE public.tb_compensacion_evento
  SET estado_evento = 'PENDIENTE',
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'PENDIENTE',
    'mensaje', 'Evento enviado a revision'
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_resolver(
  p_id bigint,
  p_decision character varying,
  p_comentario text DEFAULT NULL,
  p_base_calculo numeric DEFAULT NULL,
  p_cantidad numeric DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_regla public.tb_compensacion_regla%ROWTYPE;
  v_id_actor bigint;
  v_decision character varying := UPPER(TRIM(COALESCE(p_decision, '')));
  v_id_asignacion bigint;
  v_id_plan_version bigint;
  v_id_cargo bigint;
  v_id_sucursal bigint;
  v_base numeric(16, 4);
  v_cantidad numeric(16, 4);
  v_valor_rango numeric(16, 4);
  v_tarifa numeric(16, 6);
  v_importe numeric(14, 2);
  v_paso integer;
  v_snapshot jsonb;
  v_meta jsonb;
  v_meta_plan bigint;
  v_tope_jefatura numeric;
  v_acumulado_jefatura numeric;
  v_economia_innovacion jsonb;
  v_chats_meta jsonb;
BEGIN
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id,
    CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;

  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver eventos pendientes';
  END IF;

  IF v_id_actor = v_evento.id_usuario_registra THEN
    RAISE EXCEPTION 'El usuario que registro el evento no puede resolverlo';
  END IF;

  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo del rechazo';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo = v_evento.periodo_imputacion
      AND pe.estado_periodo = 'CERRADO'
  ) THEN
    RAISE EXCEPTION 'El periodo de imputacion ya se encuentra cerrado';
  END IF;

  IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_decision='APROBADO' THEN
    IF NULLIF(btrim(p_comentario),'') IS NULL THEN RAISE EXCEPTION 'Indique el motivo de aprobacion'; END IF;
    IF NOT public.f_private_compensacion_innovacion_comprobada(p_id) THEN
      -- El CHECK vigente exige un importe: cero conserva la aprobacion sin abono.
      UPDATE public.tb_compensacion_evento SET estado_evento='APROBADO', importe_aprobado=0,
        criterios_validacion_snapshot=criterios_validacion_snapshot || jsonb_build_object('innovacion_aprobacion',
          jsonb_build_object('id_usuario',v_id_actor,'fecha',clock_timestamp(),'motivo',btrim(p_comentario))),
        fecha_actualizacion=clock_timestamp() WHERE id=p_id;
      INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
        SELECT p_id,COALESCE(MAX(numero_paso),0)+1,'APROBACION_PROPUESTA','APROBADO',btrim(p_comentario),v_id_actor,
          jsonb_build_object('implementacion_pendiente',true) FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
      RETURN jsonb_build_object('id',p_id,'estado_evento','APROBADO','importe_aprobado',0,
        'mensaje','Propuesta aprobada; comision pendiente de implementacion comprobada');
    END IF;
    PERFORM public.f_private_compensacion_innovacion_distinta(p_id);
    IF COALESCE(p_cantidad,1)<>1 OR COALESCE(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'La innovacion reconoce una sola propuesta';
    END IF;
  END IF;

  IF v_decision = 'APROBADO' THEN
    IF v_tipo.codigo='CALIFICACION_PRESENCIAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
      JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_evento.id_colaborador_beneficiario AND u.id_rol=3) AND NOT EXISTS(
        SELECT 1 FROM public.tb_compensacion_evento_referencia ref
        CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) d
        JOIN public.tb_operacion_proceso op ON op.id=(d->>'id')::bigint
        WHERE ref.id_evento=v_evento.id AND ref.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento'
          AND (d->>'servicio'='Pago Deuda' OR (op.comision_servicio IN(1,2) AND coalesce(op.comision_minima_servicio,0)=0))) THEN
      RAISE EXCEPTION 'La calificacion de Jefatura requiere Pago Deuda final o efectivizacion general de 1%% o 2%%, sin tasa fija/preferencial';
    END IF;
    PERFORM public.f_private_compensacion_atc_trazabilidad_validar(p_id);
    PERFORM public.f_private_compensacion_tiktok_validar(p_id);
    IF v_tipo.categoria='REFERIDO' THEN
      PERFORM public.f_private_compensacion_referido_validar(p_id,p_base_calculo,p_cantidad);
    END IF;
    IF v_tipo.codigo = 'CALIFICACION_PRESENCIAL' AND NOT public.f_private_compensacion_calificacion_valida(
      v_evento.datos, v_evento.descripcion, v_evento.id_colaborador_beneficiario,
      v_evento.criterios_validacion_snapshot->'validez_calificacion'
    ) THEN
      RAISE EXCEPTION 'La calificación no cumple los requisitos de validez (4 o 5 estrellas y campos requeridos)';
    END IF;
    IF v_evento.id_colaborador_beneficiario IS NULL THEN
      RAISE EXCEPTION 'No se puede aprobar un evento sin beneficiario';
    END IF;

    IF v_tipo.id_concepto IS NULL THEN
      RAISE EXCEPTION 'El tipo de evento no tiene un concepto de compensacion configurado';
    END IF;

    IF EXISTS (
      SELECT 1
      FROM public.tb_compensacion_evento_referencia actual
      JOIN public.tb_compensacion_evento_referencia otra
        ON otra.id_evento <> actual.id_evento
       AND (
         (actual.id_operacion IS NOT NULL AND otra.id_operacion = actual.id_operacion)
         OR (
           actual.identificador_externo IS NOT NULL
           AND otra.tipo_referencia = actual.tipo_referencia
           AND otra.identificador_externo = actual.identificador_externo
         )
       )
      JOIN public.tb_compensacion_evento ev_otra ON ev_otra.id = otra.id_evento
      WHERE actual.id_evento = p_id
        AND ev_otra.id_tipo_evento = v_evento.id_tipo_evento
        AND ev_otra.estado_evento IN ('APROBADO', 'LIQUIDADO')
    ) THEN
      RAISE EXCEPTION 'La evidencia ya fue aprobada para este tipo de evento';
    END IF;

    IF v_evento.criterios_validacion_snapshot ->> 'politica_tarifa' = 'REGISTRO_V1' THEN
      IF (v_evento.criterios_validacion_snapshot ->> 'id_tipo_evento_registro')::bigint IS DISTINCT FROM v_tipo.id
         OR (v_evento.criterios_validacion_snapshot ->> 'id_beneficiario_registro')::bigint IS DISTINCT FROM v_evento.id_colaborador_beneficiario THEN
        RAISE EXCEPTION 'La tarifa registrada no corresponde a esta evidencia';
      END IF;
      SELECT * INTO v_regla FROM jsonb_populate_record(
        NULL::public.tb_compensacion_regla, v_evento.criterios_validacion_snapshot -> 'regla_registro'
      );
      IF v_regla.id_concepto IS DISTINCT FROM v_tipo.id_concepto THEN
        RAISE EXCEPTION 'El concepto cambio desde el registro. Revise la evidencia';
      END IF;
      v_id_asignacion := (v_evento.criterios_validacion_snapshot ->> 'id_asignacion_registro')::bigint;
      v_id_plan_version := v_regla.id_plan_version;
    ELSE
      -- Compatibilidad explicita: no inventar snapshots de registros antiguos.
      SELECT a.id, a.id_cargo, a.id_sucursal, pv.id
      INTO v_id_asignacion, v_id_cargo, v_id_sucursal, v_id_plan_version
      FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_plan_version pv
        ON pv.id_plan = a.id_plan
       AND pv.estado_version = 'PUBLICADA'
       AND pv.fecha_inicio <= v_evento.fecha_evento::date
       AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= v_evento.fecha_evento::date)
      WHERE a.id_colaborador = v_evento.id_colaborador_beneficiario
        AND a.fecha_inicio <= v_evento.fecha_evento::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_evento.fecha_evento::date)
      ORDER BY a.fecha_inicio DESC, pv.numero_version DESC, a.id DESC
      LIMIT 1;

      IF v_id_asignacion IS NULL THEN
        RAISE EXCEPTION 'El beneficiario no tiene asignacion y matriz publicada para la fecha del evento';
      END IF;

      SELECT r.* INTO v_regla
      FROM public.tb_compensacion_regla r
      JOIN public.tb_estado es ON es.id = r.id_estado
      WHERE r.id_plan_version = v_id_plan_version
        AND r.id_concepto = v_tipo.id_concepto
        AND (r.id_cargo IS NULL OR r.id_cargo = v_id_cargo)
        AND (r.id_sucursal IS NULL OR r.id_sucursal = v_id_sucursal)
        AND UPPER(es.nombre) = 'ACTIVO'
      ORDER BY
        ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
        r.prioridad DESC,
        r.id DESC
      LIMIT 1;
    END IF;

    IF v_regla.id IS NULL THEN
      RAISE EXCEPTION 'No existe una regla activa aplicable al evento';
    END IF;

    IF v_tipo.codigo='PROPUESTA_INNOVACION' AND
      (v_regla.tipo_calculo NOT IN ('FIJO','POR_UNIDAD') OR v_regla.monto IS DISTINCT FROM 50::numeric) THEN
      RAISE EXCEPTION 'La regla de innovacion debe reconocer S/50 por propuesta implementada';
    END IF;

    IF v_tipo.codigo='META_AREA' THEN
      RAISE EXCEPTION 'La bolsa de sede se calcula automaticamente en Liquidaciones';
    END IF;
    IF v_tipo.codigo='META_SEDE_SAFETYPAY' THEN
      -- Eventos distintos del mismo beneficiario/mes comparten un lock transaccional.
      -- La consulta de duplicados se ejecuta despues de esperar al primer revisor.
      PERFORM pg_advisory_xact_lock(hashtextextended(
        'compensacion:jefatura:'||v_evento.id_colaborador_beneficiario::text||':'||
        v_evento.periodo_imputacion::text||':'||v_tipo.id_concepto::text,0));
      SELECT a.id_plan,a.id_sucursal,a.id_cargo INTO v_meta_plan,v_id_sucursal,v_id_cargo
      FROM public.tb_compensacion_asignacion a WHERE a.id=v_id_asignacion;
      IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_cargo WHERE id=v_id_cargo AND codigo='JEFE_TIENDA') THEN
        RAISE EXCEPTION 'El bono de jefatura requiere cargo Jefe de Tienda';
      END IF;
      IF v_regla.tipo_calculo<>'FIJO' OR COALESCE(p_cantidad,1)<>1 THEN
        RAISE EXCEPTION 'El bono de jefatura es un importe mensual fijo';
      END IF;
      v_meta:=public.f_private_compensacion_meta_evaluar(v_meta_plan,v_id_sucursal,v_evento.periodo_imputacion);
      IF COALESCE((v_meta->>'valor_meta')::numeric,0)<=0 OR
        COALESCE((v_meta->>'porcentaje')::numeric,0)<100 THEN
        RAISE EXCEPTION 'La sede no alcanzo la meta requerida para jefatura';
      END IF;
      v_chats_meta:=public.f_private_compensacion_meta_sede_chats(v_id_sucursal,v_evento.periodo_imputacion);
      IF (v_chats_meta->>'confirmados')::bigint>0 THEN
        RAISE EXCEPTION 'El bono no aplica: existe descuido de chats confirmado en la sede y mes';
      END IF;
      IF (v_chats_meta->>'pendientes')::bigint>0 THEN
        RAISE EXCEPTION 'El bono sigue en revision: hay reportes de chats pendientes; no esta anulado';
      END IF;
      IF jsonb_array_length(v_evento.evidencia)=0 OR NULLIF(btrim(p_comentario),'') IS NULL OR
        v_evento.criterios_validacion_snapshot#>>'{revision_meta_jefatura,id_usuario}' IS DISTINCT FROM v_id_actor::text OR
        v_evento.criterios_validacion_snapshot#>>'{revision_meta_jefatura,politica}' IS DISTINCT FROM 'META_100_CHATS_V2' OR
        v_evento.criterios_validacion_snapshot#>'{revision_meta_jefatura,sin_chats_descuidados}' IS DISTINCT FROM 'true'::jsonb THEN
        RAISE EXCEPTION 'Confirma ausencia de descuido de chats con evidencia y comentario';
      END IF;
      IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
        WHERE ev.id<>p_id AND ev.id_colaborador_beneficiario=v_evento.id_colaborador_beneficiario
          AND ev.periodo_imputacion=v_evento.periodo_imputacion AND t.id_concepto=v_tipo.id_concepto
          AND ev.estado_evento IN('APROBADO','LIQUIDADO')) THEN
        RAISE EXCEPTION 'El bono de jefatura ya fue aprobado para este mes';
      END IF;
    END IF;

    v_base := COALESCE(p_base_calculo, 0);
    v_cantidad := COALESCE(p_cantidad, 1);

    IF v_regla.tipo_calculo = 'PORCENTAJE' AND p_base_calculo IS NULL THEN
      RAISE EXCEPTION 'La regla porcentual requiere una base de calculo explicita';
    END IF;

    IF v_base < 0 OR v_cantidad < 0 THEN
      RAISE EXCEPTION 'La base y la cantidad no pueden ser negativas';
    END IF;

    v_valor_rango := CASE
      WHEN v_regla.tipo_calculo = 'PORCENTAJE' THEN v_base
      ELSE v_cantidad
    END;

    IF v_regla.valor_minimo IS NOT NULL
       AND v_valor_rango < v_regla.valor_minimo THEN
      RAISE EXCEPTION 'El valor de calculo no alcanza el minimo de la regla';
    END IF;

    IF v_regla.valor_maximo IS NOT NULL
       AND v_valor_rango > v_regla.valor_maximo THEN
      RAISE EXCEPTION 'El valor de calculo supera el maximo de la regla';
    END IF;

    CASE v_regla.tipo_calculo
      WHEN 'FIJO' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_regla.monto, 2);
      WHEN 'PORCENTAJE' THEN
        v_tarifa := v_regla.porcentaje;
        v_importe := ROUND(v_base * v_regla.porcentaje / 100, 2);
      WHEN 'POR_MINUTO' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_HORA' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_DIA' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_UNIDAD' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      ELSE
        RAISE EXCEPTION 'Las reglas FORMULA requieren un calculador especializado';
    END CASE;

    IF v_regla.tope_importe IS NOT NULL THEN
      v_importe := LEAST(v_importe, v_regla.tope_importe);
    END IF;
    IF v_tipo.codigo='PROPUESTA_INNOVACION' THEN
      -- La tarifa procede de la regla validada; el importe puede quedar limitado.
      v_economia_innovacion := jsonb_build_object('tarifa_regla',v_tarifa,
        'importe_antes_tope_jefatura',v_importe,'tope_regla',v_regla.tope_importe);
    END IF;
    IF v_tipo.codigo IN('PROPUESTA_INNOVACION','META_SEDE_SAFETYPAY') AND EXISTS(
      SELECT 1 FROM public.tb_compensacion_cargo WHERE id=(SELECT id_cargo FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion) AND codigo='JEFE_TIENDA') THEN
      PERFORM pg_advisory_xact_lock(hashtextextended('jefatura:meta-innovacion:'||v_evento.id_colaborador_beneficiario||':'||v_evento.periodo_imputacion,0));
      SELECT coalesce((v_regla.configuracion->>'acumulado_maximo_con_meta')::numeric,
        (SELECT (r.configuracion->>'acumulado_maximo_con_meta')::numeric
           FROM public.f_private_compensacion_reglas_colaborador_fecha(
             (SELECT id_plan FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion),
             (v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date,v_evento.id_colaborador_beneficiario) r
          JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_INNOVACION'
          WHERE r.id_plan_version=v_id_plan_version AND r.id_cargo=(SELECT id_cargo FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion)
            AND (r.id_sucursal IS NULL OR r.id_sucursal=(SELECT id_sucursal FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion))
          ORDER BY r.prioridad DESC,r.id DESC LIMIT 1)) INTO v_tope_jefatura;
      SELECT coalesce(sum(e.importe_aprobado),0) INTO v_acumulado_jefatura FROM public.tb_compensacion_evento e
        JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
        WHERE e.id<>v_evento.id AND e.id_colaborador_beneficiario=v_evento.id_colaborador_beneficiario
          AND e.periodo_imputacion=v_evento.periodo_imputacion AND t.codigo IN('PROPUESTA_INNOVACION','META_SEDE_SAFETYPAY')
          AND e.estado_evento IN('APROBADO','LIQUIDADO');
      IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_tope_jefatura IS NOT NULL THEN
        -- Comprobar una implementacion real no depende del margen economico.
        -- El mismo lock serializa meta e innovaciones del beneficiario/mes.
        v_importe := LEAST(v_importe,GREATEST(0,v_tope_jefatura-v_acumulado_jefatura));
        v_economia_innovacion := v_economia_innovacion || jsonb_build_object(
          'tope_jefatura',v_tope_jefatura,'acumulado_previo',v_acumulado_jefatura,
          'margen_disponible',GREATEST(0,v_tope_jefatura-v_acumulado_jefatura));
      ELSIF v_tope_jefatura IS NOT NULL AND v_importe+v_acumulado_jefatura>v_tope_jefatura THEN
        RAISE EXCEPTION 'La suma de meta e innovacion supera el tope mensual configurado de %',v_tope_jefatura;
      END IF;
    END IF;

    v_snapshot := v_evento.criterios_validacion_snapshot || jsonb_build_object(
      'id_tipo_evento', v_tipo.id,
      'tipo_codigo', v_tipo.codigo,
      'configuracion_tipo', v_tipo.configuracion,
      'id_asignacion', v_id_asignacion,
      'id_plan_version', v_id_plan_version,
      'id_regla', v_regla.id,
      'tipo_calculo', v_regla.tipo_calculo,
      'configuracion_regla', v_regla.configuracion,
      'tope_importe', v_regla.tope_importe,
      'meta_sede_aprobacion',v_meta,
      'fecha_calculo', now()
    );
    IF v_tipo.codigo='PROPUESTA_INNOVACION' THEN
      v_snapshot := v_snapshot || jsonb_build_object('innovacion_economia',v_economia_innovacion ||
        jsonb_build_object('importe_habilitado',v_importe,'estado',CASE WHEN v_importe=0 THEN 'SIN_MARGEN'
          WHEN v_importe<v_tarifa THEN 'LIMITADO_POR_TOPE' ELSE 'HABILITADO' END));
    END IF;

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'APROBADO',
        id_regla_aplicada = v_regla.id,
        base_calculo = v_base,
        cantidad = v_cantidad,
        tarifa_aplicada = v_tarifa,
        importe_aprobado = v_importe,
        criterios_validacion_snapshot = v_snapshot,
        fecha_actualizacion = now()
    WHERE id = p_id;
  ELSE
    v_snapshot := jsonb_build_object(
      'estado_anterior', 'PENDIENTE',
      'motivo', TRIM(p_comentario)
    );

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'RECHAZADO',
        fecha_actualizacion = now()
    WHERE id = p_id;
  END IF;

  IF v_tipo.categoria='REFERIDO' THEN
    PERFORM public.f_private_compensacion_referido_confirmar(p_id);
  END IF;
  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision
  WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REVISION', v_decision, NULLIF(TRIM(p_comentario), ''),
    v_id_actor, COALESCE(v_snapshot, '{}'::jsonb)
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', v_decision,
    'importe_aprobado', CASE WHEN v_decision = 'APROBADO' THEN v_importe ELSE NULL END,
    'mensaje', CASE
      WHEN v_decision = 'APROBADO' THEN 'Evento aprobado y valorizado'
      ELSE 'Evento rechazado'
    END
  );
END;
$$;

-- Declaracion del revisor, no automatizacion ni lectura de Pancake.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_meta_jefatura_resolver(
  p_id bigint,p_comentario text,p_cuotas_cumplidas boolean DEFAULT NULL,
  p_calidad_cumplida boolean DEFAULT NULL,p_sin_chats_descuidados boolean DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_contexto jsonb;
BEGIN
  v_contexto:=public.f_private_compensacion_evento_validar_alcance(p_id,'APROBAR',true);
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE ev.id=p_id AND t.codigo='META_SEDE_SAFETYPAY' AND ev.estado_evento='PENDIENTE') THEN
    RAISE EXCEPTION 'Selecciona una evidencia pendiente de meta de jefatura';
  END IF;
  -- Parametros antiguos conservados por compatibilidad; no validan ni acreditan cuotas/calidad.
  IF p_sin_chats_descuidados IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Confirma ausencia de descuido de chats';
  END IF;
  UPDATE public.tb_compensacion_evento SET criterios_validacion_snapshot=criterios_validacion_snapshot||jsonb_build_object(
    'revision_meta_jefatura',jsonb_build_object('id_usuario',(v_contexto->>'id_usuario')::bigint,'fecha',now(),
      'politica','META_100_CHATS_V2','sin_chats_descuidados',p_sin_chats_descuidados,
      'metodo','DECLARACION_REVISOR_CON_EVIDENCIA')) WHERE id=p_id;
  RETURN public.f_post_tb_compensacion_evento_resolver(p_id,'APROBADO',p_comentario);
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_meta_jefatura_resolver(bigint,text,boolean,boolean,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_meta_jefatura_resolver(bigint,text,boolean,boolean,boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_observar(
  p_id bigint,
  p_comentario text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_estado character varying;
  v_paso integer;
BEGIN
  IF NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar la observacion';
  END IF;

  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id, 'REVISAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT estado_evento INTO v_estado
  FROM public.tb_compensacion_evento
  WHERE id = p_id;

  IF v_estado <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden observar eventos pendientes';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision
  WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REVISION', 'OBSERVADO', TRIM(p_comentario),
    v_id_actor, jsonb_build_object('estado_nuevo', 'BORRADOR')
  );

  UPDATE public.tb_compensacion_evento
  SET estado_evento = 'BORRADOR',
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'BORRADOR',
    'mensaje', 'Evento devuelto con observaciones'
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_anular(
  p_id bigint,
  p_motivo text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_estado character varying;
  v_paso integer;
BEGIN
  IF NULLIF(TRIM(p_motivo), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo de anulacion';
  END IF;

  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id, 'EDITAR', true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT estado_evento INTO v_estado
  FROM public.tb_compensacion_evento
  WHERE id = p_id;

  IF v_estado NOT IN ('BORRADOR', 'PENDIENTE', 'RECHAZADO') THEN
    RAISE EXCEPTION 'El evento ya fue valorizado o anulado y no puede modificarse';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision
  WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'ANULACION', 'ANULADO', TRIM(p_motivo),
    v_id_actor, jsonb_build_object('estado_anterior', v_estado)
  );

  UPDATE public.tb_compensacion_evento
  SET estado_evento = 'ANULADO',
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'ANULADO',
    'mensaje', 'Evento anulado con trazabilidad'
  );
END;
$$;

-- ============================================================================
-- LLAMADAS: flujo simple, sin elegir beneficiario ni crear clientes ficticios.
-- El documento externo conserva la identidad que el operador registró.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_llamada_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public, auth
AS $$
DECLARE v_contexto jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('CATALOGO_EVIDENCIAS', 'CONSULTAR');
  RETURN jsonb_build_object(
    'id_usuario', (v_contexto->>'id_usuario')::bigint,
    'id_colaborador', NULLIF(v_contexto->>'id_colaborador','')::bigint,
    'puede_registrar', COALESCE((v_contexto->>'puede_registrar')::boolean,false),
    'puede_aprobar', COALESCE((v_contexto->>'puede_aprobar')::boolean,false),
    'puede_revisar', COALESCE((v_contexto->>'puede_revisar')::boolean,false)
  );
END;
$$;

-- Tarjetas usa capacidades de su propia ruta, no las del catalogo compartido.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_tarjeta_contexto()
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE ctx jsonb;
BEGIN
  ctx := public.f_private_compensacion_contexto('TARJETAS','CONSULTAR');
  RETURN jsonb_build_object(
    'id_usuario',(ctx->>'id_usuario')::bigint,
    'id_colaborador',NULLIF(ctx->>'id_colaborador','')::bigint,
    'puede_registrar',COALESCE((ctx->>'puede_registrar')::boolean,false),
    'puede_aprobar',COALESCE((ctx->>'puede_aprobar')::boolean,false),
    'puede_revisar',COALESCE((ctx->>'puede_revisar')::boolean,false)
  );
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_tarjeta_contexto() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tarjeta_contexto() TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada(
  p_dni character varying, p_nombre character varying, p_clave uuid
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth SET timezone = 'America/Lima'
AS $$
DECLARE v_contexto jsonb; v_colaborador bigint; v_tipo bigint; v_evento jsonb;
  v_fecha timestamptz := now(); v_clave text; v_existente public.tb_compensacion_evento%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_llamada_contexto('REGISTRAR');
  v_colaborador := NULLIF(v_contexto->>'id_colaborador','')::bigint;
  IF v_colaborador IS NULL THEN
    RAISE EXCEPTION 'Tu usuario no tiene un colaborador activo asociado. Solicita que vinculen tu cuenta.';
  END IF;
  IF p_dni IS NULL OR btrim(p_dni) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  IF p_nombre IS NULL OR length(btrim(p_nombre)) = 0 OR length(btrim(p_nombre)) > 200 THEN
    RAISE EXCEPTION 'Ingresa el nombre del cliente (máximo 200 caracteres)';
  END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_clave := 'LLAMADA:' || (v_contexto->>'id_usuario') || ':' || p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_clave,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=v_clave;
  IF FOUND THEN
    IF v_existente.datos->>'cliente_documento' IS DISTINCT FROM btrim(p_dni)
       OR v_existente.datos->>'cliente_nombre' IS DISTINCT FROM btrim(p_nombre) THEN
      RAISE EXCEPTION 'La clave de registro ya corresponde a otra llamada';
    END IF;
    RETURN jsonb_build_object('id',v_existente.id,'estado_evento',v_existente.estado_evento);
  END IF;
  SELECT t.id INTO v_tipo FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE t.codigo='LLAMADA_CONTACTO' AND t.categoria='LLAMADA';
  IF v_tipo IS NULL THEN RAISE EXCEPTION 'El registro de llamadas no está habilitado'; END IF;
  v_evento := public.f_post_tb_compensacion_evento(
    p_id_tipo_evento => v_tipo, p_fecha_evento => v_fecha,
    p_id_colaborador_beneficiario => v_colaborador,
    p_periodo_imputacion => date_trunc('month',v_fecha AT TIME ZONE 'America/Lima')::date,
    p_clave_origen => v_clave::varchar,
    p_datos => jsonb_build_object('cliente_documento',btrim(p_dni),'cliente_nombre',btrim(p_nombre)),
    -- Sustento estructurado de captura, no prueba externa ni aprobación automática.
    p_evidencia => jsonb_build_array(jsonb_build_object('tipo','REGISTRO_LLAMADA',
      'documento',btrim(p_dni),'nombre',btrim(p_nombre),'fecha',v_fecha,
      'id_usuario_registra',(v_contexto->>'id_usuario')::bigint)),
    p_referencias => jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE',
      'identificador_externo',btrim(p_dni),'datos_snapshot',jsonb_build_object('documento',btrim(p_dni),'nombre',btrim(p_nombre))))
  );
  -- Ambas funciones se ejecutan dentro de la misma transacción RPC.
  RETURN public.f_post_tb_compensacion_evento_enviar((v_evento->>'id')::bigint);
END;
$$;

-- TARJETAS DE TERCEROS: captura simple, beneficiario desde sesión y envío atómico.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_tarjeta_tercero(
  p_dni character varying, p_nombre character varying, p_fecha date,
  p_notas character varying, p_clave uuid
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, auth SET timezone = 'America/Lima'
AS $$
DECLARE v_contexto jsonb; v_colaborador bigint; v_tipo bigint; v_evento jsonb;
  v_clave text; v_existente public.tb_compensacion_evento%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('TARJETAS', 'REGISTRAR');
  v_colaborador := NULLIF(v_contexto->>'id_colaborador','')::bigint;
  IF v_colaborador IS NULL THEN
    RAISE EXCEPTION 'Tu usuario no tiene un colaborador activo asociado. Solicita que vinculen tu cuenta.';
  END IF;
  IF p_dni IS NULL OR btrim(p_dni) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  IF p_nombre IS NULL OR length(btrim(p_nombre)) NOT BETWEEN 1 AND 200 THEN
    RAISE EXCEPTION 'Ingresa el nombre del cliente (máximo 200 caracteres)';
  END IF;
  IF p_fecha IS NULL OR p_fecha > (now() AT TIME ZONE 'America/Lima')::date THEN
    RAISE EXCEPTION 'Ingresa una fecha de detección válida, no futura';
  END IF;
  IF length(COALESCE(p_notas,'')) > 2000 THEN RAISE EXCEPTION 'Las notas admiten máximo 2000 caracteres'; END IF;
  IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro'; END IF;
  v_clave := 'TARJETA_TERCERO:' || (v_contexto->>'id_usuario') || ':' || p_clave::text;
  PERFORM pg_advisory_xact_lock(hashtextextended(v_clave,0));
  SELECT * INTO v_existente FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=v_clave;
  IF FOUND THEN
    IF v_existente.datos->>'cliente_documento' IS DISTINCT FROM btrim(p_dni)
       OR v_existente.datos->>'cliente_nombre' IS DISTINCT FROM btrim(p_nombre)
       OR v_existente.datos->>'fecha_detectada' IS DISTINCT FROM p_fecha::text
       OR COALESCE(v_existente.descripcion,'') IS DISTINCT FROM btrim(COALESCE(p_notas,'')) THEN
      RAISE EXCEPTION 'La clave de registro ya corresponde a otra tarjeta';
    END IF;
    RETURN jsonb_build_object('id',v_existente.id,'estado_evento',v_existente.estado_evento);
  END IF;
  SELECT t.id INTO v_tipo FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE t.codigo='SEGURIDAD_TARJETA' AND t.categoria='TARJETA_TERCERO';
  IF v_tipo IS NULL THEN RAISE EXCEPTION 'El registro de tarjetas no está habilitado'; END IF;
  v_evento := public.f_post_tb_compensacion_evento(
    p_id_tipo_evento => v_tipo,
    p_fecha_evento => p_fecha::timestamp AT TIME ZONE 'America/Lima',
    p_id_colaborador_beneficiario => v_colaborador,
    p_periodo_imputacion => date_trunc('month',p_fecha)::date,
    p_clave_origen => v_clave::varchar,
    p_descripcion => NULLIF(btrim(COALESCE(p_notas,'')),''),
    p_datos => jsonb_build_object('cliente_documento',btrim(p_dni),'cliente_nombre',btrim(p_nombre),'fecha_detectada',p_fecha),
    -- Registro declarado por el operador: no simula foto, tarjeta ni verificación externa.
    p_evidencia => jsonb_build_array(jsonb_build_object('tipo','REGISTRO_TARJETA_TERCERO',
      'documento',btrim(p_dni),'nombre',btrim(p_nombre),'fecha_detectada',p_fecha,
      'id_usuario_registra',(v_contexto->>'id_usuario')::bigint)),
    p_referencias => jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE',
      'identificador_externo',btrim(p_dni),'datos_snapshot',jsonb_build_object('documento',btrim(p_dni),'nombre',btrim(p_nombre))))
  );
  RETURN public.f_post_tb_compensacion_evento_enviar((v_evento->>'id')::bigint);
END;
$$;

-- CALIFICACIONES: política acotada y bandeja propia, sin mezclar bonos mensuales.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_calificacion_valida(
  p_datos jsonb,p_comentario text,p_asesor bigint,p_politica jsonb
)
RETURNS boolean LANGUAGE sql IMMUTABLE SET search_path=public
AS $$
  SELECT COALESCE(p_datos->>'estrellas' IN ('4','5'),false)
    AND (NOT COALESCE((p_politica->>'dni_obligatorio')::boolean,true)
      OR COALESCE(p_datos->>'cliente_documento' ~ '^[0-9]{8}$',false))
    AND (NOT COALESCE((p_politica->>'comentario_obligatorio')::boolean,false)
      OR length(btrim(COALESCE(p_comentario,'')))>0)
    AND (NOT COALESCE((p_politica->>'asesor_obligatorio')::boolean,false) OR p_asesor IS NOT NULL);
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_calificacion_valida(jsonb,text,bigint,jsonb) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_put_compensacion_calificacion_validez(
  p_dni_obligatorio boolean,p_comentario_obligatorio boolean,p_asesor_obligatorio boolean
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE v_contexto jsonb; v_policy jsonb;
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('CONFIGURACION','CONFIGURAR');
  IF p_dni_obligatorio IS NULL OR p_comentario_obligatorio IS NULL OR p_asesor_obligatorio IS NULL THEN
    RAISE EXCEPTION 'Indica los tres requisitos de validez';
  END IF;
  v_policy:=jsonb_build_object('dni_obligatorio',p_dni_obligatorio,
    'comentario_obligatorio',p_comentario_obligatorio,'asesor_obligatorio',p_asesor_obligatorio);
  UPDATE public.tb_compensacion_evento_tipo SET configuracion=configuracion||jsonb_build_object('validez_calificacion',v_policy),
    id_usuario=(v_contexto->>'id_usuario')::bigint,fecha_actualizacion=now()
    WHERE codigo='CALIFICACION_PRESENCIAL';
  IF NOT FOUND THEN RAISE EXCEPTION 'No está habilitada la calificación presencial'; END IF;
  RETURN v_policy;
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
    WHERE te.codigo='CALIFICACION_PRESENCIAL'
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

-- PERMISOS DE EJECUCION
-- ============================================================================

DO $permissions$
DECLARE
  v_function regprocedure;
BEGIN
  FOR v_function IN
    SELECT p.oid::regprocedure
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.proname = ANY (ARRAY[
        'f_get_tb_compensacion_evento_tipo',
        'f_post_tb_compensacion_evento_tipo',
        'f_patch_tb_compensacion_evento_tipo',
        'f_get_tb_compensacion_evento',
        'f_post_tb_compensacion_evento',
        'f_patch_tb_compensacion_evento',
        'f_post_tb_compensacion_evento_referencia',
        'f_post_tb_compensacion_evento_enviar',
        'f_get_compensacion_llamada_contexto',
        'f_post_compensacion_llamada',
        'f_post_compensacion_tarjeta_tercero',
        'f_put_compensacion_calificacion_validez',
        'f_get_compensacion_calificaciones',
        'f_post_tb_compensacion_evento_resolver',
        'f_post_tb_compensacion_evento_observar',
        'f_post_tb_compensacion_evento_anular'
      ])
  LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC, anon', v_function);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated', v_function);
  END LOOP;
END;
$permissions$;

-- ============================================================================
-- DROP DE FIRMAS AFECTADAS PARA DESPLIEGUE CONTROLADO
-- ============================================================================

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN (
  'f_private_compensacion_evento_tarifa_registro',
  'f_private_compensacion_evento_validar_alcance',
  'f_get_compensacion_evidencia_colaboradores',
  'f_get_tb_compensacion_evento_tipo',
  'f_get_compensacion_llamada_contexto',
  'f_post_compensacion_llamada',
  'f_get_tb_compensacion_evento',
  'f_post_tb_compensacion_evento',
  'f_get_compensacion_calificaciones',
  'f_post_compensacion_tarjeta_tercero'
)
ORDER BY n.nspname, p.proname;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_compensacion_tarjeta_contexto')
ORDER BY n.nspname,p.proname;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_tiktok_validar','f_get_compensacion_tiktok_operaciones','f_post_tb_compensacion_evento_enviar','f_post_tb_compensacion_evento_resolver')
ORDER BY n.nspname, p.proname;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_tb_compensacion_evento')
ORDER BY n.nspname,p.proname;

-- Trazabilidad ATC: instalar 52 antes de esta funcion actualizada.
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_post_tb_compensacion_evento_resolver')
ORDER BY n.nspname, p.proname;

-- TikTok: validador y consulta afectados por la ventana de registro nuevo.
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_tiktok_validar','f_get_compensacion_tiktok_operaciones','f_post_tb_compensacion_evento')
ORDER BY n.nspname,p.proname;

-- Inventario de firmas afectadas por Jefatura; no ejecuta DROP.
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_evento_validar_alcance','f_get_compensacion_evidencia_colaboradores','f_post_tb_compensacion_evento','f_post_tb_compensacion_evento_resolver') ORDER BY n.nspname,p.proname;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_tb_compensacion_evento_resolver','f_post_compensacion_meta_jefatura_resolver')
ORDER BY n.nspname,p.proname;

-- Innovacion: inventario exclusivo de funciones modificadas en esta entrega.
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_evento_validar_alcance',
  'f_get_tb_compensacion_evento','f_post_tb_compensacion_evento',
  'f_post_tb_compensacion_evento_enviar','f_post_tb_compensacion_evento_resolver')
ORDER BY n.nspname, p.proname;
