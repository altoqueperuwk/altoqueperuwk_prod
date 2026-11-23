CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_solicitud_resolver(p_id bigint, p_decision character varying, p_motivo_resolucion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
$function$
