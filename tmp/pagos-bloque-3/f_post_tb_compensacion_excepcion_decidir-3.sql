CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_excepcion_decidir(p_id bigint, p_decision character varying, p_motivo_decision text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_actual public.tb_compensacion_excepcion%ROWTYPE;
  v_decision character varying := UPPER(TRIM(p_decision));
BEGIN
  SELECT * INTO v_actual
  FROM public.tb_compensacion_excepcion
  WHERE id = p_id
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'La excepcion no existe';
  END IF;

  v_contexto := public.f_private_compensacion_validar_colaborador(
    v_actual.id_colaborador,
    'APROBAR',
    v_actual.fecha_inicio
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_decision IS NULL
     OR v_decision NOT IN ('APROBADA', 'RECHAZADA', 'ANULADA') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADA, RECHAZADA o ANULADA';
  END IF;

  IF v_decision IN ('APROBADA', 'RECHAZADA')
     AND v_actual.estado_aprobacion <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo una excepcion pendiente puede aprobarse o rechazarse';
  END IF;

  IF v_decision = 'ANULADA'
     AND v_actual.estado_aprobacion NOT IN ('PENDIENTE', 'APROBADA') THEN
    RAISE EXCEPTION 'Solo una excepcion pendiente o aprobada puede anularse';
  END IF;

  IF v_decision IN ('RECHAZADA', 'ANULADA')
     AND NULLIF(TRIM(p_motivo_decision), '') IS NULL THEN
    RAISE EXCEPTION 'El motivo de la decision es obligatorio';
  END IF;

  IF v_decision IN ('APROBADA', 'RECHAZADA')
     AND v_actual.id_usuario = v_id_actor THEN
    RAISE EXCEPTION 'El solicitante no puede aprobar ni rechazar su propia excepcion';
  END IF;

  -- Serializa decisiones del mismo colaborador para evitar aprobar dos
  -- excepciones superpuestas en transacciones concurrentes.
  PERFORM 1
  FROM public.tb_compensacion_colaborador
  WHERE id = v_actual.id_colaborador
  FOR UPDATE;

  IF v_decision = 'APROBADA' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_excepcion otra
    WHERE otra.id <> v_actual.id
      AND otra.id_colaborador = v_actual.id_colaborador
      AND otra.id_concepto = v_actual.id_concepto
      AND otra.estado_aprobacion = 'APROBADA'
      AND daterange(
        otra.fecha_inicio,
        COALESCE(otra.fecha_fin, 'infinity'::date),
        '[]'
      ) && daterange(
        v_actual.fecha_inicio,
        COALESCE(v_actual.fecha_fin, 'infinity'::date),
        '[]'
      )
  ) THEN
    RAISE EXCEPTION 'La vigencia se superpone con otra excepcion aprobada';
  END IF;

  IF v_decision = 'APROBADA' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo = 'CERRADO'
      AND daterange(pe.fecha_inicio, pe.fecha_fin, '[]')
          && daterange(
            v_actual.fecha_inicio,
            COALESCE(v_actual.fecha_fin, 'infinity'::date),
            '[]'
          )
  ) THEN
    RAISE EXCEPTION 'No se puede aprobar una excepcion que alcance un periodo cerrado';
  END IF;

  UPDATE public.tb_compensacion_excepcion
  SET estado_aprobacion = v_decision,
      id_usuario_aprueba = v_id_actor,
      fecha_aprobacion = now(),
      configuracion = configuracion || jsonb_build_object(
        'ultima_decision', v_decision,
        'motivo_decision', NULLIF(TRIM(p_motivo_decision), ''),
        'fecha_decision', now()
      ),
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT jsonb_build_object(
      'id', x.id,
      'estado_aprobacion', x.estado_aprobacion,
      'id_usuario_aprueba', x.id_usuario_aprueba,
      'fecha_aprobacion', x.fecha_aprobacion,
      'mensaje', CASE v_decision
        WHEN 'APROBADA' THEN 'Excepcion aprobada correctamente'
        WHEN 'RECHAZADA' THEN 'Excepcion rechazada correctamente'
        ELSE 'Excepcion anulada correctamente'
      END
    )
    FROM public.tb_compensacion_excepcion x
    WHERE x.id = p_id
  );
END;
$function$
