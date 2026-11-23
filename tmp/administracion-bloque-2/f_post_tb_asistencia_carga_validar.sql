CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_carga_validar(p_id_carga bigint, p_filas jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
$function$
