-- ============================================================================
-- COMPENSACIONES - IMPORTACION Y CONSOLIDACION DE ASISTENCIA
-- ============================================================================
-- Objetivo:
--   Recibir filas normalizadas de un Excel del huellero, conservar la fuente,
--   validar y deduplicar marcaciones, y consolidar jornadas diarias.
--
-- Nota:
--   La lectura binaria XLS/XLSX ocurre fuera de PostgreSQL. La RPC de validacion
--   recibe un arreglo JSON con las filas ya extraidas, sin perder datos origen.
--
-- Dependencias:
--   17.compensaciones_personal_configuracion.sql
--   18.compensaciones_asistencia_evidencias.sql
--   19.compensaciones_liquidaciones_cierres_reportes.sql
--   20.compensaciones_seguridad_personal_funciones.sql
--   22.compensaciones_matriz_funciones.sql
-- ============================================================================

-- ============================================================================
-- 1. CONSOLIDACION PRIVADA DE JORNADAS
-- ============================================================================

-- La tolerancia es un umbral, no minutos descontables de la tardanza.
-- Ejemplo: ingreso 09:09 con horario 09:00 y tolerancia 5 => 9 minutos.
CREATE OR REPLACE FUNCTION public.f_private_asistencia_minutos_tardanza(
  p_entrada_programada timestamp with time zone,
  p_entrada_real timestamp with time zone,
  p_minutos_tolerancia integer
)
RETURNS integer
LANGUAGE sql
IMMUTABLE
SET search_path = pg_catalog
AS $$
  SELECT CASE
    WHEN p_entrada_programada IS NULL OR p_entrada_real IS NULL THEN 0
    WHEN p_entrada_real <= p_entrada_programada
      + INTERVAL '5 minutes' THEN 0
    ELSE GREATEST(
      FLOOR(EXTRACT(EPOCH FROM (p_entrada_real - p_entrada_programada)) / 60)::integer,
      0
    )
  END;
$$;

REVOKE ALL ON FUNCTION public.f_private_asistencia_minutos_tardanza(
  timestamp with time zone, timestamp with time zone, integer
) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_asistencia_minutos_extra(
  p_salida_programada timestamptz, p_entrada_real timestamptz,
  p_salida_real timestamptz, p_estado_dia character varying
)
RETURNS integer LANGUAGE sql IMMUTABLE SECURITY DEFINER
SET search_path = pg_catalog
AS $$
  SELECT CASE WHEN p_salida_programada IS NULL OR p_entrada_real IS NULL
    OR p_salida_real IS NULL OR p_estado_dia IS DISTINCT FROM 'COMPLETO'
    OR p_salida_real < p_entrada_real THEN 0
    ELSE GREATEST(FLOOR(EXTRACT(EPOCH FROM (
      p_salida_real - GREATEST(p_salida_programada, p_entrada_real)
    )) / 60)::integer, 0) END;
$$;
REVOKE ALL ON FUNCTION public.f_private_asistencia_minutos_extra(timestamptz,timestamptz,timestamptz,character varying)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.f_private_asistencia_consolidar_carga(
  p_id_carga bigint,
  p_id_usuario bigint
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_carga public.tb_asistencia_carga%ROWTYPE;
  v_registro record;
  v_entrada_programada timestamp with time zone;
  v_salida_programada timestamp with time zone;
  v_entrada_real timestamp with time zone;
  v_salida_real timestamp with time zone;
  v_entrada_tipo timestamp with time zone;
  v_salida_tipo timestamp with time zone;
  v_primera_desconocida timestamp with time zone;
  v_ultima_desconocida timestamp with time zone;
  v_cantidad_desconocidas integer;
  v_total_marcaciones integer;
  v_minutos_tardanza integer;
  v_minutos_extra integer;
  v_minutos_trabajados integer;
  v_estado_dia character varying;
  v_observacion text;
  v_insertadas integer := 0;
  v_actualizadas integer := 0;
  v_omitidas integer := 0;
  v_afectadas integer;
BEGIN
  SELECT * INTO v_carga
  FROM public.tb_asistencia_carga
  WHERE id = p_id_carga
  FOR UPDATE;

  IF v_carga.id IS NULL THEN
    RAISE EXCEPTION 'La carga de asistencia no existe';
  END IF;

  IF v_carga.estado_carga <> 'CONFIRMADA' THEN
    RAISE EXCEPTION 'Solo una carga confirmada puede consolidar jornadas';
  END IF;

  IF v_carga.fecha_desde IS NULL OR v_carga.fecha_hasta IS NULL THEN
    RAISE EXCEPTION 'La carga no tiene un rango de fechas valido';
  END IF;

  FOR v_registro IN
    SELECT
      a.id AS id_asignacion,
      a.id_colaborador,
      j.hora_entrada,
      j.hora_salida,
      j.minutos_tolerancia,
      j.minutos_descanso,
      j.cruza_medianoche,
      to_jsonb(j) AS horario_snapshot,
      public.f_private_compensacion_calendario_asignacion(a.id, d.fecha) AS fechas_no_laborables,
      d.fecha
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo cargo ON cargo.id = a.id_cargo
    JOIN public.tb_estado ea ON ea.id = a.id_estado
    CROSS JOIN LATERAL (
      SELECT gs::date AS fecha
      FROM generate_series(
        GREATEST(a.fecha_inicio, v_carga.fecha_desde)::timestamp,
        LEAST(COALESCE(a.fecha_fin, v_carga.fecha_hasta), v_carga.fecha_hasta)::timestamp,
        INTERVAL '1 day'
      ) gs
    ) d
    CROSS JOIN LATERAL public.f_private_compensacion_horario_asignacion(a.id,d.fecha) j
    WHERE UPPER(ea.nombre) = 'ACTIVO'
      -- Confirmacion del cliente: el perfil virtual no marca en el huellero.
      AND cargo.codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
      AND a.fecha_inicio <= v_carga.fecha_hasta
      AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_carga.fecha_desde)
      AND EXTRACT(ISODOW FROM d.fecha)::smallint = ANY(j.dias_semana)
    ORDER BY d.fecha, a.id_colaborador
  LOOP
    v_entrada_programada := (
      v_registro.fecha + v_registro.hora_entrada
    ) AT TIME ZONE v_carga.zona_horaria;
    v_salida_programada := (
      v_registro.fecha
      + CASE WHEN v_registro.cruza_medianoche THEN 1 ELSE 0 END
      + v_registro.hora_salida
    ) AT TIME ZONE v_carga.zona_horaria;

    SELECT
      MIN(m.fecha_hora_marcacion) FILTER (
        WHERE m.tipo_marcacion = 'ENTRADA'
      ),
      MAX(m.fecha_hora_marcacion) FILTER (
        WHERE m.tipo_marcacion = 'SALIDA'
      ),
      MIN(m.fecha_hora_marcacion) FILTER (
        WHERE m.tipo_marcacion = 'DESCONOCIDA'
      ),
      MAX(m.fecha_hora_marcacion) FILTER (
        WHERE m.tipo_marcacion = 'DESCONOCIDA'
      ),
      COUNT(*) FILTER (
        WHERE m.tipo_marcacion = 'DESCONOCIDA'
      )::integer,
      COUNT(*)::integer
    INTO
      v_entrada_tipo,
      v_salida_tipo,
      v_primera_desconocida,
      v_ultima_desconocida,
      v_cantidad_desconocidas,
      v_total_marcaciones
    FROM public.tb_asistencia_marcacion m
    JOIN public.tb_asistencia_carga ca ON ca.id = m.id_carga
    WHERE m.id_colaborador = v_registro.id_colaborador
      AND m.estado_validacion = 'VALIDA'
      AND ca.estado_carga = 'CONFIRMADA'
      AND (
        (
          NOT v_registro.cruza_medianoche
          AND (m.fecha_hora_marcacion AT TIME ZONE v_carga.zona_horaria)::date
              = v_registro.fecha
        )
        OR (
          v_registro.cruza_medianoche
          AND m.fecha_hora_marcacion >= v_entrada_programada - INTERVAL '6 hours'
          AND m.fecha_hora_marcacion <= v_salida_programada + INTERVAL '6 hours'
        )
      );

    v_entrada_real := COALESCE(
      v_entrada_tipo,
      CASE
        WHEN v_cantidad_desconocidas >= 2 THEN v_primera_desconocida
        ELSE NULL
      END
    );
    v_salida_real := COALESCE(
      v_salida_tipo,
      CASE
        WHEN v_cantidad_desconocidas >= 2 THEN v_ultima_desconocida
        ELSE NULL
      END
    );
    v_estado_dia := NULL;
    v_observacion := NULL;

    IF v_entrada_real IS NOT NULL
       AND v_salida_real IS NOT NULL
       AND v_salida_real < v_entrada_real THEN
      v_salida_real := NULL;
      v_estado_dia := 'PENDIENTE';
      v_observacion := 'La salida identificada es anterior a la entrada';
    END IF;

    IF v_estado_dia = 'PENDIENTE' THEN
      NULL;
    ELSIF v_total_marcaciones = 0 AND v_registro.fecha = ANY(v_registro.fechas_no_laborables) THEN
      v_estado_dia := 'DESCANSO';
      v_observacion := 'Fecha no laborable del calendario de la matriz publicada';
    ELSIF v_total_marcaciones = 0 THEN
      v_estado_dia := 'AUSENTE';
      v_observacion := 'Sin marcaciones validas para la jornada programada';
    ELSIF v_entrada_real IS NOT NULL AND v_salida_real IS NOT NULL THEN
      v_estado_dia := 'COMPLETO';
      v_observacion := NULL;
    ELSIF v_entrada_real IS NOT NULL THEN
      v_estado_dia := 'FALTA_SALIDA';
      v_observacion := 'Solo se identifico la marcacion de entrada';
    ELSIF v_salida_real IS NOT NULL THEN
      v_estado_dia := 'FALTA_ENTRADA';
      v_observacion := 'Solo se identifico la marcacion de salida';
    ELSE
      v_estado_dia := 'PENDIENTE';
      v_observacion := 'Marcacion sin tipo que requiere conciliacion manual';
    END IF;

    v_minutos_tardanza := public.f_private_asistencia_minutos_tardanza(
      v_entrada_programada, v_entrada_real, v_registro.minutos_tolerancia
    );
    v_minutos_extra := public.f_private_asistencia_minutos_extra(
      v_salida_programada, v_entrada_real, v_salida_real, v_estado_dia
    );

    v_minutos_trabajados := CASE
      WHEN v_entrada_real IS NULL OR v_salida_real IS NULL THEN 0
      ELSE GREATEST(
        FLOOR(EXTRACT(EPOCH FROM (v_salida_real - v_entrada_real)) / 60)::integer
          - v_registro.minutos_descanso,
        0
      )
    END;

    IF EXISTS (
      SELECT 1
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = v_registro.id_colaborador
        AND aj.fecha = v_registro.fecha
        AND aj.fuente NOT IN ('HUELLERO', 'MIGRACION')
    ) THEN
      v_omitidas := v_omitidas + 1;
      CONTINUE;
    END IF;

    INSERT INTO public.tb_asistencia_jornada (
      id_colaborador,
      id_asignacion,
      id_carga,
      fecha,
      entrada_programada,
      salida_programada,
      entrada_real,
      salida_real,
      minutos_tardanza,
      minutos_extra,
      minutos_trabajados,
      estado_dia,
      fuente,
      version,
      observacion,
      id_usuario,
      horario_snapshot
    ) VALUES (
      v_registro.id_colaborador,
      v_registro.id_asignacion,
      p_id_carga,
      v_registro.fecha,
      v_entrada_programada,
      v_salida_programada,
      v_entrada_real,
      v_salida_real,
      v_minutos_tardanza,
      v_minutos_extra,
      v_minutos_trabajados,
      v_estado_dia,
      'HUELLERO',
      1,
      v_observacion,
      p_id_usuario,
      v_registro.horario_snapshot
    )
    ON CONFLICT (id_colaborador, fecha) DO UPDATE
    SET id_asignacion = EXCLUDED.id_asignacion,
        id_carga = EXCLUDED.id_carga,
        entrada_programada = EXCLUDED.entrada_programada,
        salida_programada = EXCLUDED.salida_programada,
        entrada_real = EXCLUDED.entrada_real,
        salida_real = EXCLUDED.salida_real,
        minutos_tardanza = EXCLUDED.minutos_tardanza,
        minutos_extra = EXCLUDED.minutos_extra,
        minutos_trabajados = EXCLUDED.minutos_trabajados,
        estado_dia = EXCLUDED.estado_dia,
        fuente = EXCLUDED.fuente,
        version = public.tb_asistencia_jornada.version + 1,
        observacion = EXCLUDED.observacion,
        id_usuario = EXCLUDED.id_usuario,
        horario_snapshot = EXCLUDED.horario_snapshot,
        fecha_actualizacion = now()
    WHERE public.tb_asistencia_jornada.fuente IN ('HUELLERO', 'MIGRACION');

    GET DIAGNOSTICS v_afectadas = ROW_COUNT;
    IF v_afectadas = 0 THEN
      v_omitidas := v_omitidas + 1;
    ELSIF EXISTS (
      SELECT 1
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = v_registro.id_colaborador
        AND aj.fecha = v_registro.fecha
        AND aj.version > 1
    ) THEN
      v_actualizadas := v_actualizadas + 1;
    ELSE
      v_insertadas := v_insertadas + 1;
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'jornadas_insertadas', v_insertadas,
    'jornadas_actualizadas', v_actualizadas,
    'jornadas_omitidas', v_omitidas,
    'minutos_extra_calculados', true,
    'observacion', 'Minutos posteriores a la salida; valorizacion sujeta a regla publicada y aprobacion de liquidacion'
  );
END;
$$;

REVOKE ALL ON FUNCTION public.f_private_asistencia_consolidar_carga(
  bigint, bigint
) FROM PUBLIC, anon, authenticated;

-- ============================================================================
-- 2. CONSULTA Y REGISTRO DE CARGAS
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_get_tb_asistencia_carga(
  p_id bigint DEFAULT NULL,
  p_estado_carga character varying DEFAULT NULL,
  p_fecha_desde date DEFAULT NULL,
  p_fecha_hasta date DEFAULT NULL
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
  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'CONSULTAR'
  );

  IF (v_contexto ->> 'alcance') = 'PROPIO' THEN
    RAISE EXCEPTION 'La consulta de cargas requiere alcance SEDE o GLOBAL';
  END IF;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', ca.id,
    'nombre_archivo', ca.nombre_archivo,
    'ruta_archivo', CASE
      WHEN (v_contexto ->> 'alcance') = 'GLOBAL' THEN ca.ruta_archivo
      ELSE NULL
    END,
    'hash_archivo', ca.hash_archivo,
    'formato', ca.formato,
    'mime_type', ca.mime_type,
    'tamano_bytes', ca.tamano_bytes,
    'version_plantilla', ca.version_plantilla,
    'nombre_hoja', ca.nombre_hoja,
    'fecha_desde', ca.fecha_desde,
    'fecha_hasta', ca.fecha_hasta,
    'zona_horaria', ca.zona_horaria,
    'estado_carga', ca.estado_carga,
    'total_filas', ca.total_filas,
    'total_validas', ca.total_validas,
    'total_invalidas', ca.total_invalidas,
    'total_duplicadas', ca.total_duplicadas,
    'resumen_error', ca.resumen_error,
    'id_usuario_confirma', ca.id_usuario_confirma,
    'fecha_confirmacion', ca.fecha_confirmacion,
    'id_usuario', ca.id_usuario,
    'fecha_registro', ca.fecha_registro,
    'fecha_actualizacion', ca.fecha_actualizacion
  )
  FROM public.tb_asistencia_carga ca
  WHERE (p_id IS NULL OR ca.id = p_id)
    AND (
      p_estado_carga IS NULL
      OR ca.estado_carga = UPPER(TRIM(p_estado_carga))
    )
    AND (p_fecha_desde IS NULL OR ca.fecha_hasta >= p_fecha_desde)
    AND (p_fecha_hasta IS NULL OR ca.fecha_desde <= p_fecha_hasta)
  ORDER BY ca.fecha_registro DESC, ca.id DESC;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_carga(
  p_nombre_archivo character varying,
  p_ruta_archivo character varying,
  p_hash_archivo character varying,
  p_formato character varying DEFAULT 'XLSX',
  p_mime_type character varying DEFAULT NULL,
  p_tamano_bytes bigint DEFAULT NULL,
  p_version_plantilla character varying DEFAULT NULL,
  p_nombre_hoja character varying DEFAULT NULL,
  p_zona_horaria character varying DEFAULT 'America/Lima'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_id bigint;
  v_creado boolean := false;
  v_zona_horaria character varying;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'REGISTRAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La importacion del archivo general requiere alcance GLOBAL';
  END IF;

  IF NULLIF(TRIM(p_nombre_archivo), '') IS NULL
     OR NULLIF(TRIM(p_ruta_archivo), '') IS NULL
     OR NULLIF(TRIM(p_hash_archivo), '') IS NULL THEN
    RAISE EXCEPTION 'Nombre, ruta y hash del archivo son obligatorios';
  END IF;

  IF LENGTH(TRIM(p_hash_archivo)) < 32 THEN
    RAISE EXCEPTION 'El hash del archivo no tiene una longitud valida';
  END IF;

  v_zona_horaria := COALESCE(
    NULLIF(TRIM(p_zona_horaria), ''),
    'America/Lima'
  );

  IF NOT EXISTS (SELECT 1 FROM pg_timezone_names WHERE name = v_zona_horaria) THEN
    RAISE EXCEPTION 'La zona horaria indicada no existe: %', v_zona_horaria;
  END IF;

  INSERT INTO public.tb_asistencia_carga (
    nombre_archivo,
    ruta_archivo,
    hash_archivo,
    formato,
    mime_type,
    tamano_bytes,
    version_plantilla,
    nombre_hoja,
    zona_horaria,
    estado_carga,
    id_usuario
  ) VALUES (
    TRIM(p_nombre_archivo),
    TRIM(p_ruta_archivo),
    LOWER(TRIM(p_hash_archivo)),
    UPPER(TRIM(COALESCE(p_formato, 'XLSX'))),
    NULLIF(TRIM(p_mime_type), ''),
    p_tamano_bytes,
    NULLIF(TRIM(p_version_plantilla), ''),
    NULLIF(TRIM(p_nombre_hoja), ''),
    v_zona_horaria,
    'CARGADA',
    v_id_actor
  )
  ON CONFLICT (hash_archivo) DO NOTHING
  RETURNING id INTO v_id;

  IF v_id IS NOT NULL THEN
    v_creado := true;
  ELSE
    SELECT id INTO v_id
    FROM public.tb_asistencia_carga
    WHERE hash_archivo = LOWER(TRIM(p_hash_archivo));
  END IF;

  RETURN (
    SELECT jsonb_build_object(
      'id', ca.id,
      'nombre_archivo', ca.nombre_archivo,
      'hash_archivo', ca.hash_archivo,
      'estado_carga', ca.estado_carga,
      'creado', v_creado,
      'mensaje', CASE
        WHEN v_creado THEN 'Carga registrada para validacion'
        ELSE 'El archivo ya fue registrado anteriormente'
      END
    )
    FROM public.tb_asistencia_carga ca
    WHERE ca.id = v_id
  );
END;
$$;

-- ============================================================================
-- 3. VALIDACION DE FILAS NORMALIZADAS
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_carga_validar(
  p_id_carga bigint,
  p_filas jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_carga public.tb_asistencia_carga%ROWTYPE;
  v_fila jsonb;
  v_numero_fila integer;
  v_codigo_huellero character varying;
  v_documento character varying;
  v_nombre character varying;
  v_fecha_hora timestamp with time zone;
  v_fecha_texto character varying;
  v_tipo character varying;
  v_id_codigo bigint;
  v_id_documento bigint;
  v_id_colaborador bigint;
  v_huella character varying;
  v_estado character varying;
  v_codigo_error character varying;
  v_mensaje_error text;
  v_total integer := 0;
  v_validas integer := 0;
  v_invalidas integer := 0;
  v_duplicadas integer := 0;
  v_fecha_desde date;
  v_fecha_hasta date;
  v_errores jsonb := '[]'::jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'REGISTRAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La validacion del archivo general requiere alcance GLOBAL';
  END IF;

  IF p_filas IS NULL OR jsonb_typeof(p_filas) <> 'array' THEN
    RAISE EXCEPTION 'Las filas deben enviarse como un arreglo JSON';
  END IF;

  IF jsonb_array_length(p_filas) = 0 THEN
    RAISE EXCEPTION 'El archivo no contiene filas para validar';
  END IF;

  SELECT * INTO v_carga
  FROM public.tb_asistencia_carga
  WHERE id = p_id_carga
  FOR UPDATE;

  IF v_carga.id IS NULL THEN
    RAISE EXCEPTION 'La carga de asistencia no existe';
  END IF;

  IF v_carga.estado_carga <> 'CARGADA' THEN
    RAISE EXCEPTION 'La carga ya fue validada, confirmada, rechazada o anulada';
  END IF;

  FOR v_fila IN SELECT value FROM jsonb_array_elements(p_filas)
  LOOP
    v_total := v_total + 1;
    v_numero_fila := NULL;
    v_codigo_huellero := NULLIF(TRIM(v_fila ->> 'codigo_huellero'), '');
    v_documento := NULLIF(TRIM(v_fila ->> 'documento'), '');
    v_nombre := NULLIF(TRIM(v_fila ->> 'nombre'), '');
    v_fecha_texto := NULLIF(TRIM(v_fila ->> 'fecha_hora'), '');
    v_fecha_hora := NULL;
    v_tipo := UPPER(COALESCE(NULLIF(TRIM(v_fila ->> 'tipo_marcacion'), ''), 'DESCONOCIDA'));
    v_id_codigo := NULL;
    v_id_documento := NULL;
    v_id_colaborador := NULL;
    v_estado := 'VALIDA';
    v_codigo_error := NULL;
    v_mensaje_error := NULL;

    BEGIN
      v_numero_fila := (v_fila ->> 'numero_fila')::integer;
      IF v_numero_fila <= 0 THEN
        RAISE EXCEPTION 'numero de fila invalido';
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_numero_fila := 1000000000 + v_total;
      v_estado := 'INVALIDA';
      v_codigo_error := 'FILA_INVALIDA';
      v_mensaje_error := 'El numero de fila no es valido; se asigno un identificador tecnico';
    END;

    IF v_fecha_texto IS NULL
       OR v_fecha_texto !~ '(Z|[+-][0-9]{2}:[0-9]{2})$' THEN
      v_estado := 'INVALIDA';
      v_codigo_error := COALESCE(v_codigo_error, 'FECHA_SIN_ZONA');
      v_mensaje_error := COALESCE(
        v_mensaje_error,
        'La fecha debe estar en formato ISO-8601 e incluir zona horaria'
      );
    ELSE
      BEGIN
        v_fecha_hora := v_fecha_texto::timestamp with time zone;
      EXCEPTION WHEN OTHERS THEN
        v_estado := 'INVALIDA';
        v_codigo_error := COALESCE(v_codigo_error, 'FECHA_INVALIDA');
        v_mensaje_error := COALESCE(v_mensaje_error, 'La fecha y hora no se pudo interpretar');
      END;
    END IF;

    IF v_tipo NOT IN ('ENTRADA', 'SALIDA', 'DESCONOCIDA') THEN
      v_tipo := 'DESCONOCIDA';
      v_estado := 'INVALIDA';
      v_codigo_error := COALESCE(v_codigo_error, 'TIPO_INVALIDO');
      v_mensaje_error := COALESCE(v_mensaje_error, 'El tipo de marcacion no es valido');
    END IF;

    IF v_codigo_huellero IS NOT NULL THEN
      SELECT c.id INTO v_id_codigo
      FROM public.tb_compensacion_colaborador c
      WHERE c.codigo_huellero = v_codigo_huellero
      LIMIT 1;
    END IF;

    IF v_documento IS NOT NULL THEN
      SELECT c.id INTO v_id_documento
      FROM public.tb_compensacion_colaborador c
      WHERE c.numero_documento = v_documento
      LIMIT 1;
    END IF;

    IF v_id_codigo IS NOT NULL
       AND v_id_documento IS NOT NULL
       AND v_id_codigo <> v_id_documento THEN
      v_estado := 'INVALIDA';
      v_codigo_error := COALESCE(v_codigo_error, 'COLABORADOR_CONFLICTO');
      v_mensaje_error := COALESCE(
        v_mensaje_error,
        'El codigo de huellero y el documento pertenecen a colaboradores distintos'
      );
    ELSE
      v_id_colaborador := COALESCE(v_id_codigo, v_id_documento);
    END IF;

    IF v_id_colaborador IS NULL THEN
      v_estado := 'INVALIDA';
      v_codigo_error := COALESCE(v_codigo_error, 'COLABORADOR_NO_IDENTIFICADO');
      v_mensaje_error := COALESCE(
        v_mensaje_error,
        'No se encontro un colaborador para el codigo o documento informado'
      );
    END IF;

    IF v_id_colaborador IS NOT NULL AND v_fecha_hora IS NOT NULL
       AND NOT EXISTS (
         SELECT 1
         FROM public.tb_compensacion_asignacion a
         WHERE a.id_colaborador = v_id_colaborador
           AND a.fecha_inicio <= (v_fecha_hora AT TIME ZONE v_carga.zona_horaria)::date
           AND (
             a.fecha_fin IS NULL
             OR a.fecha_fin >= (v_fecha_hora AT TIME ZONE v_carga.zona_horaria)::date
           )
       ) THEN
      v_estado := 'INVALIDA';
      v_codigo_error := COALESCE(v_codigo_error, 'SIN_ASIGNACION');
      v_mensaje_error := COALESCE(
        v_mensaje_error,
        'El colaborador no tiene asignacion vigente para la fecha'
      );
    END IF;

    IF v_fecha_hora IS NOT NULL AND EXISTS (
      SELECT 1
      FROM public.tb_compensacion_periodo pe
      WHERE pe.estado_periodo = 'CERRADO'
        AND (v_fecha_hora AT TIME ZONE v_carga.zona_horaria)::date
            BETWEEN pe.fecha_inicio AND pe.fecha_fin
    ) THEN
      v_estado := 'INVALIDA';
      v_codigo_error := COALESCE(v_codigo_error, 'PERIODO_CERRADO');
      v_mensaje_error := COALESCE(
        v_mensaje_error,
        'La marcacion pertenece a un periodo cerrado'
      );
    END IF;

    v_huella := md5(
      COALESCE(v_id_colaborador::text, v_codigo_huellero, v_documento, 'SIN_PERSONA')
      || '|'
      || COALESCE(v_fecha_hora::text, v_fecha_texto, 'SIN_FECHA')
    );

    IF v_estado = 'VALIDA' AND EXISTS (
      SELECT 1
      FROM public.tb_asistencia_marcacion m
      WHERE m.huella_marcacion = v_huella
        AND m.estado_validacion IN ('VALIDA', 'DUPLICADA')
    ) THEN
      v_estado := 'DUPLICADA';
      v_codigo_error := 'MARCACION_DUPLICADA';
      v_mensaje_error := 'La marcacion ya existe en esta u otra carga';
    END IF;

    INSERT INTO public.tb_asistencia_marcacion (
      id_carga,
      id_colaborador,
      numero_fila,
      codigo_huellero,
      documento_origen,
      nombre_origen,
      fecha_hora_marcacion,
      fecha_hora_origen,
      tipo_marcacion,
      huella_marcacion,
      estado_validacion,
      codigo_error,
      mensaje_error,
      datos_origen,
      id_usuario
    ) VALUES (
      p_id_carga,
      v_id_colaborador,
      v_numero_fila,
      v_codigo_huellero,
      v_documento,
      v_nombre,
      v_fecha_hora,
      v_fecha_texto,
      v_tipo,
      v_huella,
      v_estado,
      v_codigo_error,
      v_mensaje_error,
      COALESCE(v_fila -> 'datos_origen', v_fila, '{}'::jsonb),
      v_id_actor
    );

    IF v_estado = 'VALIDA' THEN
      v_validas := v_validas + 1;
      v_fecha_desde := LEAST(
        COALESCE(v_fecha_desde, (v_fecha_hora AT TIME ZONE v_carga.zona_horaria)::date),
        (v_fecha_hora AT TIME ZONE v_carga.zona_horaria)::date
      );
      v_fecha_hasta := GREATEST(
        COALESCE(v_fecha_hasta, (v_fecha_hora AT TIME ZONE v_carga.zona_horaria)::date),
        (v_fecha_hora AT TIME ZONE v_carga.zona_horaria)::date
      );
    ELSIF v_estado = 'DUPLICADA' THEN
      v_duplicadas := v_duplicadas + 1;
    ELSE
      v_invalidas := v_invalidas + 1;
    END IF;

    IF v_estado <> 'VALIDA' AND jsonb_array_length(v_errores) < 500 THEN
      v_errores := v_errores || jsonb_build_array(jsonb_build_object(
        'numero_fila', v_numero_fila,
        'codigo_error', v_codigo_error,
        'mensaje', v_mensaje_error
      ));
    END IF;
  END LOOP;

  UPDATE public.tb_asistencia_carga
  SET fecha_desde = v_fecha_desde,
      fecha_hasta = v_fecha_hasta,
      estado_carga = 'VALIDADA',
      total_filas = v_total,
      total_validas = v_validas,
      total_invalidas = v_invalidas,
      total_duplicadas = v_duplicadas,
      resumen_error = v_errores,
      fecha_actualizacion = now()
  WHERE id = p_id_carga;

  RETURN jsonb_build_object(
    'id_carga', p_id_carga,
    'estado_carga', 'VALIDADA',
    'fecha_desde', v_fecha_desde,
    'fecha_hasta', v_fecha_hasta,
    'total_filas', v_total,
    'total_validas', v_validas,
    'total_invalidas', v_invalidas,
    'total_duplicadas', v_duplicadas,
    'errores', v_errores,
    'errores_truncados', v_invalidas + v_duplicadas > jsonb_array_length(v_errores)
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'El archivo contiene numeros de fila repetidos';
END;
$$;

-- ============================================================================
-- 4. VISTA PREVIA DE MARCACIONES
-- ============================================================================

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
          v_alcance = 'SEDE'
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

-- ============================================================================
-- 5. CONFIRMACION Y CONSOLIDACION
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_carga_confirmar(
  p_id_carga bigint
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_carga public.tb_asistencia_carga%ROWTYPE;
  v_resultado jsonb;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'ASISTENCIA',
    'REVISAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF (v_contexto ->> 'alcance') <> 'GLOBAL' THEN
    RAISE EXCEPTION 'La confirmacion del archivo general requiere alcance GLOBAL';
  END IF;

  SELECT * INTO v_carga
  FROM public.tb_asistencia_carga
  WHERE id = p_id_carga
  FOR UPDATE;

  IF v_carga.id IS NULL THEN
    RAISE EXCEPTION 'La carga de asistencia no existe';
  END IF;

  IF v_carga.estado_carga = 'CONFIRMADA' THEN
    RETURN jsonb_build_object(
      'id_carga', v_carga.id,
      'estado_carga', v_carga.estado_carga,
      'confirmada', false,
      'mensaje', 'La carga ya se encontraba confirmada'
    );
  END IF;

  IF v_carga.estado_carga <> 'VALIDADA' THEN
    RAISE EXCEPTION 'Solo una carga validada puede confirmarse';
  END IF;

  IF v_carga.total_validas = 0 THEN
    RAISE EXCEPTION 'La carga no contiene marcaciones validas para confirmar';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo = 'CERRADO'
      AND daterange(pe.fecha_inicio, pe.fecha_fin, '[]')
          && daterange(v_carga.fecha_desde, v_carga.fecha_hasta, '[]')
  ) THEN
    RAISE EXCEPTION 'La carga alcanza un periodo cerrado';
  END IF;

  UPDATE public.tb_asistencia_carga
  SET estado_carga = 'CONFIRMADA',
      id_usuario_confirma = v_id_actor,
      fecha_confirmacion = now(),
      fecha_actualizacion = now()
  WHERE id = p_id_carga;

  v_resultado := public.f_private_asistencia_consolidar_carga(
    p_id_carga,
    v_id_actor
  );

  RETURN jsonb_build_object(
    'id_carga', p_id_carga,
    'estado_carga', 'CONFIRMADA',
    'confirmada', true,
    'total_validas', v_carga.total_validas,
    'total_invalidas', v_carga.total_invalidas,
    'total_duplicadas', v_carga.total_duplicadas,
    'consolidacion', v_resultado,
    'mensaje', 'Carga confirmada y jornadas consolidadas'
  );
END;
$$;

-- ============================================================================
-- 6. CONSULTA DE JORNADAS CONSOLIDADAS
-- ============================================================================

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
    WHERE aj.fecha BETWEEN p_fecha_desde AND p_fecha_hasta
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

-- ============================================================================
-- 7. PERMISOS DE EJECUCION
-- ============================================================================

REVOKE ALL ON FUNCTION public.f_get_tb_asistencia_carga(
  bigint, character varying, date, date
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_asistencia_carga(
  bigint, character varying, date, date
) TO authenticated;

REVOKE ALL ON FUNCTION public.f_post_tb_asistencia_carga(
  character varying, character varying, character varying, character varying,
  character varying, bigint, character varying, character varying,
  character varying
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_post_tb_asistencia_carga(
  character varying, character varying, character varying, character varying,
  character varying, bigint, character varying, character varying,
  character varying
) TO authenticated;

REVOKE ALL ON FUNCTION public.f_post_tb_asistencia_carga_validar(
  bigint, jsonb
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_post_tb_asistencia_carga_validar(
  bigint, jsonb
) TO authenticated;

REVOKE ALL ON FUNCTION public.f_get_tb_asistencia_marcacion(
  bigint, character varying, character varying, integer, integer
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_asistencia_marcacion(
  bigint, character varying, character varying, integer, integer
) TO authenticated;

REVOKE ALL ON FUNCTION public.f_post_tb_asistencia_carga_confirmar(
  bigint
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_post_tb_asistencia_carga_confirmar(
  bigint
) TO authenticated;

REVOKE ALL ON FUNCTION public.f_get_tb_asistencia_jornada(
  date, date, bigint, bigint, character varying, character varying,
  integer, integer
) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_asistencia_jornada(
  date, date, bigint, bigint, character varying, character varying,
  integer, integer
) TO authenticated;

-- ============================================================================
-- 8. CABECERA Y ESTADOS OPERATIVOS (B2-02)
-- ============================================================================

CREATE OR REPLACE FUNCTION public.f_private_asistencia_estados_visualizacion(
  p_entrada_programada timestamptz, p_salida_programada timestamptz,
  p_entrada_real timestamptz, p_salida_real timestamptz,
  p_minutos_tardanza integer, p_estado_dia character varying,
  p_es_virtual boolean DEFAULT false
)
RETURNS jsonb LANGUAGE sql IMMUTABLE SECURITY DEFINER
SET search_path = pg_catalog
AS $$
  SELECT jsonb_build_object(
    'estado_entrada', CASE
      WHEN p_es_virtual THEN 'NO_APLICA'
      WHEN p_salida_real < p_entrada_real THEN 'DATOS_INCONSISTENTES'
      WHEN p_estado_dia IN ('JUSTIFICADO','VACACIONES','LICENCIA','DESCANSO','AUSENTE','PENDIENTE') THEN p_estado_dia
      WHEN p_entrada_real IS NULL THEN 'SIN_MARCACION'
      WHEN p_entrada_programada IS NULL THEN 'SIN_HORARIO'
      WHEN COALESCE(p_minutos_tardanza,0) > 0 THEN 'TARDE'
      ELSE 'A_TIEMPO' END,
    'estado_salida', CASE
      WHEN p_es_virtual THEN 'NO_APLICA'
      WHEN p_salida_real < p_entrada_real THEN 'DATOS_INCONSISTENTES'
      WHEN p_estado_dia IN ('JUSTIFICADO','VACACIONES','LICENCIA','DESCANSO','AUSENTE','PENDIENTE') THEN p_estado_dia
      WHEN p_salida_real IS NULL THEN 'SIN_MARCACION'
      WHEN p_salida_programada IS NULL THEN 'SIN_HORARIO'
      WHEN p_salida_real < p_salida_programada THEN 'ANTICIPADA'
      ELSE 'A_TIEMPO' END);
$$;
REVOKE ALL ON FUNCTION public.f_private_asistencia_estados_visualizacion(
  timestamptz,timestamptz,timestamptz,timestamptz,integer,character varying,boolean
) FROM PUBLIC,anon,authenticated;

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
    WHERE aj.fecha BETWEEN p_fecha_desde AND p_fecha_hasta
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
REVOKE ALL ON FUNCTION public.f_get_tb_asistencia_panel(
  date,date,bigint,bigint,character varying,character varying,integer,integer
) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_asistencia_panel(
  date,date,bigint,bigint,character varying,character varying,integer,integer
) TO authenticated;

-- ============================================================================
-- 9. PUNTUALIDAD MENSUAL AUTOMATICA
-- ============================================================================
CREATE OR REPLACE FUNCTION public.f_private_compensacion_puntualidad_mes(
  p_periodo date, p_id_colaborador bigint
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER
SET search_path = public, auth
AS $$
DECLARE
  desde date := date_trunc('month',p_periodo)::date;
  hasta date := (date_trunc('month',p_periodo)+interval '1 month - 1 day')::date;
  referencia date;
  a public.tb_compensacion_asignacion%ROWTYPE;
  r public.tb_compensacion_regla%ROWTYPE;
  jornadas integer; tardanzas integer; incompletas integer; incidencias integer; evaluables integer;
  primera bigint; monto numeric := 0; importe numeric := 0; estado text; motivo text;
  detalle jsonb; concepto bigint; seguimiento jsonb;
BEGIN
  IF p_periodo IS NULL OR p_id_colaborador IS NULL THEN RAISE EXCEPTION 'Mes y colaborador obligatorios'; END IF;
  referencia := LEAST(hasta,(now() AT TIME ZONE 'America/Lima')::date);
  SELECT ax.* INTO a FROM public.tb_compensacion_asignacion ax
    JOIN public.tb_estado e ON e.id=ax.id_estado AND upper(e.nombre)='ACTIVO'
    WHERE ax.id_colaborador=p_id_colaborador AND ax.fecha_inicio<=LEAST(hasta,referencia)
      AND (ax.fecha_fin IS NULL OR ax.fecha_fin>=desde)
    ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1;
  IF a.id IS NOT NULL THEN
    SELECT rx.* INTO r FROM public.f_private_compensacion_reglas_colaborador_fecha(a.id_plan,referencia,p_id_colaborador) rx
      JOIN public.tb_compensacion_concepto co ON co.id=rx.id_concepto AND co.codigo='BONO_PUNTUALIDAD'
      JOIN public.tb_estado ec ON ec.id=co.id_estado AND upper(ec.nombre)='ACTIVO'
      JOIN public.tb_estado er ON er.id=rx.id_estado AND upper(er.nombre)='ACTIVO'
      WHERE (rx.id_cargo IS NULL OR rx.id_cargo=a.id_cargo) AND (rx.id_sucursal IS NULL OR rx.id_sucursal=a.id_sucursal)
      ORDER BY ((rx.id_cargo IS NOT NULL)::int+(rx.id_sucursal IS NOT NULL)::int) DESC,rx.prioridad DESC,rx.id DESC LIMIT 1;
  END IF;
  monto := GREATEST(LEAST(COALESCE(r.monto,0),COALESCE(r.tope_importe,r.monto,0)),0);
  SELECT count(*)::int,
    count(*) FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)>0)::int,
    count(*) FILTER(WHERE j.estado_dia IN('PENDIENTE','FALTA_ENTRADA','FALTA_SALIDA')
      OR (j.estado_dia='COMPLETO' AND (j.entrada_programada IS NULL OR j.entrada_real IS NULL OR j.salida_real IS NULL)))::int,
    min(j.id) FILTER(WHERE j.entrada_real IS NOT NULL AND j.entrada_programada IS NOT NULL),
    count(*) FILTER(WHERE j.entrada_real IS NOT NULL AND j.entrada_programada IS NOT NULL)::int,
    COALESCE(jsonb_agg(jsonb_build_object('fecha',j.fecha,'entrada_programada',j.entrada_programada,
      'entrada_real',j.entrada_real,'minutos',public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5))
      ORDER BY j.fecha) FILTER(WHERE public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5)>0),'[]'::jsonb)
    INTO jornadas,tardanzas,incompletas,primera,evaluables,detalle
    FROM public.tb_asistencia_jornada j WHERE j.id_colaborador=p_id_colaborador AND j.fecha BETWEEN desde AND hasta;
  SELECT count(*)::int INTO incidencias FROM public.tb_compensacion_evento ev
    LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
    WHERE ev.id_colaborador_responsable=p_id_colaborador AND ev.periodo_imputacion=desde
      AND ev.estado_evento IN('APROBADO','LIQUIDADO')
      AND COALESCE(ev.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo,'') ~ '(UNIFORME|INDISCIPLINA)$';
  IF tardanzas>0 THEN estado:='PERDIDO'; motivo:='Una tardanza mayor a 5 minutos hace perder el bono de todo el mes';
  ELSIF incidencias>0 THEN estado:='PERDIDO'; motivo:='Incidencia aprobada de uniforme o indisciplina en el mes';
  ELSIF jornadas=0 OR evaluables=0 THEN estado:='SIN_DATOS'; motivo:='Importa y confirma el Excel con entradas y horarios evaluables de este mes';
  ELSIF incompletas>0 THEN estado:='REVISAR'; motivo:='Completa las marcaciones pendientes para evaluar el bono';
  ELSIF r.id IS NULL OR r.tipo_calculo<>'FIJO' OR r.monto IS NULL THEN estado:='SIN_TARIFA'; motivo:='No hay un importe fijo de puntualidad configurado para el colaborador';
  ELSIF monto=0 THEN estado:='NO_APLICA'; motivo:='El importe configurado del bono es S/ 0.00';
  ELSE estado:='CONSERVA'; importe:=monto; motivo:='Sin tardanzas mayores a 5 minutos ni incidencias aprobadas que retiren el bono'; END IF;
  -- Resumen mensual por persona. La tarifa se resuelve por fecha/asignacion,
  -- no con el cargo actual: conserva importes personalizados y su vigencia.
  WITH dias AS (
    SELECT j.*,
      public.f_private_asistencia_minutos_tardanza(j.entrada_programada,j.entrada_real,5) tarde,
      CASE WHEN j.salida_programada IS NULL OR j.salida_real IS NULL THEN 0
        ELSE GREATEST(FLOOR(EXTRACT(EPOCH FROM (j.salida_programada-j.salida_real))/60)::int,0) END anticipada,
      rx.monto tarifa,
      (ca.codigo<>'ASISTENTE_VIRTUAL_PAGOS'
        AND EXTRACT(isodow FROM j.fecha)::smallint=ANY(h.dias_semana)
        AND NOT(j.fecha=ANY(public.f_private_compensacion_calendario_asignacion(ax.id,j.fecha)))) penalizable
    FROM public.tb_asistencia_jornada j
    JOIN public.tb_compensacion_asignacion ax ON ax.id=j.id_asignacion
    JOIN public.tb_compensacion_cargo ca ON ca.id=ax.id_cargo
    CROSS JOIN LATERAL public.f_private_compensacion_jornada_fecha(ax.id_jornada,j.fecha) h
    LEFT JOIN LATERAL (
      SELECT rr.monto FROM public.f_private_compensacion_reglas_colaborador_fecha(ax.id_plan,j.fecha,p_id_colaborador) rr
      JOIN public.tb_compensacion_concepto co ON co.id=rr.id_concepto AND co.codigo='PENALIDAD_TARDANZA'
      JOIN public.tb_estado er ON er.id=rr.id_estado AND upper(er.nombre)='ACTIVO'
      WHERE rr.tipo_calculo='POR_MINUTO'
        AND (rr.id_cargo IS NULL OR rr.id_cargo=ax.id_cargo)
        AND (rr.id_sucursal IS NULL OR rr.id_sucursal=ax.id_sucursal)
      ORDER BY ((rr.id_cargo IS NOT NULL)::int+(rr.id_sucursal IS NOT NULL)::int) DESC,rr.prioridad DESC,rr.id DESC LIMIT 1
    ) rx ON true
    WHERE j.id_colaborador=p_id_colaborador AND j.fecha BETWEEN desde AND hasta
  )
  SELECT jsonb_build_object(
    'minutos_tarde',COALESCE(sum(tarde),0),
    'salidas_anticipadas',count(*) FILTER(WHERE anticipada>0),
    'minutos_salida_anticipada',COALESCE(sum(anticipada),0),
    'descuento_tardanzas',COALESCE(sum(ROUND(tarde*tarifa,2)) FILTER(WHERE penalizable),0),
    'descuento_salidas_anticipadas',COALESCE(sum(ROUND(anticipada*tarifa,2)) FILTER(WHERE penalizable),0),
    'descuentos_sin_tarifa',count(*) FILTER(WHERE penalizable AND (tarde>0 OR anticipada>0) AND tarifa IS NULL),
    'horarios',COALESCE(jsonb_agg(DISTINCT jsonb_build_object(
      'entrada',to_char(entrada_programada AT TIME ZONE 'America/Lima','HH24:MI'),
      'salida',to_char(salida_programada AT TIME ZONE 'America/Lima','HH24:MI')))
      FILTER(WHERE entrada_programada IS NOT NULL AND salida_programada IS NOT NULL),'[]'::jsonb))
  INTO seguimiento FROM dias;
  -- Mostrar el horario asignado aun cuando todavia no hay marcaciones.
  IF seguimiento->'horarios'='[]'::jsonb AND a.id IS NOT NULL THEN
    SELECT seguimiento||jsonb_build_object('horarios',jsonb_build_array(jsonb_build_object(
      'entrada',to_char(h.hora_entrada,'HH24:MI'),'salida',to_char(h.hora_salida,'HH24:MI'))))
      INTO seguimiento FROM public.f_private_compensacion_jornada_fecha(a.id_jornada,referencia) h;
  END IF;
  RETURN COALESCE(seguimiento,'{}'::jsonb)||jsonb_build_object('id_colaborador',p_id_colaborador,'periodo',desde,'estado',estado,'motivo',motivo,
    'tolerancia_minutos',5,'jornadas',jornadas,'tardanzas',tardanzas,'marcaciones_pendientes',incompletas,
    'incidencias',incidencias,'bono_referencia',monto,'importe',importe,'detalle_tardanzas',detalle,
    'id_jornada',primera,'id_asignacion',a.id,'id_regla',r.id,'id_concepto',r.id_concepto,
    'regla_snapshot',to_jsonb(r),'provisional',hasta >= (now() AT TIME ZONE 'America/Lima')::date);
END;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_puntualidad_mes(date,bigint) FROM PUBLIC,anon,authenticated;

-- GENERADOR DROP FUNCTION: FUNCIONES AFECTADAS
SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN (
  'f_private_asistencia_minutos_tardanza',
  'f_private_compensacion_puntualidad_mes',
  'f_private_asistencia_consolidar_carga',
  'f_get_tb_asistencia_panel'
)
ORDER BY n.nspname, p.proname;
