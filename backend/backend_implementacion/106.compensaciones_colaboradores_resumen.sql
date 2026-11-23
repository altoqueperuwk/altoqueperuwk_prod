-- Resumen del mismo conjunto autorizado y filtrado, antes de paginar.
-- Continuacion selectiva de SQL82; no modifica tablas, permisos ni asignaciones.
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
  v_resumen jsonb;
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
      'resumen', jsonb_build_object('colaboradores',0,'activos',0,'inactivos',0,'sedes',0),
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
  SELECT COUNT(*), jsonb_build_object(
    'colaboradores', COUNT(*),
    'activos', COUNT(*) FILTER (WHERE upper(btrim(estado_nombre)) = 'ACTIVO'),
    'inactivos', COUNT(*) FILTER (WHERE upper(btrim(estado_nombre)) = 'INACTIVO'),
    'sedes', COUNT(DISTINCT id_sucursal))
  INTO v_total, v_resumen FROM base;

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
    'resumen', v_resumen,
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

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
  pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_get_tb_compensacion_colaborador')
ORDER BY n.nspname,p.proname;
