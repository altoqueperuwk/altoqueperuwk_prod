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

  PERFORM public.f_private_compensacion_validar_configuracion_asistencia(
    COALESCE(p_configuracion, v_actual.configuracion)
  );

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
