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

  PERFORM public.f_private_compensacion_validar_configuracion_asistencia(p_configuracion);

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
