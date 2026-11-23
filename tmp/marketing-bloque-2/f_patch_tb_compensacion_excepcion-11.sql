CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_excepcion(p_id bigint, p_id_concepto bigint DEFAULT NULL::bigint, p_tipo_calculo character varying DEFAULT NULL::character varying, p_monto numeric DEFAULT NULL::numeric, p_porcentaje numeric DEFAULT NULL::numeric, p_configuracion jsonb DEFAULT NULL::jsonb, p_fecha_inicio date DEFAULT NULL::date, p_fecha_fin date DEFAULT NULL::date, p_limpiar_fecha_fin boolean DEFAULT false, p_motivo text DEFAULT NULL::text, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_id_actor bigint;
  v_actual public.tb_compensacion_excepcion%ROWTYPE;
  v_fecha_inicio date;
  v_fecha_fin date;
  v_tipo_calculo character varying;
  v_monto numeric;
  v_porcentaje numeric;
  v_configuracion jsonb;
BEGIN
  SELECT * INTO v_actual
  FROM public.tb_compensacion_excepcion
  WHERE id = p_id
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RAISE EXCEPTION 'La excepcion no existe';
  END IF;

  IF v_actual.estado_aprobacion <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se puede editar una excepcion pendiente';
  END IF;

  v_fecha_inicio := COALESCE(p_fecha_inicio, v_actual.fecha_inicio);
  v_fecha_fin := CASE
    WHEN COALESCE(p_limpiar_fecha_fin, false) THEN NULL
    ELSE COALESCE(p_fecha_fin, v_actual.fecha_fin)
  END;
  v_tipo_calculo := COALESCE(
    NULLIF(UPPER(TRIM(p_tipo_calculo)), ''),
    v_actual.tipo_calculo
  );
  v_monto := CASE
    WHEN v_tipo_calculo IN ('PORCENTAJE', 'FORMULA') THEN NULL
    ELSE COALESCE(p_monto, v_actual.monto)
  END;
  v_porcentaje := CASE
    WHEN v_tipo_calculo = 'PORCENTAJE' THEN COALESCE(
      p_porcentaje,
      v_actual.porcentaje
    )
    ELSE NULL
  END;
  v_configuracion := COALESCE(p_configuracion, v_actual.configuracion);

  v_contexto := public.f_private_compensacion_validar_colaborador(
    v_actual.id_colaborador,
    'EDITAR',
    v_fecha_inicio
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF v_tipo_calculo NOT IN (
    'FIJO', 'PORCENTAJE', 'POR_MINUTO', 'POR_HORA', 'POR_DIA',
    'POR_UNIDAD', 'FORMULA'
  ) THEN
    RAISE EXCEPTION 'El tipo de calculo de la excepcion no es valido';
  END IF;

  IF v_tipo_calculo IN (
    'FIJO', 'POR_MINUTO', 'POR_HORA', 'POR_DIA', 'POR_UNIDAD'
  ) AND v_monto IS NULL THEN
    RAISE EXCEPTION 'El monto es obligatorio para el tipo de calculo seleccionado';
  END IF;

  IF v_tipo_calculo = 'PORCENTAJE' AND v_porcentaje IS NULL THEN
    RAISE EXCEPTION 'El porcentaje es obligatorio';
  END IF;

  IF v_tipo_calculo = 'FORMULA' AND v_configuracion = '{}'::jsonb THEN
    RAISE EXCEPTION 'La configuracion de la formula es obligatoria';
  END IF;

  IF v_fecha_fin IS NOT NULL AND v_fecha_fin < v_fecha_inicio THEN
    RAISE EXCEPTION 'La fecha fin no puede ser anterior a la fecha de inicio';
  END IF;

  IF p_motivo IS NOT NULL AND NULLIF(TRIM(p_motivo), '') IS NULL THEN
    RAISE EXCEPTION 'El motivo de la excepcion no puede estar vacio';
  END IF;

  IF p_id_concepto IS NOT NULL AND NOT EXISTS (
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
            v_fecha_inicio,
            COALESCE(v_fecha_fin, 'infinity'::date),
            '[]'
          )
  ) THEN
    RAISE EXCEPTION 'La excepcion no puede alcanzar un periodo cerrado';
  END IF;

  UPDATE public.tb_compensacion_excepcion
  SET id_concepto = COALESCE(p_id_concepto, id_concepto),
      tipo_calculo = v_tipo_calculo,
      monto = v_monto,
      porcentaje = v_porcentaje,
      configuracion = v_configuracion,
      fecha_inicio = v_fecha_inicio,
      fecha_fin = v_fecha_fin,
      motivo = CASE
        WHEN p_motivo IS NULL THEN motivo
        ELSE TRIM(p_motivo)
      END,
      id_estado = COALESCE(p_id_estado, id_estado),
      id_usuario = v_id_actor,
      fecha_actualizacion = now()
  WHERE id = p_id;

  RETURN (
    SELECT to_jsonb(x)
    FROM public.tb_compensacion_excepcion x
    WHERE x.id = p_id
  );
END;
$function$
