CREATE OR REPLACE FUNCTION public.f_post_tb_asistencia_solicitud(p_id_jornada bigint, p_valores_solicitados jsonb, p_motivo text, p_evidencia jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_jornada public.tb_asistencia_jornada%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_valores_actuales jsonb;
  v_id bigint;
BEGIN
  SELECT * INTO v_jornada
  FROM public.tb_asistencia_jornada
  WHERE id = p_id_jornada
  FOR UPDATE;

  IF v_jornada.id IS NULL THEN
    RAISE EXCEPTION 'La jornada de asistencia no existe';
  END IF;

  v_contexto := public.f_private_asistencia_validar_colaborador(
    v_jornada.id_colaborador,
    'REGISTRAR',
    v_jornada.fecha
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF p_valores_solicitados IS NULL
     OR jsonb_typeof(p_valores_solicitados) <> 'object'
     OR p_valores_solicitados = '{}'::jsonb THEN
    RAISE EXCEPTION 'Debe indicar al menos un valor solicitado';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM jsonb_object_keys(p_valores_solicitados) AS claves(clave)
    WHERE clave NOT IN (
      'entrada_real', 'salida_real', 'estado_dia', 'observacion',
      'ingreso_justificado', 'salida_justificada', 'dia_justificado'
    )
  ) THEN
    RAISE EXCEPTION 'La solicitud contiene campos de asistencia no permitidos';
  END IF;

  IF EXISTS (SELECT 1 FROM jsonb_each(p_valores_solicitados) x
    WHERE x.key IN ('ingreso_justificado','salida_justificada','dia_justificado')
      AND jsonb_typeof(x.value) <> 'boolean') THEN
    RAISE EXCEPTION 'Las justificaciones deben ser valores booleanos';
  END IF;

  IF NULLIF(TRIM(p_motivo), '') IS NULL THEN
    RAISE EXCEPTION 'El motivo de la solicitud es obligatorio';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia debe enviarse como un arreglo JSON';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo = 'CERRADO'
      AND v_jornada.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
  ) THEN
    RAISE EXCEPTION 'No se puede solicitar una correccion sobre un periodo cerrado';
  END IF;

  v_valores_actuales := jsonb_build_object(
    'entrada_real', v_jornada.entrada_real,
    'salida_real', v_jornada.salida_real,
    'estado_dia', v_jornada.estado_dia,
    'ingreso_justificado', v_jornada.ingreso_justificado,
    'salida_justificada', v_jornada.salida_justificada,
    'dia_justificado', v_jornada.dia_justificado,
    'minutos_tardanza', v_jornada.minutos_tardanza,
    'minutos_extra', v_jornada.minutos_extra,
    'minutos_trabajados', v_jornada.minutos_trabajados,
    'observacion', v_jornada.observacion,
    'fuente', v_jornada.fuente,
    'version', v_jornada.version
  );

  INSERT INTO public.tb_asistencia_solicitud (
    id_jornada,
    id_colaborador,
    valores_actuales,
    valores_solicitados,
    motivo,
    evidencia,
    estado_solicitud,
    id_usuario_solicita
  ) VALUES (
    p_id_jornada,
    v_jornada.id_colaborador,
    v_valores_actuales,
    p_valores_solicitados,
    TRIM(p_motivo),
    p_evidencia,
    'PENDIENTE',
    v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(so)
    FROM public.tb_asistencia_solicitud so
    WHERE so.id = v_id
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'La jornada ya tiene una solicitud pendiente';
END;
$function$
