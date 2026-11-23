CREATE OR REPLACE FUNCTION public.f_private_asistencia_consolidar_carga(p_id_carga bigint, p_id_usuario bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
$function$
