BEGIN;
CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_regla(p_id bigint, p_id_concepto bigint DEFAULT NULL::bigint, p_id_cargo bigint DEFAULT NULL::bigint, p_limpiar_cargo boolean DEFAULT false, p_id_sucursal bigint DEFAULT NULL::bigint, p_limpiar_sucursal boolean DEFAULT false, p_tipo_calculo character varying DEFAULT NULL::character varying, p_monto numeric DEFAULT NULL::numeric, p_porcentaje numeric DEFAULT NULL::numeric, p_valor_minimo numeric DEFAULT NULL::numeric, p_valor_maximo numeric DEFAULT NULL::numeric, p_tope_importe numeric DEFAULT NULL::numeric, p_prioridad integer DEFAULT NULL::integer, p_configuracion jsonb DEFAULT NULL::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_actual public.tb_compensacion_regla%ROWTYPE;
BEGIN
  v_contexto := public.f_private_compensacion_contexto(
    'CONFIGURACION',
    'CONFIGURAR'
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT r.* INTO v_actual
  FROM public.tb_compensacion_regla r
  JOIN public.tb_compensacion_plan_version pv ON pv.id = r.id_plan_version
  WHERE r.id = p_id
    AND pv.estado_version = 'BORRADOR'
  FOR UPDATE OF r;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'La regla no existe o su version ya no es editable';
  END IF;

  IF p_id_concepto IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_compensacion_concepto WHERE id = p_id_concepto) THEN
    RAISE EXCEPTION 'El concepto seleccionado no existe';
  END IF;

  IF p_id_cargo IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_compensacion_cargo WHERE id = p_id_cargo) THEN
    RAISE EXCEPTION 'El cargo seleccionado no existe';
  END IF;

  IF p_id_sucursal IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  IF NULLIF(
       COALESCE(p_configuracion, v_actual.configuracion) ->> 'fuente_operacion',
       ''
     ) IS NOT NULL
     AND COALESCE(p_configuracion, v_actual.configuracion) ->> 'fuente_operacion' NOT IN (
       'OPERACION_PAGADA_GESTOR',
       'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'
     ) THEN
    RAISE EXCEPTION 'La fuente operativa de la regla no es valida';
  END IF;

  IF NULLIF(
       COALESCE(p_configuracion, v_actual.configuracion) ->> 'fuente_operacion',
       ''
     ) IS NOT NULL
     AND COALESCE(
       NULLIF(UPPER(TRIM(p_tipo_calculo)), ''),
       v_actual.tipo_calculo
     ) NOT IN ('FIJO', 'POR_UNIDAD', 'PORCENTAJE') THEN
    RAISE EXCEPTION 'Una regla operativa solo admite calculo FIJO, POR_UNIDAD o PORCENTAJE';
  END IF;

  IF NULLIF(
       COALESCE(p_configuracion, v_actual.configuracion) ->> 'fuente_operacion',
       ''
     ) IS NOT NULL
     AND NOT EXISTS (
       SELECT 1
       FROM public.tb_compensacion_concepto c
       WHERE c.id = COALESCE(p_id_concepto, v_actual.id_concepto)
         AND c.categoria IN ('BONO', 'COMISION')
         AND c.naturaleza = 'INGRESO'
     ) THEN
    RAISE EXCEPTION 'Una regla operativa requiere un concepto de bono o comision de ingreso';
  END IF;

  UPDATE public.tb_compensacion_regla
  SET id_concepto = COALESCE(p_id_concepto, id_concepto),
      id_cargo = CASE
        WHEN COALESCE(p_limpiar_cargo, false) THEN NULL
        ELSE COALESCE(p_id_cargo, id_cargo)
      END,
      id_sucursal = CASE
        WHEN COALESCE(p_limpiar_sucursal, false) THEN NULL
        ELSE COALESCE(p_id_sucursal, id_sucursal)
      END,
      tipo_calculo = COALESCE(
        NULLIF(UPPER(TRIM(p_tipo_calculo)), ''),
        tipo_calculo
      ),
      monto = CASE
        WHEN COALESCE(
          NULLIF(UPPER(TRIM(p_tipo_calculo)), ''),
          tipo_calculo
        ) IN ('PORCENTAJE', 'FORMULA') THEN NULL
        ELSE COALESCE(p_monto, monto)
      END,
      porcentaje = CASE
        WHEN COALESCE(
          NULLIF(UPPER(TRIM(p_tipo_calculo)), ''),
          tipo_calculo
        ) = 'PORCENTAJE' THEN COALESCE(p_porcentaje, porcentaje)
        ELSE NULL
      END,
      valor_minimo = COALESCE(p_valor_minimo, valor_minimo),
      valor_maximo = COALESCE(p_valor_maximo, valor_maximo),
      tope_importe = COALESCE(p_tope_importe, tope_importe),
      prioridad = COALESCE(p_prioridad, prioridad),
      configuracion = COALESCE(p_configuracion, configuracion),
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(r)
    FROM public.tb_compensacion_regla r
    WHERE r.id = p_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe una regla para esa version, concepto, cargo, sede y prioridad';
END;
$function$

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
    SELECT j.* INTO v_horario
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_jornada j ON j.id = a.id_jornada
    WHERE a.id = v_jornada.id_asignacion;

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
        salida_real = v_salida_real,
        minutos_tardanza = v_minutos_tardanza,
        minutos_extra = 0,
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

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_regla(p_id_plan_version bigint, p_id_concepto bigint, p_tipo_calculo character varying, p_id_cargo bigint DEFAULT NULL::bigint, p_id_sucursal bigint DEFAULT NULL::bigint, p_monto numeric DEFAULT NULL::numeric, p_porcentaje numeric DEFAULT NULL::numeric, p_valor_minimo numeric DEFAULT NULL::numeric, p_valor_maximo numeric DEFAULT NULL::numeric, p_tope_importe numeric DEFAULT NULL::numeric, p_prioridad integer DEFAULT 0, p_configuracion jsonb DEFAULT '{}'::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_plan_version
    WHERE id = p_id_plan_version
      AND estado_version = 'BORRADOR'
  ) THEN
    RAISE EXCEPTION 'Las reglas solo se pueden agregar a versiones en borrador';
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_concepto WHERE id = p_id_concepto
  ) THEN
    RAISE EXCEPTION 'El concepto seleccionado no existe';
  END IF;

  IF p_id_cargo IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_compensacion_cargo WHERE id = p_id_cargo) THEN
    RAISE EXCEPTION 'El cargo seleccionado no existe';
  END IF;

  IF p_id_sucursal IS NOT NULL
     AND NOT EXISTS (SELECT 1 FROM public.tb_sucursal WHERE id = p_id_sucursal) THEN
    RAISE EXCEPTION 'La sucursal seleccionada no existe';
  END IF;

  IF NULLIF(p_configuracion ->> 'fuente_operacion', '') IS NOT NULL
     AND p_configuracion ->> 'fuente_operacion' NOT IN (
       'OPERACION_PAGADA_GESTOR',
       'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'
     ) THEN
    RAISE EXCEPTION 'La fuente operativa de la regla no es valida';
  END IF;

  IF NULLIF(p_configuracion ->> 'fuente_operacion', '') IS NOT NULL
     AND UPPER(TRIM(p_tipo_calculo)) NOT IN ('FIJO', 'POR_UNIDAD', 'PORCENTAJE') THEN
    RAISE EXCEPTION 'Una regla operativa solo admite calculo FIJO, POR_UNIDAD o PORCENTAJE';
  END IF;

  IF NULLIF(p_configuracion ->> 'fuente_operacion', '') IS NOT NULL
     AND NOT EXISTS (
       SELECT 1
       FROM public.tb_compensacion_concepto c
       WHERE c.id = p_id_concepto
         AND c.categoria IN ('BONO', 'COMISION')
         AND c.naturaleza = 'INGRESO'
     ) THEN
    RAISE EXCEPTION 'Una regla operativa requiere un concepto de bono o comision de ingreso';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' ORDER BY id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar la regla';
  END IF;

  INSERT INTO public.tb_compensacion_regla (
    id_plan_version,
    id_concepto,
    id_cargo,
    id_sucursal,
    tipo_calculo,
    monto,
    porcentaje,
    valor_minimo,
    valor_maximo,
    tope_importe,
    prioridad,
    configuracion,
    id_estado,
    id_usuario
  ) VALUES (
    p_id_plan_version,
    p_id_concepto,
    p_id_cargo,
    p_id_sucursal,
    UPPER(TRIM(p_tipo_calculo)),
    p_monto,
    p_porcentaje,
    p_valor_minimo,
    p_valor_maximo,
    p_tope_importe,
    COALESCE(p_prioridad, 0),
    COALESCE(p_configuracion, '{}'::jsonb),
    v_id_estado,
    v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(r)
    FROM public.tb_compensacion_regla r
    WHERE r.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Ya existe una regla para esa version, concepto, cargo, sede y prioridad';
END;
$function$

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
      d.fecha
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_jornada j ON j.id = a.id_jornada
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
      id_usuario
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
      0,
      v_minutos_trabajados,
      v_estado_dia,
      'HUELLERO',
      1,
      v_observacion,
      p_id_usuario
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
    'minutos_extra_calculados', false,
    'observacion', 'Los minutos extra permanecen en cero hasta aprobar su regla funcional'
  );
END;
$function$

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_simular(p_id_periodo bigint, p_id_colaborador bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
WITH periodo AS (
  SELECT *
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo
), colaborador AS (
  SELECT *
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id_colaborador
), tramos_base AS (
  SELECT
    a.id AS id_asignacion,
    a.id_cargo,
    a.id_sucursal,
    a.id_jornada,
    a.id_plan,
    pv.id AS id_plan_version,
    GREATEST(a.fecha_inicio, pv.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso) AS fecha_inicio,
    LEAST(
      COALESCE(a.fecha_fin, pe.fecha_fin),
      COALESCE(pv.fecha_fin, pe.fecha_fin),
      pe.fecha_fin,
      COALESCE(c.fecha_cese, pe.fecha_fin)
    ) AS fecha_fin,
    ca.codigo AS cargo_codigo,
    ca.nombre AS cargo_nombre,
    s.nombre AS sucursal_nombre,
    j.codigo AS jornada_codigo,
    j.nombre AS jornada_nombre,
    j.dias_semana AS jornada_dias_semana,
    pl.codigo AS plan_codigo,
    pl.nombre AS plan_nombre,
    pv.numero_version
  FROM periodo pe
  JOIN colaborador c ON true
  JOIN public.tb_compensacion_asignacion a
    ON a.id_colaborador = c.id
   AND a.fecha_inicio <= pe.fecha_fin
   AND (a.fecha_fin IS NULL OR a.fecha_fin >= pe.fecha_inicio)
  JOIN public.tb_compensacion_plan_version pv
    ON pv.id_plan = a.id_plan
   AND pv.estado_version = 'PUBLICADA'
   AND pv.fecha_inicio <= pe.fecha_fin
   AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= pe.fecha_inicio)
  JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
  JOIN public.tb_sucursal s ON s.id = a.id_sucursal
  JOIN public.tb_compensacion_jornada j ON j.id = a.id_jornada
  JOIN public.tb_compensacion_plan pl ON pl.id = a.id_plan
), tramos AS (
  SELECT
    tb.*,
    (tb.fecha_fin - tb.fecha_inicio + 1)::integer AS dias_calendario,
    public.f_private_compensacion_dias_laborables(
      pe.fecha_inicio, pe.fecha_fin, tb.jornada_dias_semana
    ) AS dias_laborables_periodo,
    public.f_private_compensacion_dias_laborables(
      tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana
    ) AS dias_laborables_tramo,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_laborables(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana
      )::numeric
    ELSE (
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(tb.jornada_dias_semana)
        AND aj.estado_dia IN ('COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA')
    ) END AS dias_pagables_laborables,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_laborables(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana
      )::numeric
    ELSE COALESCE((
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND aj.estado_dia IN (
          'COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA'
        )
    ), 0) END AS dias_pagables
  FROM tramos_base tb
  CROSS JOIN periodo pe
  WHERE tb.fecha_fin >= tb.fecha_inicio
), reglas_sueldo AS (
  SELECT
    t.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.configuracion AS regla_configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM tramos t
  LEFT JOIN LATERAL (
    SELECT regla.*
    FROM public.tb_compensacion_regla regla
    JOIN public.tb_compensacion_concepto concepto
      ON concepto.id = regla.id_concepto
    JOIN public.tb_estado es ON es.id = regla.id_estado
    WHERE regla.id_plan_version = t.id_plan_version
      AND concepto.categoria = 'SUELDO'
      AND (regla.id_cargo IS NULL OR regla.id_cargo = t.id_cargo)
      AND (regla.id_sucursal IS NULL OR regla.id_sucursal = t.id_sucursal)
      AND UPPER(es.nombre) = 'ACTIVO'
    ORDER BY
      ((regla.id_cargo IS NOT NULL)::integer +
       (regla.id_sucursal IS NOT NULL)::integer) DESC,
      regla.prioridad DESC,
      regla.id DESC
    LIMIT 1
  ) r ON true
  LEFT JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
), detalle_sueldo AS (
  SELECT jsonb_build_object(
    'id_asignacion', rs.id_asignacion,
    'id_plan_version', rs.id_plan_version,
    'fecha_inicio_tramo', rs.fecha_inicio,
    'fecha_fin_tramo', rs.fecha_fin,
    'id_concepto', rs.id_concepto,
    'id_regla', rs.id_regla,
    'tipo_origen', 'ASIGNACION',
    'clave_origen', 'SUELDO:' || rs.id_asignacion || ':' || rs.id_plan_version || ':' || rs.fecha_inicio,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', rs.concepto_codigo,
    'concepto_nombre', rs.concepto_nombre,
    'categoria', rs.categoria,
    'naturaleza', rs.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', rs.tipo_calculo,
      'monto', rs.monto,
      'configuracion', rs.regla_configuracion,
      'id_plan_version', rs.id_plan_version
    ),
    'formula_snapshot', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN 'monto * dias_pagables'
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN 'monto / dias_laborables_periodo * dias_pagables_laborables'
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN 'monto / divisor_dias * dias_pagables'
      ELSE 'monto * dias_calendario_tramo / dias_calendario_periodo'
    END,
    'base_calculo', rs.monto,
    'cantidad', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.dias_pagables
      ELSE rs.dias_calendario
    END,
    'tarifa', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0)
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0)
      ELSE rs.monto / EXTRACT(day FROM pe.fecha_fin)::numeric
    END,
    'importe', ROUND(CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto * rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0) * rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0) * rs.dias_pagables
      ELSE rs.monto * rs.dias_calendario / EXTRACT(day FROM pe.fecha_fin)::numeric
    END, 2),
    'datos_origen', jsonb_build_object(
      'dias_calendario', rs.dias_calendario,
      'dias_pagables', rs.dias_pagables,
      'dias_laborables_periodo', rs.dias_laborables_periodo,
      'dias_laborables_tramo', rs.dias_laborables_tramo,
      'dias_pagables_laborables', rs.dias_pagables_laborables,
      'requiere_huellero', rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS',
      'cargo', rs.cargo_nombre,
      'sucursal', rs.sucursal_nombre,
      'plan', rs.plan_nombre
    )
  ) AS linea
  FROM reglas_sueldo rs
  CROSS JOIN periodo pe
  WHERE rs.id_regla IS NOT NULL
    AND rs.tipo_calculo IN ('FIJO', 'POR_DIA')
    AND COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
), reglas_asistencia AS (
  SELECT DISTINCT ON (aj.id, co.id)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    aj.id AS id_jornada_asistencia,
    aj.fecha,
    aj.minutos_tardanza,
    aj.minutos_extra,
    aj.estado_dia,
    r.id,
    r.id_concepto,
    r.id_cargo,
    r.id_sucursal,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.valor_minimo,
    r.valor_maximo,
    r.tope_importe,
    r.prioridad,
    r.configuracion,
    r.id_estado,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza,
    CASE r.configuracion ->> 'fuente_asistencia'
      WHEN 'MINUTOS_TARDANZA' THEN aj.minutos_tardanza::numeric
      WHEN 'MINUTOS_EXTRA' THEN aj.minutos_extra::numeric
      ELSE 0::numeric
    END AS cantidad_origen
  FROM tramos t
  JOIN public.tb_asistencia_jornada aj
    ON aj.id_asignacion = t.id_asignacion
   AND aj.id_colaborador = p_id_colaborador
   AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  JOIN public.tb_compensacion_regla r ON r.id_plan_version = t.id_plan_version
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE r.configuracion ->> 'fuente_asistencia' IN (
      'MINUTOS_TARDANZA', 'MINUTOS_EXTRA'
    )
    AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
    AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
    AND UPPER(es.nombre) = 'ACTIVO'
    AND t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
  ORDER BY aj.id, co.id,
    ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC, r.id DESC
), detalle_asistencia AS (
  SELECT jsonb_build_object(
    'id_asignacion', ra.id_asignacion,
    'id_plan_version', ra.id_plan_version,
    'fecha_inicio_tramo', ra.fecha_inicio,
    'fecha_fin_tramo', ra.fecha_fin,
    'id_concepto', ra.id_concepto,
    'id_regla', ra.id,
    'tipo_origen', 'ASISTENCIA',
    'clave_origen', 'ASISTENCIA:' || ra.id_jornada_asistencia || ':' || ra.id_concepto,
    'id_evento', NULL,
    'id_jornada', ra.id_jornada_asistencia,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', ra.concepto_codigo,
    'concepto_nombre', ra.concepto_nombre,
    'categoria', ra.categoria,
    'naturaleza', ra.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ra.tipo_calculo,
      'monto', ra.monto,
      'configuracion', ra.configuracion
    ),
    'formula_snapshot', 'monto * cantidad_asistencia',
    'base_calculo', ra.cantidad_origen,
    'cantidad', ra.cantidad_origen,
    'tarifa', ra.monto,
    'importe', ROUND(CASE
      WHEN ra.tipo_calculo = 'FIJO' THEN ra.monto
      ELSE ra.monto * ra.cantidad_origen
    END, 2),
    'datos_origen', jsonb_build_object(
      'fecha', ra.fecha,
      'estado_dia', ra.estado_dia,
      'minutos_tardanza', ra.minutos_tardanza,
      'minutos_extra', ra.minutos_extra
    )
  ) AS linea
  FROM reglas_asistencia ra
  WHERE ra.cantidad_origen > 0
    AND ra.tipo_calculo IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')
), operaciones_pagadas AS (
  SELECT
    op.*,
    COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
      AS fecha_atribucion,
    GREATEST(COALESCE(op.monto_deposito_cliente, 0), 0)::numeric
      AS base_operacion
  FROM periodo pe
  JOIN public.tb_operacion_proceso op
    ON UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
   AND (
     COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
     AT TIME ZONE pe.zona_horaria
   )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
  WHERE NOT EXISTS (
    SELECT 1
    FROM public.tb_operacion_proceso_eliminada oe
    WHERE oe.id_operacion_proceso = op.id
  )
), fuentes_operacion AS (
  SELECT
    op.id AS id_operacion,
    op.fecha_atribucion,
    op.base_operacion,
    op.codigo_operacion_deposito_cliente,
    op.id_cliente,
    op.dni_cliente,
    op.nombre_cliente,
    op.tipo_servicio,
    'OPERACION_PAGADA_GESTOR'::text AS fuente_operacion
  FROM operaciones_pagadas op
  JOIN colaborador c
    ON COALESCE(op.id_usuario_gestor, op.id_usuario) = c.id_usuario

  UNION ALL

  SELECT
    primera.id AS id_operacion,
    primera.fecha_atribucion,
    GREATEST(COALESCE(primera.monto_deposito_cliente, 0), 0)::numeric,
    primera.codigo_operacion_deposito_cliente,
    primera.id_cliente,
    primera.dni_cliente,
    primera.nombre_cliente,
    primera.tipo_servicio,
    'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'::text
  FROM periodo pe
  JOIN colaborador c ON c.id_usuario IS NOT NULL
  JOIN public.tb_cliente cli ON cli.id_usuario = c.id_usuario
  JOIN LATERAL (
    SELECT
      op.*,
      COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
        AS fecha_atribucion
    FROM public.tb_operacion_proceso op
    WHERE op.id_cliente = cli.id
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_proceso_eliminada oe
        WHERE oe.id_operacion_proceso = op.id
      )
      AND COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
        >= cli.fecha_registro
      AND COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
        <= cli.fecha_registro + INTERVAL '7 days'
    ORDER BY
      COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro),
      op.id
    LIMIT 1
  ) primera ON true
  WHERE (
    primera.fecha_atribucion AT TIME ZONE pe.zona_horaria
  )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
), reglas_operacion AS (
  SELECT DISTINCT ON (fo.id_operacion, r.id_concepto)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    fo.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.tope_importe,
    r.configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM fuentes_operacion fo
  JOIN tramos t
    ON (fo.fecha_atribucion AT TIME ZONE (
      SELECT zona_horaria FROM periodo LIMIT 1
    ))::date BETWEEN t.fecha_inicio AND t.fecha_fin
  JOIN public.tb_compensacion_regla r
    ON r.id_plan_version = t.id_plan_version
   AND r.configuracion ->> 'fuente_operacion' = fo.fuente_operacion
   AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
   AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE UPPER(BTRIM(es.nombre)) = 'ACTIVO'
    AND co.naturaleza = 'INGRESO'
    AND co.categoria IN ('BONO', 'COMISION')
    AND r.tipo_calculo IN ('FIJO', 'POR_UNIDAD', 'PORCENTAJE')
    AND (r.valor_minimo IS NULL OR fo.base_operacion >= r.valor_minimo)
    AND (r.valor_maximo IS NULL OR fo.base_operacion <= r.valor_maximo)
  ORDER BY
    fo.id_operacion,
    r.id_concepto,
    ((r.id_cargo IS NOT NULL)::integer +
     (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC,
    r.id DESC
), detalle_operaciones AS (
  SELECT jsonb_build_object(
    'id_asignacion', ro.id_asignacion,
    'id_plan_version', ro.id_plan_version,
    'fecha_inicio_tramo', ro.fecha_inicio,
    'fecha_fin_tramo', ro.fecha_fin,
    'id_concepto', ro.id_concepto,
    'id_regla', ro.id_regla,
    'tipo_origen', 'OPERACION',
    'clave_origen', 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', ro.id_operacion,
    'id_excepcion', NULL,
    'concepto_codigo', ro.concepto_codigo,
    'concepto_nombre', ro.concepto_nombre,
    'categoria', ro.categoria,
    'naturaleza', ro.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ro.tipo_calculo,
      'monto', ro.monto,
      'porcentaje', ro.porcentaje,
      'tope_importe', ro.tope_importe,
      'configuracion', ro.configuracion
    ),
    'formula_snapshot', CASE ro.tipo_calculo
      WHEN 'PORCENTAJE' THEN 'monto_deposito_cliente * porcentaje / 100'
      ELSE 'monto fijo por operacion elegible'
    END,
    'base_calculo', ro.base_operacion,
    'cantidad', 1,
    'tarifa', CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE' THEN ro.porcentaje
      ELSE ro.monto
    END,
    'importe', ROUND(LEAST(
      calculo.importe_calculado,
      COALESCE(ro.tope_importe, calculo.importe_calculado)
    ), 2),
    'datos_origen', jsonb_build_object(
      'fuente_operacion', ro.fuente_operacion,
      'fecha_atribucion', ro.fecha_atribucion,
      'codigo_operacion', ro.codigo_operacion_deposito_cliente,
      'id_cliente', ro.id_cliente,
      'dni_cliente', ro.dni_cliente,
      'nombre_cliente', ro.nombre_cliente,
      'tipo_servicio', ro.tipo_servicio,
      'monto_deposito_cliente', ro.base_operacion
    )
  ) AS linea
  FROM reglas_operacion ro
  CROSS JOIN LATERAL (
    SELECT CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE'
        THEN ro.base_operacion * COALESCE(ro.porcentaje, 0) / 100
      ELSE COALESCE(ro.monto, 0)
    END AS importe_calculado
  ) calculo
  WHERE calculo.importe_calculado > 0
), detalle_eventos AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL,
    'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL,
    'fecha_fin_tramo', NULL,
    'id_concepto', co.id,
    'id_regla', ev.id_regla_aplicada,
    'tipo_origen', 'EVENTO',
    'clave_origen', 'EVENTO:' || ev.id,
    'id_evento', ev.id,
    'id_jornada', NULL,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', co.codigo,
    'concepto_nombre', co.nombre,
    'categoria', co.categoria,
    'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'importe aprobado del evento',
    'base_calculo', COALESCE(ev.base_calculo, 0),
    'cantidad', COALESCE(ev.cantidad, 1),
    'tarifa', COALESCE(ev.tarifa_aplicada, ev.importe_aprobado, 0),
    'importe', ev.importe_aprobado,
    'datos_origen', jsonb_build_object(
      'tipo_evento', te.codigo,
      'categoria_evento', te.categoria,
      'fecha_evento', ev.fecha_evento,
      'evidencia', ev.evidencia
    )
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co ON co.id = te.id_concepto
  WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')
), detalle_incidencia_descuento AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_DESCUENTO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'descuento aprobado de incidencia',
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', ev.importe_aprobado, 'importe', ev.importe_aprobado,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_responsable = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
), detalle_incidencia_bono AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_BONO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'bono aprobado al reportante',
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'importe', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND COALESCE(
      NULLIF(ev.criterios_validacion_snapshot ->> 'importe_bono_reportante', '')::numeric,
      0
    ) > 0
), detalle_ajustes AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', aj.id_concepto, 'id_regla', NULL,
    'tipo_origen', 'AJUSTE', 'clave_origen', 'AJUSTE:' || aj.id,
    'id_evento', NULL, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', aj.naturaleza,
    'regla_snapshot', '{}'::jsonb, 'formula_snapshot', 'ajuste aprobado',
    'base_calculo', aj.monto, 'cantidad', 1, 'tarifa', aj.monto, 'importe', aj.monto,
    'datos_origen', jsonb_build_object('motivo', aj.motivo, 'evidencia', aj.evidencia)
  ) AS linea
  FROM public.tb_compensacion_ajuste aj
  JOIN public.tb_compensacion_concepto co ON co.id = aj.id_concepto
  WHERE aj.id_periodo_destino = p_id_periodo
    AND aj.id_colaborador = p_id_colaborador
    AND aj.estado_ajuste = 'APROBADO'
), detalles AS (
  SELECT linea FROM detalle_sueldo
  UNION ALL SELECT linea FROM detalle_asistencia
  UNION ALL SELECT linea FROM detalle_operaciones
  UNION ALL SELECT linea FROM detalle_eventos
  UNION ALL SELECT linea FROM detalle_incidencia_descuento
  UNION ALL SELECT linea FROM detalle_incidencia_bono
  UNION ALL SELECT linea FROM detalle_ajustes
), bloqueos AS (
  SELECT jsonb_build_object(
    'codigo', 'SIN_ASIGNACION',
    'mensaje', 'El colaborador no tiene tramos de asignacion con matriz publicada'
  ) AS bloqueo
  WHERE NOT EXISTS (SELECT 1 FROM tramos)

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'SIN_REGLA_SUELDO',
    'mensaje', 'Un tramo no tiene regla de sueldo FIJO o POR_DIA',
    'id_asignacion', id_asignacion,
    'id_plan_version', id_plan_version
  )
  FROM reglas_sueldo
  WHERE id_regla IS NULL
     OR tipo_calculo NOT IN ('FIJO', 'POR_DIA')
     OR COALESCE(
       regla_configuracion ->> 'metodo_prorrateo',
       'DIAS_CALENDARIO'
     ) NOT IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
     OR (
       regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
       AND (tipo_calculo <> 'FIJO' OR dias_laborables_periodo <= 0)
     )
     OR (
       COALESCE(
         regla_configuracion ->> 'metodo_prorrateo',
         'DIAS_CALENDARIO'
       ) = 'DIAS_PAGABLES'
       AND regla_configuracion ? 'divisor_dias'
       AND (
         regla_configuracion ->> 'divisor_dias' !~ '^[0-9]+([.][0-9]+)?$'
         OR CASE
           WHEN regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
             THEN (regla_configuracion ->> 'divisor_dias')::numeric <= 0
           ELSE true
         END
       )
     )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_INCOMPLETA',
    'mensaje', 'Faltan jornadas consolidadas para un tramo con prorrateo por asistencia',
    'id_asignacion', rs.id_asignacion,
    'jornadas_esperadas', esperado.jornadas_esperadas,
    'jornadas_registradas', esperado.jornadas_registradas
  )
  FROM reglas_sueldo rs
  JOIN LATERAL (
    SELECT
      (
        SELECT COUNT(*)
        FROM generate_series(rs.fecha_inicio, rs.fecha_fin, INTERVAL '1 day') gs
        JOIN public.tb_compensacion_jornada jo ON jo.id = rs.id_jornada
        WHERE EXTRACT(isodow FROM gs)::smallint = ANY(jo.dias_semana)
      ) AS jornadas_esperadas,
      (
        SELECT COUNT(*)
        FROM public.tb_asistencia_jornada aj
        WHERE aj.id_asignacion = rs.id_asignacion
          AND aj.id_colaborador = p_id_colaborador
          AND aj.fecha BETWEEN rs.fecha_inicio AND rs.fecha_fin
          AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(rs.jornada_dias_semana)
      ) AS jornadas_registradas
  ) esperado ON true
  WHERE COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_PAGABLES', 'DIAS_LABORABLES')
    AND rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND esperado.jornadas_registradas < esperado.jornadas_esperadas

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'REGLA_ASISTENCIA_NO_SOPORTADA',
    'mensaje', 'Una regla automatica de asistencia usa un tipo de calculo no soportado',
    'id_regla', id,
    'tipo_calculo', tipo_calculo
  )
  FROM reglas_asistencia
  WHERE tipo_calculo NOT IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_PENDIENTE',
    'mensaje', 'Existen solicitudes de asistencia pendientes'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    JOIN periodo pe ON true
    WHERE so.id_colaborador = p_id_colaborador
      AND so.estado_solicitud = 'PENDIENTE'
      AND aj.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
  )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EVENTO_PENDIENTE',
    'mensaje', 'Existen eventos monetarios pendientes de decision'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    JOIN periodo pe ON true
    WHERE ev.periodo_imputacion = pe.periodo
      AND ev.estado_evento IN ('BORRADOR', 'PENDIENTE')
      AND p_id_colaborador IN (
        ev.id_colaborador_beneficiario,
        ev.id_colaborador_responsable
      )
      AND (
        te.id_concepto IS NOT NULL
        OR te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
      )
  )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EXCEPCION_NO_IMPLEMENTADA',
    'mensaje', 'Existe una excepcion aprobada que requiere definir modo ADICION o REEMPLAZO',
    'id_excepcion', ex.id
  )
  FROM public.tb_compensacion_excepcion ex
  JOIN periodo pe ON true
  WHERE ex.id_colaborador = p_id_colaborador
    AND ex.estado_aprobacion = 'APROBADA'
    AND ex.fecha_inicio <= pe.fecha_fin
    AND (ex.fecha_fin IS NULL OR ex.fecha_fin >= pe.fecha_inicio)
), totales AS (
  SELECT
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'SUELDO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_sueldo,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'BONO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_bonos,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'COMISION' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_comisiones,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'naturaleza' = 'DESCUENTO'
    ), 0) AS total_descuentos
  FROM detalles
)
SELECT jsonb_build_object(
  'periodo', (SELECT to_jsonb(pe) FROM periodo pe),
  'colaborador', (SELECT jsonb_build_object(
    'id', c.id,
    'tipo_documento', c.tipo_documento,
    'numero_documento', c.numero_documento,
    'nombre_completo', c.nombre_completo
  ) FROM colaborador c),
  'tramos', COALESCE((SELECT jsonb_agg(jsonb_build_object(
    'id_asignacion', t.id_asignacion,
    'id_plan_version', t.id_plan_version,
    'fecha_inicio', t.fecha_inicio,
    'fecha_fin', t.fecha_fin,
    'dias_calendario', t.dias_calendario,
    'dias_pagables', t.dias_pagables,
    'dias_laborables_periodo', t.dias_laborables_periodo,
    'dias_laborables_tramo', t.dias_laborables_tramo,
    'dias_pagables_laborables', t.dias_pagables_laborables,
    'asignacion_snapshot', jsonb_build_object(
      'id_cargo', t.id_cargo, 'cargo_codigo', t.cargo_codigo, 'cargo_nombre', t.cargo_nombre,
      'id_sucursal', t.id_sucursal, 'sucursal_nombre', t.sucursal_nombre,
      'id_jornada', t.id_jornada, 'jornada_codigo', t.jornada_codigo,
      'jornada_nombre', t.jornada_nombre, 'id_plan', t.id_plan,
      'plan_codigo', t.plan_codigo, 'plan_nombre', t.plan_nombre,
      'numero_version', t.numero_version
    )
  ) ORDER BY t.fecha_inicio, t.id_asignacion) FROM tramos t), '[]'::jsonb),
  'detalles', COALESCE((SELECT jsonb_agg(linea ORDER BY linea ->> 'clave_origen') FROM detalles), '[]'::jsonb),
  'bloqueos', COALESCE((SELECT jsonb_agg(bloqueo) FROM bloqueos), '[]'::jsonb),
  'puede_calcular', NOT EXISTS (SELECT 1 FROM bloqueos),
  'total_sueldo', ROUND(t.total_sueldo, 2),
  'total_bonos', ROUND(t.total_bonos, 2),
  'total_comisiones', ROUND(t.total_comisiones, 2),
  'total_descuentos', ROUND(t.total_descuentos, 2),
  'total_pagar', ROUND(
    t.total_sueldo + t.total_bonos + t.total_comisiones - t.total_descuentos,
    2
  )
)
FROM totales t;
$function$

DELETE FROM public.tb_compensacion_regla WHERE id IN (103,104,105,106,107,108,109) AND configuracion ->> 'fuente' = 'INFERENCIA_BETA_B03';
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=1;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=2;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasa_cliente_requerida":1}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=3;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasas_admitidas":[1,2],"estrellas_maximas":5,"estrellas_minimas":4,"fuente_documental":"ESQUEMA_12_MD","incluye_pago_deuda":true,"excluye_comunidades":true,"excluye_tasa_preferencial":true}'::jsonb,fecha_actualizacion='2026-09-22T02:40:37.862Z'::timestamptz WHERE id=4;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente_operacion":"CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=5;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"META_SEDE","umbral_porcentaje":80}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=6;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=7;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=8;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL","fuente_documental":"ESQUEMA_12_MD","requiere_sin_indisciplina":true,"requiere_bono_puntualidad_vigente":true}'::jsonb,fecha_actualizacion='2026-09-22T02:40:37.862Z'::timestamptz WHERE id=9;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL","fuente_documental":"ESQUEMA_12_MD","requiere_sin_indisciplina":true,"requiere_bono_puntualidad_vigente":true}'::jsonb,fecha_actualizacion='2026-09-22T02:40:37.862Z'::timestamptz WHERE id=10;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente_asistencia":"MINUTOS_TARDANZA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=11;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=12;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_PDF","inferencia_beta":"B02_DIAS_LABORABLES","metodo_prorrateo":"DIAS_LABORABLES"}'::jsonb,fecha_actualizacion='2026-10-03T13:36:55.901Z'::timestamptz WHERE id=13;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=14;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasa_cliente_requerida":1}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=15;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=16;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=17;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasas_admitidas":[1,2],"estrellas_maximas":5,"estrellas_minimas":4,"fuente_documental":"ESQUEMA_12_MD","incluye_pago_deuda":true,"excluye_comunidades":true,"excluye_tasa_preferencial":true}'::jsonb,fecha_actualizacion='2026-09-22T02:40:37.862Z'::timestamptz WHERE id=18;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente_operacion":"CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=19;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","unidad":"SUBORDINADO_PUNTUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=20;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=21;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_PDF","adicional_independiente":true,"acumulado_maximo_con_meta":400}'::jsonb,fecha_actualizacion='2026-09-22T02:20:51.704Z'::timestamptz WHERE id=22;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_PDF","cuotas_calidad":{"lince":{"mensajes":300,"respuestas":150},"norte_sur":{"mensajes":350,"respuestas":175},"margen_faltante_diario_maximo":15,"margen_faltante_diario_minimo":10,"anula_bono_si_chat_filtrado_descuidado":true},"umbral_porcentaje":100}'::jsonb,fecha_actualizacion='2026-09-22T02:20:51.704Z'::timestamptz WHERE id=23;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente_asistencia":"MINUTOS_TARDANZA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=24;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=25;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_PDF","inferencia_beta":"B02_DIAS_LABORABLES","metodo_prorrateo":"DIAS_LABORABLES"}'::jsonb,fecha_actualizacion='2026-10-03T13:36:55.901Z'::timestamptz WHERE id=26;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasa_cliente_requerida":1}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=27;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=28;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=29;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=30;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente_asistencia":"MINUTOS_TARDANZA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=31;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=32;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_PDF","inferencia_beta":"B02_DIAS_LABORABLES","metodo_prorrateo":"DIAS_LABORABLES"}'::jsonb,fecha_actualizacion='2026-10-03T13:36:55.901Z'::timestamptz WHERE id=33;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=34;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente_asistencia":"MINUTOS_TARDANZA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=35;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=36;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_PDF","inferencia_beta":"B02_DIAS_LABORABLES","metodo_prorrateo":"DIAS_LABORABLES"}'::jsonb,fecha_actualizacion='2026-10-03T13:36:55.901Z'::timestamptz WHERE id=37;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=38;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente_asistencia":"MINUTOS_TARDANZA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=39;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=40;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_PDF","inferencia_beta":"B02_DIAS_LABORABLES","metodo_prorrateo":"DIAS_LABORABLES"}'::jsonb,fecha_actualizacion='2026-10-03T13:36:55.901Z'::timestamptz WHERE id=41;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=42;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente_asistencia":"MINUTOS_TARDANZA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=43;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=44;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_PDF","inferencia_beta":"B02_DIAS_LABORABLES","metodo_prorrateo":"DIAS_LABORABLES"}'::jsonb,fecha_actualizacion='2026-10-03T13:36:55.901Z'::timestamptz WHERE id=45;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=46;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_MD","metodo_prorrateo":"DIAS_CALENDARIO"}'::jsonb,fecha_actualizacion='2026-09-22T02:40:37.862Z'::timestamptz WHERE id=48;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=49;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasa_cliente_requerida":1}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=50;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","fuente_documental":"ESQUEMA_12_MD","minutos_sin_respuesta":20,"descontar_al_responsable":true}'::jsonb,fecha_actualizacion='2026-09-22T02:40:37.862Z'::timestamptz WHERE id=51;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","inactividad_dias_minimos":60}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=52;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=53;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","vistas_minimas":10000,"reacciones_minimas":500,"comentarios_minimos":5}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=54;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA_MENSUAL"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=55;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"ESQUEMA_12_PDF","inferencia_beta":"B02_DIAS_LABORABLES","metodo_prorrateo":"DIAS_LABORABLES"}'::jsonb,fecha_actualizacion='2026-10-03T13:36:55.901Z'::timestamptz WHERE id=56;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=57;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=58;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=59;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=60;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=61;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=62;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=63;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=64;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=65;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=66;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=67;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=68;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=69;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=70;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=71;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=72;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasa_cliente_requerida":1}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=73;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasa_cliente_requerida":1}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=74;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasa_cliente_requerida":1}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=75;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","tasa_cliente_requerida":1}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=76;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=77;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=78;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=79;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=80;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA"}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=81;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=86;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=87;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb,fecha_actualizacion='2026-09-22T01:55:37.681Z'::timestamptz WHERE id=88;
DELETE FROM public.tb_compensacion_concepto WHERE codigo='BONO_HORAS_EXTRA' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_regla WHERE id_concepto=tb_compensacion_concepto.id);
DROP FUNCTION IF EXISTS public.f_private_compensacion_validar_configuracion_asistencia(p_configuracion jsonb);
DROP FUNCTION IF EXISTS public.f_private_compensacion_importe_extra(p_minutos integer, p_valor_minuto numeric, p_configuracion jsonb);
DROP FUNCTION IF EXISTS public.f_private_compensacion_fechas_no_laborables(p_configuracion jsonb);
DROP FUNCTION IF EXISTS public.f_private_compensacion_dias_programados(p_inicio date, p_fin date, p_dias smallint[], p_excluidos date[]);
DROP FUNCTION IF EXISTS public.f_private_compensacion_calendario_asignacion(p_id_asignacion bigint, p_fecha date);
DROP FUNCTION IF EXISTS public.f_private_asistencia_minutos_extra(p_salida_programada timestamp with time zone, p_entrada_real timestamp with time zone, p_salida_real timestamp with time zone, p_estado_dia character varying);
COMMIT;
