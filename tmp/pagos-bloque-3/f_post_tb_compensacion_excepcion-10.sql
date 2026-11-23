CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_excepcion(p_id_colaborador bigint, p_id_concepto bigint, p_tipo_calculo character varying, p_fecha_inicio date, p_motivo text, p_fecha_fin date DEFAULT NULL::date, p_monto numeric DEFAULT NULL::numeric, p_porcentaje numeric DEFAULT NULL::numeric, p_configuracion jsonb DEFAULT '{}'::jsonb, p_id_estado bigint DEFAULT NULL::bigint)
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
  v_tipo_calculo character varying := UPPER(TRIM(p_tipo_calculo));
BEGIN
  IF p_fecha_inicio IS NULL THEN
    RAISE EXCEPTION 'La fecha de inicio es obligatoria';
  END IF;

  v_contexto := public.f_private_compensacion_validar_colaborador(
    p_id_colaborador,
    'REGISTRAR',
    p_fecha_inicio
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_tipo_calculo IS NULL OR v_tipo_calculo NOT IN (
    'FIJO', 'PORCENTAJE', 'POR_MINUTO', 'POR_HORA', 'POR_DIA',
    'POR_UNIDAD', 'FORMULA'
  ) THEN
    RAISE EXCEPTION 'El tipo de calculo de la excepcion no es valido';
  END IF;

  IF v_tipo_calculo IN (
    'FIJO', 'POR_MINUTO', 'POR_HORA', 'POR_DIA', 'POR_UNIDAD'
  ) AND p_monto IS NULL THEN
    RAISE EXCEPTION 'El monto es obligatorio para el tipo de calculo seleccionado';
  END IF;

  IF v_tipo_calculo = 'PORCENTAJE' AND p_porcentaje IS NULL THEN
    RAISE EXCEPTION 'El porcentaje es obligatorio';
  END IF;

  IF v_tipo_calculo = 'FORMULA'
     AND COALESCE(p_configuracion, '{}'::jsonb) = '{}'::jsonb THEN
    RAISE EXCEPTION 'La configuracion de la formula es obligatoria';
  END IF;

  IF p_fecha_fin IS NOT NULL AND p_fecha_fin < p_fecha_inicio THEN
    RAISE EXCEPTION 'La fecha fin no puede ser anterior a la fecha de inicio';
  END IF;

  IF NULLIF(TRIM(p_motivo), '') IS NULL THEN
    RAISE EXCEPTION 'El motivo de la excepcion es obligatorio';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_compensacion_concepto
    WHERE id = p_id_concepto
      AND permite_excepcion
  ) THEN
    RAISE EXCEPTION 'El concepto no existe o no permite excepciones';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.estado_periodo = 'CERRADO'
      AND daterange(pe.fecha_inicio, pe.fecha_fin, '[]')
          && daterange(
            p_fecha_inicio,
            COALESCE(p_fecha_fin, 'infinity'::date),
            '[]'
          )
  ) THEN
    RAISE EXCEPTION 'La excepcion no puede alcanzar un periodo cerrado';
  END IF;

  SELECT COALESCE(
    p_id_estado,
    (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' ORDER BY id LIMIT 1)
  ) INTO v_id_estado;

  IF v_id_estado IS NULL THEN
    RAISE EXCEPTION 'No existe un estado ACTIVO para registrar la excepcion';
  END IF;

  INSERT INTO public.tb_compensacion_excepcion (
    id_colaborador,
    id_concepto,
    tipo_calculo,
    monto,
    porcentaje,
    configuracion,
    fecha_inicio,
    fecha_fin,
    motivo,
    estado_aprobacion,
    id_estado,
    id_usuario
  ) VALUES (
    p_id_colaborador,
    p_id_concepto,
    v_tipo_calculo,
    CASE
      WHEN v_tipo_calculo IN ('PORCENTAJE', 'FORMULA') THEN NULL
      ELSE p_monto
    END,
    CASE
      WHEN v_tipo_calculo = 'PORCENTAJE' THEN p_porcentaje
      ELSE NULL
    END,
    COALESCE(p_configuracion, '{}'::jsonb),
    p_fecha_inicio,
    p_fecha_fin,
    TRIM(p_motivo),
    'PENDIENTE',
    v_id_estado,
    v_id_actor
  )
  RETURNING id INTO v_id;

  RETURN (
    SELECT to_jsonb(x)
    FROM public.tb_compensacion_excepcion x
    WHERE x.id = v_id
  );
END;
$function$
