-- Bloque 1 de Jefatura. Aplicar despues de 81. No asigna equipos por sede.
-- Reutiliza la relacion laboral explicita y no crea descuentos ni movimientos.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_equipo_visible(
  p_contexto jsonb, p_colaborador bigint, p_fecha date, p_incluir_propio boolean DEFAULT true
) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER
SET search_path=pg_catalog,public AS $$
  SELECT CASE WHEN NOT EXISTS (
    SELECT 1 FROM public.tb_usuario u WHERE u.id=(p_contexto->>'id_usuario')::bigint
      AND u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false)
  ) THEN true ELSE coalesce((
    (p_incluir_propio AND p_colaborador=(p_contexto->>'id_colaborador')::bigint)
    OR (p_colaborador IS DISTINCT FROM (p_contexto->>'id_colaborador')::bigint
      AND EXISTS (
        SELECT 1 FROM public.tb_compensacion_equipo_liderazgo eq
        JOIN public.tb_compensacion_colaborador c ON c.id=eq.id_subordinado
        JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
        WHERE eq.id_jefe=(p_contexto->>'id_colaborador')::bigint
          AND eq.id_subordinado=p_colaborador AND eq.fecha_desde<=p_fecha
          AND (eq.fecha_hasta IS NULL OR eq.fecha_hasta>=p_fecha)
          AND c.fecha_ingreso<=p_fecha AND (c.fecha_cese IS NULL OR c.fecha_cese>=p_fecha)
          AND NOT EXISTS (SELECT 1 FROM public.tb_compensacion_equipo_liderazgo posterior
            WHERE posterior.id_subordinado=eq.id_subordinado AND posterior.fecha_desde>eq.fecha_desde
              AND posterior.fecha_desde<=p_fecha)
          AND EXISTS (SELECT 1 FROM public.tb_compensacion_asignacion a
            JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
            JOIN public.tb_compensacion_cargo cargo ON cargo.id=a.id_cargo AND cargo.codigo<>'JEFE_TIENDA'
            WHERE a.id_colaborador=c.id AND a.fecha_inicio<=p_fecha
              AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_fecha))
          AND EXISTS (SELECT 1 FROM public.tb_compensacion_asignacion a
            JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
            JOIN public.tb_compensacion_cargo cargo ON cargo.id=a.id_cargo AND cargo.codigo='JEFE_TIENDA'
            WHERE a.id_colaborador=eq.id_jefe AND a.fecha_inicio<=p_fecha
              AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_fecha))
      ))),false) END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_equipo_visible(jsonb,bigint,date,boolean) FROM PUBLIC,anon,authenticated;


CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_colaborador(
  p_id bigint DEFAULT NULL,
  p_busqueda character varying DEFAULT NULL,
  p_id_estado bigint DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL,
  p_id_cargo bigint DEFAULT NULL,
  p_fecha_referencia date DEFAULT CURRENT_DATE,
  p_pagina integer DEFAULT 1,
  p_tamano_pagina integer DEFAULT 20
)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_id_colaborador_actor bigint;
  v_alcance character varying;
  v_id_sucursal_alcance bigint;
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 20), 1), 100);
  v_fecha_referencia date := COALESCE(p_fecha_referencia, CURRENT_DATE);
  v_total bigint;
  v_items jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'COLABORADORES',
    'CONSULTAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  IF v_alcance = 'PROPIO' AND v_id_colaborador_actor IS NULL THEN
    RETURN jsonb_build_object(
      'items', '[]'::jsonb,
      'total', 0,
      'pagina', v_pagina,
      'tamano_pagina', v_tamano,
      'total_paginas', 0
    );
  END IF;

  WITH base AS (
    SELECT
      c.*,
      a.id AS id_asignacion,
      a.id_cargo,
      ca.nombre AS cargo_nombre,
      a.id_sucursal,
      s.nombre AS sucursal_nombre,
      a.id_jornada,
      j.nombre AS jornada_nombre,
      a.id_plan,
      p.nombre AS plan_nombre,
      a.fecha_inicio AS asignacion_fecha_inicio,
      a.fecha_fin AS asignacion_fecha_fin,
      e.nombre AS estado_nombre,
      u.nombre AS usuario_nombre,
      u.username AS usuario_username
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado e ON e.id = c.id_estado
    LEFT JOIN public.tb_usuario u ON u.id = c.id_usuario
    LEFT JOIN LATERAL (
      SELECT ax.*
      FROM public.tb_compensacion_asignacion ax
      WHERE ax.id_colaborador = c.id
        AND ax.fecha_inicio <= v_fecha_referencia
        AND (ax.fecha_fin IS NULL OR ax.fecha_fin >= v_fecha_referencia)
      ORDER BY ax.fecha_inicio DESC, ax.id DESC
      LIMIT 1
    ) a ON true
    LEFT JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
    LEFT JOIN public.tb_sucursal s ON s.id = a.id_sucursal
    LEFT JOIN public.tb_compensacion_jornada j ON j.id = a.id_jornada
    LEFT JOIN public.tb_compensacion_plan p ON p.id = a.id_plan
    WHERE public.f_private_compensacion_equipo_visible(v_contexto,c.id,v_fecha_referencia)
      AND (p_id IS NULL OR c.id = p_id)
      AND (p_id_estado IS NULL OR c.id_estado = p_id_estado)
      AND (p_id_sucursal IS NULL OR a.id_sucursal = p_id_sucursal)
      AND (p_id_cargo IS NULL OR a.id_cargo = p_id_cargo)
      AND (
        p_busqueda IS NULL
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
        OR COALESCE(c.codigo_huellero, '') ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'SEDE' AND a.id_sucursal = v_id_sucursal_alcance)
        OR (v_alcance = 'PROPIO' AND c.id = v_id_colaborador_actor)
      )
  )
  SELECT COUNT(*) INTO v_total FROM base;

  WITH base AS (
    SELECT
      c.*,
      a.id AS id_asignacion,
      a.id_cargo,
      ca.nombre AS cargo_nombre,
      a.id_sucursal,
      s.nombre AS sucursal_nombre,
      a.id_jornada,
      j.nombre AS jornada_nombre,
      a.id_plan,
      p.nombre AS plan_nombre,
      a.fecha_inicio AS asignacion_fecha_inicio,
      a.fecha_fin AS asignacion_fecha_fin,
      e.nombre AS estado_nombre,
      u.nombre AS usuario_nombre,
      u.username AS usuario_username
    FROM public.tb_compensacion_colaborador c
    JOIN public.tb_estado e ON e.id = c.id_estado
    LEFT JOIN public.tb_usuario u ON u.id = c.id_usuario
    LEFT JOIN LATERAL (
      SELECT ax.*
      FROM public.tb_compensacion_asignacion ax
      WHERE ax.id_colaborador = c.id
        AND ax.fecha_inicio <= v_fecha_referencia
        AND (ax.fecha_fin IS NULL OR ax.fecha_fin >= v_fecha_referencia)
      ORDER BY ax.fecha_inicio DESC, ax.id DESC
      LIMIT 1
    ) a ON true
    LEFT JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
    LEFT JOIN public.tb_sucursal s ON s.id = a.id_sucursal
    LEFT JOIN public.tb_compensacion_jornada j ON j.id = a.id_jornada
    LEFT JOIN public.tb_compensacion_plan p ON p.id = a.id_plan
    WHERE public.f_private_compensacion_equipo_visible(v_contexto,c.id,v_fecha_referencia)
      AND (p_id IS NULL OR c.id = p_id)
      AND (p_id_estado IS NULL OR c.id_estado = p_id_estado)
      AND (p_id_sucursal IS NULL OR a.id_sucursal = p_id_sucursal)
      AND (p_id_cargo IS NULL OR a.id_cargo = p_id_cargo)
      AND (
        p_busqueda IS NULL
        OR c.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR c.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
        OR COALESCE(c.codigo_huellero, '') ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'SEDE' AND a.id_sucursal = v_id_sucursal_alcance)
        OR (v_alcance = 'PROPIO' AND c.id = v_id_colaborador_actor)
      )
  ), paginada AS (
    SELECT *
    FROM base
    ORDER BY nombre_completo, id
    OFFSET (v_pagina - 1) * v_tamano
    LIMIT v_tamano
  )
  SELECT COALESCE(
    jsonb_agg(
      jsonb_build_object(
        'id', x.id,
        'id_usuario', x.id_usuario,
        'usuario_nombre', x.usuario_nombre,
        'usuario_username', x.usuario_username,
        'tipo_documento', x.tipo_documento,
        'numero_documento', x.numero_documento,
        'nombres', x.nombres,
        'apellido_paterno', x.apellido_paterno,
        'apellido_materno', x.apellido_materno,
        'nombre_completo', x.nombre_completo,
        'email', x.email,
        'celular', x.celular,
        'codigo_huellero', x.codigo_huellero,
        'fecha_ingreso', x.fecha_ingreso,
        'fecha_cese', x.fecha_cese,
        'motivo_cese', x.motivo_cese,
        'id_estado', x.id_estado,
        'estado_nombre', x.estado_nombre,
        'asignacion', CASE
          WHEN x.id_asignacion IS NULL THEN NULL
          ELSE jsonb_build_object(
            'id', x.id_asignacion,
            'id_cargo', x.id_cargo,
            'cargo_nombre', x.cargo_nombre,
            'id_sucursal', x.id_sucursal,
            'sucursal_nombre', x.sucursal_nombre,
            'id_jornada', x.id_jornada,
            'jornada_nombre', x.jornada_nombre,
            'id_plan', x.id_plan,
            'plan_nombre', x.plan_nombre,
            'fecha_inicio', x.asignacion_fecha_inicio,
            'fecha_fin', x.asignacion_fecha_fin
          )
        END,
        'fecha_registro', x.fecha_registro,
        'fecha_actualizacion', x.fecha_actualizacion
      )
      ORDER BY x.nombre_completo, x.id
    ),
    '[]'::jsonb
  )
  INTO v_items
  FROM paginada x;

  RETURN jsonb_build_object(
    'items', v_items,
    'total', v_total,
    'pagina', v_pagina,
    'tamano_pagina', v_tamano,
    'total_paginas', CASE
      WHEN v_total = 0 THEN 0
      ELSE CEIL(v_total::numeric / v_tamano)::integer
    END
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_jornada(
  p_fecha_desde date,
  p_fecha_hasta date,
  p_id_colaborador bigint DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL,
  p_estado_dia character varying DEFAULT NULL,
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
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_panel(
  p_fecha_desde date, p_fecha_hasta date,
  p_id_colaborador bigint DEFAULT NULL, p_id_sucursal bigint DEFAULT NULL,
  p_estado_dia character varying DEFAULT NULL, p_busqueda character varying DEFAULT NULL,
  p_pagina integer DEFAULT 1, p_tamano_pagina integer DEFAULT 50
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_base jsonb;
  v_items jsonb;
  v_cabecera jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('ASISTENCIA','CONSULTAR');
  -- La consulta actual conserva rango, filtros, KPI, paginacion y alcance.
  v_base := public.f_get_tb_asistencia_jornada(p_fecha_desde,p_fecha_hasta,
    p_id_colaborador,p_id_sucursal,p_estado_dia,p_busqueda,p_pagina,p_tamano_pagina);

  SELECT COALESCE(jsonb_agg(x.item ||
    public.f_private_asistencia_estados_visualizacion(
      aj.entrada_programada,aj.salida_programada,aj.entrada_real,aj.salida_real,
      aj.minutos_tardanza,aj.estado_dia,ca.codigo='ASISTENTE_VIRTUAL_PAGOS') ||
    jsonb_build_object('horario',jsonb_build_object(
      'id_jornada',j.id,'nombre',j.nombre,'modalidad',j.modalidad,
      'minutos_tolerancia',5,'minutos_descanso',j.minutos_descanso,
      'dias_semana',j.dias_semana,'cruza_medianoche',j.cruza_medianoche,
      'requiere_marcacion',ca.codigo<>'ASISTENTE_VIRTUAL_PAGOS',
      'origen_parametros',CASE WHEN aj.horario_snapshot IS NOT NULL THEN 'HORARIO_REGISTRADO' ELSE 'HORARIO_POR_FECHA_COMPATIBLE' END)) ORDER BY x.orden),'[]'::jsonb)
  INTO v_items
  FROM jsonb_array_elements(v_base -> 'items') WITH ORDINALITY x(item,orden)
  JOIN public.tb_asistencia_jornada aj ON aj.id=(x.item ->> 'id')::bigint
  JOIN public.tb_compensacion_asignacion a ON a.id=aj.id_asignacion
  CROSS JOIN LATERAL public.f_private_compensacion_horario_asignacion(aj.id_asignacion,aj.fecha) j
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo;

  WITH visibles AS (
    SELECT aj.*,a.id_jornada,a.id_sucursal,ca.codigo AS cargo_codigo
    FROM public.tb_asistencia_jornada aj
    JOIN public.tb_compensacion_colaborador c ON c.id=aj.id_colaborador
    JOIN public.tb_compensacion_asignacion a ON a.id=aj.id_asignacion
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
    WHERE public.f_private_compensacion_equipo_visible(v_contexto,aj.id_colaborador,aj.fecha)
      AND aj.fecha BETWEEN p_fecha_desde AND p_fecha_hasta
      AND (p_id_colaborador IS NULL OR aj.id_colaborador=p_id_colaborador)
      AND (p_id_sucursal IS NULL OR a.id_sucursal=p_id_sucursal)
      AND (p_estado_dia IS NULL OR aj.estado_dia=UPPER(TRIM(p_estado_dia)))
      AND (p_busqueda IS NULL OR c.nombre_completo ILIKE '%'||TRIM(p_busqueda)||'%'
        OR c.numero_documento ILIKE '%'||TRIM(p_busqueda)||'%')
      AND (v_contexto ->> 'alcance'='GLOBAL'
        OR (v_contexto ->> 'alcance'='SEDE' AND a.id_sucursal=(v_contexto ->> 'id_sucursal_alcance')::bigint)
        OR (v_contexto ->> 'alcance'='PROPIO' AND aj.id_colaborador=(v_contexto ->> 'id_colaborador')::bigint))
  ), horarios AS (
    SELECT DISTINCT j.id,j.nombre,j.modalidad,j.hora_entrada,j.hora_salida,
      5 AS minutos_tolerancia,j.minutos_descanso,j.dias_semana,j.cruza_medianoche
    FROM visibles v CROSS JOIN LATERAL public.f_private_compensacion_horario_asignacion(v.id_asignacion,v.fecha) j
    WHERE v.cargo_codigo<>'ASISTENTE_VIRTUAL_PAGOS'
  ), archivo AS (
    SELECT ca.id,ca.nombre_archivo,ca.formato,ca.nombre_hoja,ca.fecha_desde,ca.fecha_hasta,
      ca.zona_horaria,ca.fecha_confirmacion,ca.estado_carga
    FROM public.tb_asistencia_carga ca
    WHERE ca.estado_carga='CONFIRMADA'
      AND v_contexto ->> 'alcance'<>'PROPIO'
      AND EXISTS(SELECT 1 FROM visibles v WHERE v.id_carga=ca.id)
    ORDER BY ca.fecha_confirmacion DESC,ca.id DESC LIMIT 1
  )
  SELECT jsonb_build_object(
    'fecha_desde',p_fecha_desde,'fecha_hasta',p_fecha_hasta,
    'alcance',v_contexto ->> 'alcance',
    'archivo', (SELECT to_jsonb(ar) || jsonb_build_object(
      'jornadas_visibles_vinculadas',(SELECT count(*) FROM visibles v WHERE v.id_carga=ar.id)) FROM archivo ar),
    'estado_archivo',CASE WHEN v_contexto ->> 'alcance'='PROPIO' THEN 'RESTRINGIDO_POR_ALCANCE'
      WHEN EXISTS(SELECT 1 FROM archivo) THEN 'CARGA_CONFIRMADA_VINCULADA' ELSE 'SIN_CARGA_VINCULADA' END,
    'multiples_archivos',CASE WHEN v_contexto ->> 'alcance'='PROPIO' THEN NULL ELSE
      (SELECT count(DISTINCT v.id_carga)>1 FROM visibles v
        JOIN public.tb_asistencia_carga ca ON ca.id=v.id_carga AND ca.estado_carga='CONFIRMADA') END,
    'horarios',COALESCE((SELECT jsonb_agg(to_jsonb(h) ORDER BY h.id) FROM horarios h),'[]'::jsonb),
    'horario_unico',(SELECT to_jsonb(h) FROM horarios h WHERE (SELECT count(*) FROM horarios)=1),
    'horarios_mixtos',(SELECT count(*)>1 FROM horarios),
    'origen_parametros_horario','HORARIOS_REGISTRADOS_Y_VIGENCIAS',
    'origen_estado_entrada','MINUTOS_TARDANZA_CONSOLIDADOS',
    'origen_estado_salida','SALIDA_REAL_VS_PROGRAMADA',
    'ultima_actualizacion_jornadas',(SELECT max(v.fecha_actualizacion) FROM visibles v),
    'sin_jornadas_visibles',NOT EXISTS(SELECT 1 FROM visibles)) INTO v_cabecera;

  RETURN v_base || jsonb_build_object('version_contrato','B2_02',
    'cabecera',v_cabecera,'items',v_items);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_marcacion(
  p_id_carga bigint,
  p_estado_validacion character varying DEFAULT NULL,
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
$$;

CREATE OR REPLACE FUNCTION public.f_private_asistencia_validar_colaborador(
  p_id_colaborador bigint,
  p_accion character varying,
  p_fecha_referencia date DEFAULT CURRENT_DATE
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
  v_fecha date := COALESCE(p_fecha_referencia, CURRENT_DATE);
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_colaborador
    WHERE id = p_id_colaborador
  ) THEN
    RAISE EXCEPTION 'El colaborador no existe';
  END IF;

  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    p_accion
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

  IF v_alcance = 'PROPIO'
     AND p_id_colaborador IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede acceder a su propia asistencia';
  END IF;

  IF v_alcance = 'SEDE' AND NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id_colaborador
      AND a.id_sucursal = v_id_sucursal_alcance
      AND a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
  ) THEN
    RAISE EXCEPTION 'El colaborador no pertenece a su sede autorizada';
  END IF;

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador,v_fecha) THEN
    RAISE EXCEPTION 'El colaborador no pertenece a su equipo vigente para la fecha';
  END IF;
  RETURN v_contexto;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_solicitud(
  p_id bigint DEFAULT NULL,
  p_id_colaborador bigint DEFAULT NULL,
  p_estado_solicitud character varying DEFAULT NULL,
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
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_incidencia_validar_alcance(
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
  v_accion character varying := UPPER(TRIM(COALESCE(p_accion, '')));
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
BEGIN
  IF COALESCE(p_bloquear, false) THEN
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento
    FOR UPDATE;
  ELSE
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento;
  END IF;

  IF v_evento.id IS NULL THEN
    RAISE EXCEPTION 'La incidencia no existe';
  END IF;

  IF v_evento.datos->>'flujo'='FACTURACION_AUDITORIA_V1' AND v_accion<>'CONSULTAR' THEN
    RAISE EXCEPTION 'El reporte se modifica y revisa exclusivamente en Auditoria de Facturacion';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento_tipo t
    WHERE t.id = v_evento.id_tipo_evento
      AND t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
  ) THEN
    RAISE EXCEPTION 'El evento no corresponde al flujo de incidencias';
  END IF;

  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', v_accion);
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,v_evento.id_colaborador_responsable,(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date) THEN
    RAISE EXCEPTION 'La incidencia no corresponde a su equipo vigente';
  END IF;
  IF v_alcance='SEDE' AND v_accion IN ('EDITAR','REGISTRAR')
      AND v_evento.id_usuario_registra IS DISTINCT FROM (v_contexto->>'id_usuario')::bigint THEN
    RAISE EXCEPTION 'Solo el registrador puede modificar o enviar el reporte';
  END IF;
  IF v_accion IN ('REVISAR', 'APROBAR') THEN
    IF v_alcance='SEDE' AND (v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable)
       OR v_evento.id_usuario_registra=(v_contexto->>'id_usuario')::bigint) THEN
      RAISE EXCEPTION 'Una incidencia propia o reportada por Jefatura requiere revision administrativa';
    END IF;
    IF v_alcance = 'PROPIO' THEN
      RAISE EXCEPTION 'La revision de incidencias requiere alcance de sede o global';
    END IF;

    IF v_alcance = 'SEDE'
       AND v_evento.id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance THEN
      RAISE EXCEPTION 'Solo la sede responsable puede resolver la incidencia';
    END IF;
  ELSE
    IF v_alcance = 'PROPIO'
       AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_beneficiario
       AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
      RAISE EXCEPTION 'Solo puede acceder a incidencias donde participa';
    END IF;

    IF v_alcance = 'SEDE'
       AND v_evento.id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance
       AND v_evento.id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance THEN
      RAISE EXCEPTION 'La incidencia no pertenece a su sede autorizada';
    END IF;

    IF v_accion IN ('REGISTRAR', 'EDITAR')
       AND v_alcance = 'PROPIO'
       AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_beneficiario THEN
      RAISE EXCEPTION 'Solo el reportante puede modificar o enviar la incidencia';
    END IF;

    IF v_accion IN ('REGISTRAR', 'EDITAR')
       AND v_alcance = 'SEDE'
       AND v_evento.id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance THEN
      RAISE EXCEPTION 'Solo la sede reportante puede modificar o enviar la incidencia';
    END IF;
  END IF;

  RETURN v_contexto || jsonb_build_object(
    'id_evento', v_evento.id,
    'estado_evento', v_evento.estado_evento
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_incidencia_catalogo(
  p_id_colaborador_responsable bigint DEFAULT NULL,
  p_fecha_evento date DEFAULT CURRENT_DATE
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
  v_fecha date := COALESCE(p_fecha_evento, CURRENT_DATE);
  v_tipos jsonb;
  v_reportantes jsonb;
  v_responsables jsonb;
  v_penalidades jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', t.id,
    'codigo', t.codigo,
    'nombre', t.nombre,
    'categoria', t.categoria,
    'requiere_cliente', t.requiere_cliente,
    'requiere_operacion', t.requiere_operacion
  ) ORDER BY t.categoria, t.nombre), '[]'::jsonb)
  INTO v_tipos
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado et ON et.id = t.id_estado
  WHERE t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND (v_alcance<>'SEDE' OR t.codigo IN('REPORTE_PENALIDAD','AUDITORIA_ACTIVA'))
    AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=5 AND NOT coalesce(u.flag_super_admin,false)) OR t.codigo='REPORTE_PENALIDAD')
    AND UPPER(et.nombre) = 'ACTIVO';

  WITH vigentes AS (
    SELECT DISTINCT ON (a.id_colaborador)
      a.id_colaborador, a.id_sucursal, a.id_cargo
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ea ON ea.id = a.id_estado
    WHERE a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
      AND UPPER(ea.nombre) = 'ACTIVO'
    ORDER BY a.id_colaborador, a.fecha_inicio DESC, a.id DESC
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'nombre', c.nombre_completo,
    'documento', c.numero_documento,
    'id_sucursal', v.id_sucursal,
    'sucursal', s.nombre
  ) ORDER BY c.nombre_completo), '[]'::jsonb)
  INTO v_reportantes
  FROM vigentes v
  JOIN public.tb_compensacion_colaborador c ON c.id = v.id_colaborador
  JOIN public.tb_estado ec ON ec.id = c.id_estado
  JOIN public.tb_sucursal s ON s.id = v.id_sucursal
  WHERE UPPER(ec.nombre) = 'ACTIVO'
    AND (v_alcance<>'SEDE' OR c.id=v_id_colaborador_actor)
    AND (
      v_alcance = 'GLOBAL'
      OR (v_alcance = 'SEDE' AND v.id_sucursal = v_id_sucursal_alcance)
      OR (v_alcance = 'PROPIO' AND c.id = v_id_colaborador_actor)
    );

  WITH vigentes AS (
    SELECT DISTINCT ON (a.id_colaborador)
      a.id_colaborador, a.id_sucursal, a.id_cargo
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_estado ea ON ea.id = a.id_estado
    WHERE a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
      AND UPPER(ea.nombre) = 'ACTIVO'
    ORDER BY a.id_colaborador, a.fecha_inicio DESC, a.id DESC
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', c.id,
    'nombre', c.nombre_completo,
    'documento', c.numero_documento,
    'id_sucursal', v.id_sucursal,
    'sucursal', s.nombre
  ) ORDER BY c.nombre_completo), '[]'::jsonb)
  INTO v_responsables
  FROM vigentes v
  JOIN public.tb_compensacion_colaborador c ON c.id = v.id_colaborador
  JOIN public.tb_estado ec ON ec.id = c.id_estado
  JOIN public.tb_sucursal s ON s.id = v.id_sucursal
  WHERE UPPER(ec.nombre) = 'ACTIVO'
    AND public.f_private_compensacion_equipo_visible(v_contexto,c.id,v_fecha,false)
    AND (v_alcance<>'SEDE' OR (v.id_sucursal=v_id_sucursal_alcance AND (c.id=v_id_colaborador_actor
      OR EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=c.id_usuario AND u.id_rol NOT IN (1,3)))));

  IF p_id_colaborador_responsable IS NOT NULL AND NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador_responsable,v_fecha,false) THEN
    RAISE EXCEPTION 'El responsable no pertenece a su equipo vigente';
  END IF;
  WITH asignacion_responsable AS (
    SELECT a.id_cargo, a.id_plan
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id_colaborador_responsable
      AND a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
    ORDER BY a.fecha_inicio DESC, a.id DESC
    LIMIT 1
  )
  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', pt.id,
    'codigo', pt.codigo,
    'nombre', pt.nombre,
    'descripcion', pt.descripcion,
    'monto_referencia', pt.monto_referencia,
    'monto_bono_reportante', pt.monto_bono_reportante,
    'requiere_respuesta', pt.requiere_respuesta
  ) ORDER BY pt.nombre), '[]'::jsonb)
  INTO v_penalidades
  FROM asignacion_responsable ar
  JOIN LATERAL public.f_private_compensacion_penalidades_fecha(ar.id_plan, v_fecha) pt
    ON (pt.id_cargo IS NULL OR pt.id_cargo = ar.id_cargo)
  JOIN public.tb_estado ep ON ep.id = pt.id_estado
  WHERE UPPER(ep.nombre) = 'ACTIVO';

  RETURN jsonb_build_object(
    'tipos', v_tipos,
    'reportantes', v_reportantes,
    'responsables', v_responsables,
    'penalidades', v_penalidades
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_incidencia(
  p_id bigint DEFAULT NULL,
  p_bandeja character varying DEFAULT 'TODOS',
  p_categoria character varying DEFAULT NULL,
  p_estado_evento character varying DEFAULT NULL,
  p_id_penalidad_tipo bigint DEFAULT NULL,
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
  v_id_sucursal_usuario bigint;
  v_bandeja character varying := UPPER(TRIM(COALESCE(p_bandeja, 'TODOS')));
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 50), 1), 200);
  v_total bigint;
  v_items jsonb;
  v_resumen jsonb;
BEGIN
  IF v_bandeja NOT IN ('TODOS', 'RECIBIDOS', 'ENVIADOS', 'HISTORIAL') THEN
    RAISE EXCEPTION 'La bandeja debe ser TODOS, RECIBIDOS, ENVIADOS o HISTORIAL';
  END IF;

  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;
  v_id_sucursal_usuario := NULLIF(v_contexto ->> 'id_sucursal_usuario', '')::bigint;

  WITH base AS (
    SELECT
      ev.*,
      te.codigo AS tipo_evento_codigo,
      te.nombre AS tipo_evento_nombre,
      te.categoria,
      COALESCE(ev.datos->'penalidad_tipo_snapshot'->>'codigo', pt.codigo) AS penalidad_codigo,
      COALESCE(ev.datos->'penalidad_tipo_snapshot'->>'nombre', pt.nombre) AS penalidad_nombre,
      COALESCE((ev.criterios_validacion_snapshot->>'importe_descuento')::numeric,
        (ev.datos->'penalidad_tipo_snapshot'->>'monto_referencia')::numeric, pt.monto_referencia) AS monto_referencia,
      COALESCE((ev.criterios_validacion_snapshot->>'importe_bono_reportante')::numeric,
        CASE WHEN ev.datos->'penalidad_tipo_snapshot' ? 'monto_bono_reportante'
          THEN (ev.datos->'penalidad_tipo_snapshot'->>'monto_bono_reportante')::numeric
          ELSE pt.monto_bono_reportante END) AS monto_bono_reportante,
      COALESCE((ev.datos->'penalidad_tipo_snapshot'->>'requiere_respuesta')::boolean, pt.requiere_respuesta) AS requiere_respuesta,
      reportante.nombre_completo AS reportante_nombre,
      reportante.numero_documento AS reportante_documento,
      responsable.nombre_completo AS responsable_nombre,
      responsable.numero_documento AS responsable_documento,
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
    JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id = ev.id_penalidad_tipo
    LEFT JOIN public.tb_compensacion_colaborador reportante
      ON reportante.id = ev.id_colaborador_beneficiario
    JOIN public.tb_compensacion_colaborador responsable
      ON responsable.id = ev.id_colaborador_responsable
    LEFT JOIN public.tb_sucursal so ON so.id = ev.id_sucursal_origen
    LEFT JOIN public.tb_sucursal sr ON sr.id = ev.id_sucursal_responsable
    JOIN public.tb_usuario ur ON ur.id = ev.id_usuario_registra
    WHERE public.f_private_compensacion_equipo_visible(v_contexto,ev.id_colaborador_responsable,(ev.fecha_evento AT TIME ZONE 'America/Lima')::date)
      AND te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
      AND te.codigo NOT IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')
      AND (v_alcance<>'SEDE' OR te.codigo IN('REPORTE_PENALIDAD','AUDITORIA_ACTIVA'))
      AND (p_id IS NULL OR ev.id = p_id)
      AND (p_categoria IS NULL OR te.categoria = UPPER(TRIM(p_categoria)))
      AND (p_estado_evento IS NULL OR ev.estado_evento = UPPER(TRIM(p_estado_evento)))
      AND (p_id_penalidad_tipo IS NULL OR ev.id_penalidad_tipo = p_id_penalidad_tipo)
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
      AND (p_fecha_desde IS NULL OR ev.fecha_evento::date >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR ev.fecha_evento::date <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR ev.titulo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.descripcion ILIKE '%' || TRIM(p_busqueda) || '%'
        OR pt.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
        OR reportante.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR responsable.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR responsable.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'PROPIO' AND v_id_colaborador_actor IN (
          ev.id_colaborador_beneficiario, ev.id_colaborador_responsable
        ))
        OR (v_alcance = 'SEDE' AND v_id_sucursal_alcance IN (
          ev.id_sucursal_origen, ev.id_sucursal_responsable
        ))
      )
      AND (
        v_bandeja = 'TODOS'
        OR (v_bandeja = 'HISTORIAL' AND ev.estado_evento IN (
          'APROBADO', 'RECHAZADO', 'ANULADO', 'LIQUIDADO'
        ))
        OR (
          v_bandeja = 'RECIBIDOS'
          AND ev.estado_evento = 'PENDIENTE'
          AND (
            v_alcance = 'GLOBAL'
            OR ev.id_sucursal_responsable = COALESCE(
              v_id_sucursal_alcance, v_id_sucursal_usuario
            )
          )
        )
        OR (
          v_bandeja = 'ENVIADOS'
          AND ev.estado_evento = 'PENDIENTE'
          AND (
            v_alcance = 'GLOBAL'
            OR ev.id_sucursal_origen = COALESCE(
              v_id_sucursal_alcance, v_id_sucursal_usuario
            )
          )
        )
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'recibidos_pendientes', COUNT(*) FILTER (WHERE estado_evento = 'PENDIENTE'),
      'aprobados', COUNT(*) FILTER (WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')),
      'rechazados', COUNT(*) FILTER (WHERE estado_evento = 'RECHAZADO'),
      'anulados', COUNT(*) FILTER (WHERE estado_evento = 'ANULADO'),
      'total_descuentos_aprobados', COALESCE(SUM(importe_aprobado) FILTER (
        WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')
      ), 0),
      'total_bonos_reportantes', COALESCE(SUM(
        NULLIF(criterios_validacion_snapshot ->> 'importe_bono_reportante', '')::numeric
      ) FILTER (WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')), 0)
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

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia(
  p_id_tipo_evento bigint,
  p_id_penalidad_tipo bigint,
  p_id_colaborador_responsable bigint,
  p_fecha_evento timestamp with time zone,
  p_motivo text,
  p_id_colaborador_reportante bigint DEFAULT NULL,
  p_titulo character varying DEFAULT NULL,
  p_evidencia jsonb DEFAULT '[]'::jsonb,
  p_referencias jsonb DEFAULT '[]'::jsonb,
  p_clave_origen character varying DEFAULT NULL,
  p_fuente character varying DEFAULT 'MANUAL'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_id_reportante bigint;
  v_id_sucursal_origen bigint;
  v_id_sucursal_responsable bigint;
  v_id_plan bigint;
  v_id_cargo_responsable bigint;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id bigint;
  v_ref jsonb;
  v_fecha date := (p_fecha_evento AT TIME ZONE 'America/Lima')::date;
BEGIN
  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', 'REGISTRAR');
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;
  v_id_reportante := COALESCE(p_id_colaborador_reportante, v_id_colaborador_actor);

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador_responsable,v_fecha,false) THEN
    RAISE EXCEPTION 'Solo puede reportar sobre su equipo vigente; su propio caso corresponde a Administracion';
  END IF;
  IF v_id_reportante IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el colaborador reportante';
  END IF;

  IF p_fecha_evento IS NULL OR NULLIF(TRIM(p_motivo), '') IS NULL THEN
    RAISE EXCEPTION 'La fecha y el motivo de la incidencia son obligatorios';
  END IF;

  IF v_id_reportante = p_id_colaborador_responsable THEN
    RAISE EXCEPTION 'El reportante y el responsable no pueden ser la misma persona';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array'
     OR p_referencias IS NULL OR jsonb_typeof(p_referencias) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia y las referencias deben ser arreglos JSON';
  END IF;

  SELECT t.* INTO v_tipo
  FROM public.tb_compensacion_evento_tipo t
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE t.id = p_id_tipo_evento
    AND t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_tipo.id IS NULL THEN
    RAISE EXCEPTION 'El tipo de incidencia no existe o esta inactivo';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=v_id_actor AND u.id_rol=5 AND NOT coalesce(u.flag_super_admin,false))
     AND v_tipo.codigo<>'REPORTE_PENALIDAD' THEN
    RAISE EXCEPTION 'Los bonos de deteccion y operacion extra usan Auditoria de Facturacion, no penalidades';
  END IF;

  SELECT a.id_sucursal
  INTO v_id_sucursal_origen
  FROM public.tb_compensacion_asignacion a
  WHERE a.id_colaborador = v_id_reportante
    AND a.fecha_inicio <= v_fecha
    AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
  ORDER BY a.fecha_inicio DESC, a.id DESC
  LIMIT 1;

  SELECT a.id_sucursal, a.id_cargo, a.id_plan
  INTO v_id_sucursal_responsable, v_id_cargo_responsable, v_id_plan
  FROM public.tb_compensacion_asignacion a
  WHERE a.id_colaborador = p_id_colaborador_responsable
    AND a.fecha_inicio <= v_fecha
    AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
  ORDER BY a.fecha_inicio DESC, a.id DESC
  LIMIT 1;

  IF v_id_sucursal_origen IS NULL THEN
    RAISE EXCEPTION 'El reportante no tiene asignacion vigente para la fecha';
  END IF;

  IF v_id_sucursal_responsable IS NULL THEN
    RAISE EXCEPTION 'El responsable no tiene asignacion vigente para la fecha';
  END IF;

  IF v_alcance = 'PROPIO' AND v_id_reportante IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede registrar incidencias como reportante';
  END IF;

  IF v_alcance = 'SEDE' AND v_id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance THEN
    RAISE EXCEPTION 'El reportante no pertenece a su sede autorizada';
  END IF;
  IF v_alcance='SEDE' AND (v_id_reportante IS DISTINCT FROM v_id_colaborador_actor
     OR v_id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance
     OR (p_id_colaborador_responsable IS DISTINCT FROM v_id_colaborador_actor AND NOT EXISTS(
       SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario
       WHERE c.id=p_id_colaborador_responsable AND u.id_rol NOT IN (1,3)))) THEN
    RAISE EXCEPTION 'Jefatura reporta como titular y solo sobre su personal ATC o sobre si misma';
  END IF;
  IF v_alcance='SEDE' AND v_tipo.codigo NOT IN('REPORTE_PENALIDAD','AUDITORIA_ACTIVA') THEN
    RAISE EXCEPTION 'El tipo de incidencia no corresponde a Jefatura';
  END IF;

  SELECT pt.* INTO v_penalidad
  FROM public.f_private_compensacion_penalidades_fecha(v_id_plan, v_fecha) pt
  JOIN public.tb_estado es ON es.id = pt.id_estado
  WHERE pt.id = p_id_penalidad_tipo
    AND (pt.id_cargo IS NULL OR pt.id_cargo = v_id_cargo_responsable)
    AND UPPER(es.nombre) = 'ACTIVO';

  IF v_penalidad.codigo ~ '(UNIFORME|INDISCIPLINA)$' AND NOT EXISTS (
      SELECT 1 FROM public.tb_usuario u WHERE u.id=v_id_actor
        AND (u.id_rol IN(1,3) OR coalesce(u.flag_super_admin,false))) THEN
    RAISE EXCEPTION 'Uniforme e indisciplina se registran por Jefatura o Administracion';
  END IF;
  IF v_penalidad.id IS NULL THEN
    RAISE EXCEPTION 'La penalidad no aplica a la fecha o cargo del responsable';
  END IF;

  IF v_tipo.categoria = 'AUDITORIA_PAGO'
     AND (
       v_penalidad.id_concepto_bono_reportante IS NULL
       OR v_penalidad.monto_bono_reportante IS NULL
     ) THEN
    RAISE EXCEPTION 'La auditoria de pagos requiere concepto y monto de bono al reportante';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo = date_trunc('month', v_fecha)::date
      AND pe.estado_periodo = 'CERRADO'
  ) THEN
    RAISE EXCEPTION 'No se pueden registrar incidencias en un periodo cerrado';
  END IF;

  INSERT INTO public.tb_compensacion_evento (
    id_tipo_evento, id_colaborador_beneficiario, id_colaborador_responsable,
    id_sucursal_origen, id_sucursal_responsable, id_penalidad_tipo,
    fecha_evento, periodo_imputacion, fuente, clave_origen,
    titulo, descripcion, datos, evidencia, estado_evento, id_usuario_registra
  ) VALUES (
    v_tipo.id, v_id_reportante, p_id_colaborador_responsable,
    v_id_sucursal_origen, v_id_sucursal_responsable, v_penalidad.id,
    p_fecha_evento, date_trunc('month', v_fecha)::date,
    UPPER(TRIM(COALESCE(p_fuente, 'MANUAL'))), NULLIF(TRIM(p_clave_origen), ''),
    COALESCE(NULLIF(TRIM(p_titulo), ''), v_penalidad.nombre), TRIM(p_motivo),
    jsonb_build_object(
      'penalidad_tipo_snapshot', to_jsonb(v_penalidad),
      'rol_reportante_registro', (SELECT u.id_rol FROM public.tb_compensacion_colaborador c
        JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_id_reportante),
      'politica_penalidad', 'REGISTRO_V1'
    ),
    p_evidencia, 'BORRADOR', v_id_actor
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
      v_id, UPPER(TRIM(COALESCE(v_ref ->> 'tipo_referencia', 'OTRA'))),
      NULLIF(v_ref ->> 'id_cliente', '')::bigint,
      NULLIF(v_ref ->> 'id_operacion', '')::bigint,
      NULLIF(TRIM(v_ref ->> 'identificador_externo'), ''),
      COALESCE(v_ref -> 'datos_snapshot', '{}'::jsonb), v_id_actor
    );
  END LOOP;

  RETURN jsonb_build_object(
    'id', v_id,
    'estado_evento', 'BORRADOR',
    'categoria', v_tipo.categoria,
    'mensaje', 'Incidencia registrada como borrador'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'La incidencia o alguna referencia ya fue registrada';
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_solicitud_resolver(
  p_id bigint,
  p_decision character varying,
  p_motivo_resolucion text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_solicitud public.tb_asistencia_solicitud%ROWTYPE;
  v_jornada public.tb_asistencia_jornada%ROWTYPE;
  v_horario public.tb_compensacion_jornada%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_decision character varying := UPPER(TRIM(p_decision));
  v_entrada_real timestamp with time zone;
  v_salida_real timestamp with time zone;
  v_estado_dia character varying;
  v_observacion text;
  v_minutos_tardanza integer;
  v_minutos_trabajados integer;
  v_cambio_horario boolean;
BEGIN
  SELECT * INTO v_solicitud
  FROM public.tb_asistencia_solicitud
  WHERE id = p_id
  FOR UPDATE;

  IF v_solicitud.id IS NULL THEN
    RAISE EXCEPTION 'La solicitud de asistencia no existe';
  END IF;

  IF v_solicitud.estado_solicitud <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'La solicitud ya fue resuelta o anulada';
  END IF;

  IF v_decision IS NULL OR v_decision NOT IN ('APROBADA', 'RECHAZADA') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADA o RECHAZADA';
  END IF;

  IF NULLIF(TRIM(p_motivo_resolucion), '') IS NULL THEN
    RAISE EXCEPTION 'El motivo de resolucion es obligatorio';
  END IF;

  SELECT * INTO v_jornada
  FROM public.tb_asistencia_jornada
  WHERE id = v_solicitud.id_jornada
  FOR UPDATE;

  IF v_jornada.id IS NULL THEN
    RAISE EXCEPTION 'La jornada asociada ya no existe';
  END IF;

  v_contexto := public.f_private_asistencia_validar_colaborador(
    v_solicitud.id_colaborador,
    'APROBAR',
    v_jornada.fecha
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_solicitud.id_usuario_solicita = v_id_actor THEN
    RAISE EXCEPTION 'El solicitante no puede resolver su propia correccion';
  END IF;

  IF NOT COALESCE((v_contexto ->> 'es_super_admin')::boolean,false) AND NOT (
      v_contexto->>'alcance'='SEDE' AND v_solicitud.id_colaborador IS DISTINCT FROM (v_contexto->>'id_colaborador')::bigint
      AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario
        WHERE c.id=v_solicitud.id_colaborador AND u.id_rol NOT IN (1,3))) THEN
    RAISE EXCEPTION 'Solo administracion o Jefatura para su equipo vigente puede resolver correcciones';
  END IF;

  IF v_decision = 'APROBADA' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo = 'CERRADO'
      AND v_jornada.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
  ) THEN
    RAISE EXCEPTION 'No se puede aprobar una correccion sobre un periodo cerrado';
  END IF;

  IF v_decision = 'APROBADA'
     AND COALESCE((v_solicitud.valores_actuales ->> 'version')::integer, 0)
         <> v_jornada.version THEN
    RAISE EXCEPTION
      'La jornada cambio despues de crear la solicitud; anule y registre una nueva correccion';
  END IF;

  IF v_decision = 'APROBADA' THEN
    IF EXISTS (SELECT 1 FROM jsonb_each(v_solicitud.valores_solicitados) x
      WHERE x.key IN ('ingreso_justificado','salida_justificada','dia_justificado')
        AND jsonb_typeof(x.value) <> 'boolean') THEN
      RAISE EXCEPTION 'Las justificaciones deben ser valores booleanos';
    END IF;
    v_horario := public.f_private_compensacion_horario_asignacion(v_jornada.id_asignacion,v_jornada.fecha);

    IF v_horario.id IS NULL THEN
      RAISE EXCEPTION 'No se encontro el horario de la jornada';
    END IF;

    v_cambio_horario := v_solicitud.valores_solicitados ? 'entrada_real'
      OR v_solicitud.valores_solicitados ? 'salida_real';

    IF v_solicitud.valores_solicitados ? 'entrada_real' THEN
      IF v_solicitud.valores_solicitados ->> 'entrada_real' IS NULL THEN
        v_entrada_real := NULL;
      ELSE
        IF (v_solicitud.valores_solicitados ->> 'entrada_real')
           !~ '(Z|[+-][0-9]{2}:[0-9]{2})$' THEN
          RAISE EXCEPTION 'La entrada solicitada debe incluir zona horaria';
        END IF;
        BEGIN
          v_entrada_real := (
            v_solicitud.valores_solicitados ->> 'entrada_real'
          )::timestamp with time zone;
        EXCEPTION WHEN OTHERS THEN
          RAISE EXCEPTION 'La entrada solicitada no tiene un formato valido';
        END;
      END IF;
    ELSE
      v_entrada_real := v_jornada.entrada_real;
    END IF;

    IF v_solicitud.valores_solicitados ? 'salida_real' THEN
      IF v_solicitud.valores_solicitados ->> 'salida_real' IS NULL THEN
        v_salida_real := NULL;
      ELSE
        IF (v_solicitud.valores_solicitados ->> 'salida_real')
           !~ '(Z|[+-][0-9]{2}:[0-9]{2})$' THEN
          RAISE EXCEPTION 'La salida solicitada debe incluir zona horaria';
        END IF;
        BEGIN
          v_salida_real := (
            v_solicitud.valores_solicitados ->> 'salida_real'
          )::timestamp with time zone;
        EXCEPTION WHEN OTHERS THEN
          RAISE EXCEPTION 'La salida solicitada no tiene un formato valido';
        END;
      END IF;
    ELSE
      v_salida_real := v_jornada.salida_real;
    END IF;

    IF v_entrada_real IS NOT NULL
       AND v_salida_real IS NOT NULL
       AND v_salida_real < v_entrada_real THEN
      RAISE EXCEPTION 'La salida corregida no puede ser anterior a la entrada';
    END IF;

    IF v_solicitud.valores_solicitados ? 'estado_dia' THEN
      v_estado_dia := UPPER(NULLIF(TRIM(
        v_solicitud.valores_solicitados ->> 'estado_dia'
      ), ''));

      IF v_estado_dia IS NULL OR v_estado_dia NOT IN (
        'COMPLETO', 'FALTA_ENTRADA', 'FALTA_SALIDA', 'AUSENTE',
        'DESCANSO', 'VACACIONES', 'LICENCIA', 'JUSTIFICADO', 'PENDIENTE'
      ) THEN
        RAISE EXCEPTION 'El estado solicitado para la jornada no es valido';
      END IF;
    ELSIF v_cambio_horario THEN
      v_estado_dia := CASE
        WHEN v_entrada_real IS NOT NULL AND v_salida_real IS NOT NULL THEN 'COMPLETO'
        WHEN v_entrada_real IS NOT NULL THEN 'FALTA_SALIDA'
        WHEN v_salida_real IS NOT NULL THEN 'FALTA_ENTRADA'
        ELSE 'AUSENTE'
      END;
    ELSE
      v_estado_dia := v_jornada.estado_dia;
    END IF;

    IF v_estado_dia = 'COMPLETO'
       AND (v_entrada_real IS NULL OR v_salida_real IS NULL) THEN
      RAISE EXCEPTION 'Una jornada COMPLETO requiere entrada y salida';
    END IF;

    IF v_estado_dia = 'FALTA_ENTRADA'
       AND (v_entrada_real IS NOT NULL OR v_salida_real IS NULL) THEN
      RAISE EXCEPTION 'FALTA_ENTRADA requiere salida y ausencia de entrada';
    END IF;

    IF v_estado_dia = 'FALTA_SALIDA'
       AND (v_entrada_real IS NULL OR v_salida_real IS NOT NULL) THEN
      RAISE EXCEPTION 'FALTA_SALIDA requiere entrada y ausencia de salida';
    END IF;

    IF v_estado_dia IN ('AUSENTE', 'DESCANSO', 'VACACIONES', 'LICENCIA')
       AND (v_entrada_real IS NOT NULL OR v_salida_real IS NOT NULL) THEN
      RAISE EXCEPTION 'El estado % no admite marcaciones de entrada o salida', v_estado_dia;
    END IF;

    IF v_solicitud.valores_solicitados ? 'observacion' THEN
      v_observacion := NULLIF(TRIM(
        v_solicitud.valores_solicitados ->> 'observacion'
      ), '');
    ELSE
      v_observacion := v_jornada.observacion;
    END IF;

    v_minutos_tardanza := public.f_private_asistencia_minutos_tardanza(
      v_jornada.entrada_programada, v_entrada_real, v_horario.minutos_tolerancia
    );

    v_minutos_trabajados := CASE
      WHEN v_entrada_real IS NULL OR v_salida_real IS NULL THEN 0
      ELSE GREATEST(
        FLOOR(EXTRACT(EPOCH FROM (v_salida_real - v_entrada_real)) / 60)::integer
          - v_horario.minutos_descanso,
        0
      )
    END;

    UPDATE public.tb_asistencia_jornada
    SET entrada_real = v_entrada_real,
        ingreso_justificado = COALESCE((v_solicitud.valores_solicitados ->> 'ingreso_justificado')::boolean, v_jornada.ingreso_justificado),
        salida_justificada = COALESCE((v_solicitud.valores_solicitados ->> 'salida_justificada')::boolean, v_jornada.salida_justificada),
        dia_justificado = COALESCE((v_solicitud.valores_solicitados ->> 'dia_justificado')::boolean, v_jornada.dia_justificado),
        horario_snapshot = COALESCE(horario_snapshot,to_jsonb(v_horario)),
        salida_real = v_salida_real,
        minutos_tardanza = v_minutos_tardanza,
        minutos_extra = public.f_private_asistencia_minutos_extra(
          v_jornada.salida_programada, v_entrada_real, v_salida_real, v_estado_dia
        ),
        minutos_trabajados = v_minutos_trabajados,
        estado_dia = v_estado_dia,
        fuente = 'CORRECCION',
        version = version + 1,
        observacion = v_observacion,
        id_usuario = v_id_actor,
        fecha_actualizacion = now()
    WHERE id = v_jornada.id;
  END IF;

  UPDATE public.tb_asistencia_solicitud
  SET estado_solicitud = v_decision,
      id_usuario_resuelve = v_id_actor,
      fecha_resolucion = now(),
      motivo_resolucion = TRIM(p_motivo_resolucion),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT jsonb_build_object(
      'id', so.id,
      'id_jornada', so.id_jornada,
      'estado_solicitud', so.estado_solicitud,
      'id_usuario_resuelve', so.id_usuario_resuelve,
      'fecha_resolucion', so.fecha_resolucion,
      'jornada_version', aj.version,
      'jornada_fuente', aj.fuente,
      'mensaje', CASE
        WHEN v_decision = 'APROBADA' THEN 'Correccion aprobada y aplicada'
        ELSE 'Correccion rechazada'
      END
    )
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    WHERE so.id = p_id
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_validar_colaborador(
  p_id_colaborador bigint,
  p_accion character varying,
  p_fecha_referencia date DEFAULT CURRENT_DATE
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
  v_fecha date := COALESCE(p_fecha_referencia, CURRENT_DATE);
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_colaborador c
    WHERE c.id = p_id_colaborador
  ) THEN
    RAISE EXCEPTION 'El colaborador no existe';
  END IF;

  v_contexto := public.f_private_compensacion_contexto(
    'COLABORADORES',
    p_accion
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

  IF v_alcance = 'PROPIO'
     AND p_id_colaborador IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede acceder a su propia ficha laboral';
  END IF;

  IF v_alcance = 'SEDE' AND NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_asignacion a
    WHERE a.id_colaborador = p_id_colaborador
      AND a.id_sucursal = v_id_sucursal_alcance
      AND a.fecha_inicio <= v_fecha
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_fecha)
  ) THEN
    RAISE EXCEPTION 'El colaborador no pertenece a su sede autorizada';
  END IF;

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,p_id_colaborador,v_fecha) THEN
    RAISE EXCEPTION 'El colaborador no pertenece a su equipo vigente';
  END IF;
  RETURN v_contexto;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_incidencia_personal(
  p_id bigint DEFAULT NULL,
  p_bandeja character varying DEFAULT 'TODOS',
  p_categoria character varying DEFAULT NULL,
  p_estado_evento character varying DEFAULT NULL,
  p_id_penalidad_tipo bigint DEFAULT NULL,
  p_id_colaborador bigint DEFAULT NULL,
  p_id_sucursal bigint DEFAULT NULL,
  p_fecha_desde date DEFAULT NULL,
  p_fecha_hasta date DEFAULT NULL,
  p_busqueda character varying DEFAULT NULL,
  p_pagina integer DEFAULT 1,
  p_tamano_pagina integer DEFAULT 50,
  p_concepto character varying DEFAULT NULL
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
  v_id_sucursal_usuario bigint;
  v_bandeja character varying := UPPER(TRIM(COALESCE(p_bandeja, 'TODOS')));
  v_pagina integer := GREATEST(COALESCE(p_pagina, 1), 1);
  v_tamano integer := LEAST(GREATEST(COALESCE(p_tamano_pagina, 50), 1), 200);
  v_total bigint;
  v_items jsonb;
  v_resumen jsonb;
BEGIN
  IF v_bandeja NOT IN ('TODOS', 'RECIBIDOS', 'ENVIADOS', 'HISTORIAL') THEN
    RAISE EXCEPTION 'La bandeja debe ser TODOS, RECIBIDOS, ENVIADOS o HISTORIAL';
  END IF;

  v_contexto := public.f_private_compensacion_contexto('INCIDENCIAS', 'CONSULTAR');
  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;
  v_id_sucursal_alcance := NULLIF(v_contexto ->> 'id_sucursal_alcance', '')::bigint;
  v_id_sucursal_usuario := NULLIF(v_contexto ->> 'id_sucursal_usuario', '')::bigint;

  WITH base AS (
    SELECT
      ev.*,
      te.codigo AS tipo_evento_codigo,
      te.nombre AS tipo_evento_nombre,
      te.categoria,
      COALESCE(ev.datos->'penalidad_tipo_snapshot'->>'codigo', pt.codigo) AS penalidad_codigo,
      COALESCE(ev.datos->'penalidad_tipo_snapshot'->>'nombre', pt.nombre) AS penalidad_nombre,
      COALESCE((ev.criterios_validacion_snapshot->>'importe_descuento')::numeric,
        (ev.datos->'penalidad_tipo_snapshot'->>'monto_referencia')::numeric, pt.monto_referencia) AS monto_referencia,
      COALESCE((ev.criterios_validacion_snapshot->>'importe_bono_reportante')::numeric,
        CASE WHEN ev.datos->'penalidad_tipo_snapshot' ? 'monto_bono_reportante'
          THEN (ev.datos->'penalidad_tipo_snapshot'->>'monto_bono_reportante')::numeric
          ELSE pt.monto_bono_reportante END) AS monto_bono_reportante,
      COALESCE((ev.datos->'penalidad_tipo_snapshot'->>'requiere_respuesta')::boolean, pt.requiere_respuesta) AS requiere_respuesta,
      reportante.nombre_completo AS reportante_nombre,
      reportante.numero_documento AS reportante_documento,
      responsable.nombre_completo AS responsable_nombre,
      responsable.numero_documento AS responsable_documento,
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
    JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id = ev.id_penalidad_tipo
    LEFT JOIN public.tb_compensacion_colaborador reportante
      ON reportante.id = ev.id_colaborador_beneficiario
    JOIN public.tb_compensacion_colaborador responsable
      ON responsable.id = ev.id_colaborador_responsable
    LEFT JOIN public.tb_sucursal so ON so.id = ev.id_sucursal_origen
    LEFT JOIN public.tb_sucursal sr ON sr.id = ev.id_sucursal_responsable
    JOIN public.tb_usuario ur ON ur.id = ev.id_usuario_registra
    WHERE (p_concepto IN ('UNIFORME','INDISCIPLINA') AND upper(pt.codigo) LIKE '%' || p_concepto || '%')
      AND public.f_private_compensacion_equipo_visible(v_contexto,ev.id_colaborador_responsable,(ev.fecha_evento AT TIME ZONE 'America/Lima')::date)
      AND te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
      AND te.codigo NOT IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')
      AND (v_alcance<>'SEDE' OR te.codigo IN('REPORTE_PENALIDAD','AUDITORIA_ACTIVA'))
      AND (p_id IS NULL OR ev.id = p_id)
      AND (p_categoria IS NULL OR te.categoria = UPPER(TRIM(p_categoria)))
      AND (p_estado_evento IS NULL OR ev.estado_evento = UPPER(TRIM(p_estado_evento)))
      AND (p_id_penalidad_tipo IS NULL OR ev.id_penalidad_tipo = p_id_penalidad_tipo)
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
      AND (p_fecha_desde IS NULL OR ev.fecha_evento::date >= p_fecha_desde)
      AND (p_fecha_hasta IS NULL OR ev.fecha_evento::date <= p_fecha_hasta)
      AND (
        p_busqueda IS NULL
        OR ev.titulo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR ev.descripcion ILIKE '%' || TRIM(p_busqueda) || '%'
        OR pt.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
        OR reportante.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR responsable.nombre_completo ILIKE '%' || TRIM(p_busqueda) || '%'
        OR responsable.numero_documento ILIKE '%' || TRIM(p_busqueda) || '%'
      )
      AND (
        v_alcance = 'GLOBAL'
        OR (v_alcance = 'PROPIO' AND v_id_colaborador_actor IN (
          ev.id_colaborador_beneficiario, ev.id_colaborador_responsable
        ))
        OR (v_alcance = 'SEDE' AND v_id_sucursal_alcance IN (
          ev.id_sucursal_origen, ev.id_sucursal_responsable
        ))
      )
      AND (
        v_bandeja = 'TODOS'
        OR (v_bandeja = 'HISTORIAL' AND ev.estado_evento IN (
          'APROBADO', 'RECHAZADO', 'ANULADO', 'LIQUIDADO'
        ))
        OR (
          v_bandeja = 'RECIBIDOS'
          AND ev.estado_evento = 'PENDIENTE'
          AND (
            v_alcance = 'GLOBAL'
            OR ev.id_sucursal_responsable = COALESCE(
              v_id_sucursal_alcance, v_id_sucursal_usuario
            )
          )
        )
        OR (
          v_bandeja = 'ENVIADOS'
          AND ev.estado_evento = 'PENDIENTE'
          AND (
            v_alcance = 'GLOBAL'
            OR ev.id_sucursal_origen = COALESCE(
              v_id_sucursal_alcance, v_id_sucursal_usuario
            )
          )
        )
      )
  ), conteo AS (
    SELECT COUNT(*) AS total FROM base
  ), resumen AS (
    SELECT jsonb_build_object(
      'recibidos_pendientes', COUNT(*) FILTER (WHERE estado_evento = 'PENDIENTE'),
      'aprobados', COUNT(*) FILTER (WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')),
      'rechazados', COUNT(*) FILTER (WHERE estado_evento = 'RECHAZADO'),
      'anulados', COUNT(*) FILTER (WHERE estado_evento = 'ANULADO'),
      'total_descuentos_aprobados', COALESCE(SUM(importe_aprobado) FILTER (
        WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')
      ), 0),
      'total_bonos_reportantes', COALESCE(SUM(
        NULLIF(criterios_validacion_snapshot ->> 'importe_bono_reportante', '')::numeric
      ) FILTER (WHERE estado_evento IN ('APROBADO', 'LIQUIDADO')), 0)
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

REVOKE ALL ON FUNCTION public.f_get_tb_compensacion_incidencia_personal(bigint,character varying,character varying,character varying,bigint,bigint,bigint,date,date,character varying,integer,integer,character varying) FROM PUBLIC,anon;

GRANT EXECUTE ON FUNCTION public.f_get_tb_compensacion_incidencia_personal(bigint,character varying,character varying,character varying,bigint,bigint,bigint,date,date,character varying,integer,integer,character varying) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
 pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_private_compensacion_equipo_visible','f_get_tb_compensacion_colaborador','f_get_tb_asistencia_jornada','f_get_tb_asistencia_panel','f_get_tb_asistencia_marcacion','f_private_asistencia_validar_colaborador','f_get_tb_asistencia_solicitud','f_private_compensacion_incidencia_validar_alcance','f_get_tb_compensacion_incidencia_catalogo','f_get_tb_compensacion_incidencia','f_post_tb_compensacion_incidencia','f_post_tb_asistencia_solicitud_resolver','f_private_compensacion_validar_colaborador','f_get_tb_compensacion_incidencia_personal')
ORDER BY n.nspname,p.proname;
