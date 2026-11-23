CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_pago(p_id_liquidacion bigint, p_componente character varying, p_monto numeric, p_fecha_pago timestamp with time zone, p_referencia character varying, p_medio_pago character varying DEFAULT NULL::character varying, p_id_cuenta_pago bigint DEFAULT NULL::bigint, p_observacion text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_componente character varying(20) := UPPER(TRIM(COALESCE(p_componente, '')));
  v_monto numeric(14, 2) := ROUND(COALESCE(p_monto, 0), 2);
  v_referencia text := NULLIF(TRIM(p_referencia), '');
  v_id_cuenta bigint := p_id_cuenta_pago;
  v_resumen jsonb;
  v_saldo numeric(14, 2);
  v_id_pago bigint;
  v_politica_cierre character varying(50);
BEGIN
  IF v_componente NOT IN ('SUELDO', 'COMISIONES', 'TOTAL') THEN
    RAISE EXCEPTION 'El componente debe ser SUELDO, COMISIONES o TOTAL';
  END IF;

  IF v_monto <= 0 THEN
    RAISE EXCEPTION 'El monto del pago debe ser mayor que cero';
  END IF;

  IF p_fecha_pago IS NULL OR p_fecha_pago > now() THEN
    RAISE EXCEPTION 'La fecha del pago es obligatoria y no puede ser futura';
  END IF;

  IF v_referencia IS NULL THEN
    RAISE EXCEPTION 'La referencia del pago es obligatoria';
  END IF;

  IF length(TRIM(p_referencia)) > 200 THEN
    RAISE EXCEPTION 'La referencia del pago no puede superar 200 caracteres';
  END IF;

  IF length(TRIM(COALESCE(p_medio_pago, ''))) > 50 THEN
    RAISE EXCEPTION 'El medio de pago no puede superar 50 caracteres';
  END IF;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion;

  IF v_liquidacion.id IS NULL THEN
    RAISE EXCEPTION 'La liquidacion no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo
  FOR UPDATE;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion
  FOR UPDATE;

  IF v_liquidacion.estado_liquidacion NOT IN ('APROBADA', 'PAGO_PARCIAL') THEN
    RAISE EXCEPTION 'Solo se puede pagar una liquidacion aprobada';
  END IF;

  IF v_periodo.estado_periodo = 'CERRADO' THEN
    SELECT c.snapshot_resumen ->> 'politica_pago'
    INTO v_politica_cierre
    FROM public.tb_compensacion_cierre c
    WHERE c.id_periodo = v_periodo.id
      AND c.estado_cierre = 'VIGENTE';

    IF v_politica_cierre IS DISTINCT FROM 'PERMITIR_CUENTAS_POR_PAGAR' THEN
      RAISE EXCEPTION
        'El cierre del periodo no permite registrar pagos posteriores';
    END IF;
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador, 'PAGAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_pago
    WHERE tipo_movimiento = 'PAGO' AND referencia = v_referencia
  ) THEN
    RAISE EXCEPTION 'La referencia de pago ya fue registrada';
  END IF;

  v_resumen := public.f_private_compensacion_pago_resumen(p_id_liquidacion);

  IF v_componente = 'TOTAL'
     AND COALESCE((v_resumen ->> 'pagado_sueldo')::numeric, 0)
       + COALESCE((v_resumen ->> 'pagado_comisiones')::numeric, 0) > 0 THEN
    RAISE EXCEPTION 'La liquidacion ya usa pagos separados por componentes';
  END IF;

  IF v_componente IN ('SUELDO', 'COMISIONES')
     AND COALESCE((v_resumen ->> 'pagado_total')::numeric, 0) > 0 THEN
    RAISE EXCEPTION 'La liquidacion ya usa pagos por total';
  END IF;

  v_saldo := CASE v_componente
    WHEN 'TOTAL' THEN (v_resumen ->> 'saldo_total')::numeric
    WHEN 'SUELDO' THEN (v_resumen ->> 'saldo_sueldo')::numeric
    WHEN 'COMISIONES' THEN (v_resumen ->> 'saldo_comisiones')::numeric
  END;

  IF v_monto > v_saldo THEN
    RAISE EXCEPTION 'El monto excede el saldo del componente: %', v_saldo;
  END IF;

  IF v_id_cuenta IS NULL THEN
    SELECT cp.id INTO v_id_cuenta
    FROM public.tb_compensacion_cuenta_pago cp
    JOIN public.tb_estado e ON e.id = cp.id_estado
    WHERE cp.id_colaborador = v_liquidacion.id_colaborador
      AND cp.moneda = 'PEN'
      AND cp.es_principal
      AND UPPER(e.nombre) = 'ACTIVO'
      AND cp.fecha_inicio <= p_fecha_pago::date
      AND (cp.fecha_fin IS NULL OR cp.fecha_fin >= p_fecha_pago::date)
    ORDER BY cp.fecha_inicio DESC, cp.id DESC
    LIMIT 1;
  ELSE
    IF NOT EXISTS (
      SELECT 1
      FROM public.tb_compensacion_cuenta_pago cp
      JOIN public.tb_estado e ON e.id = cp.id_estado
      WHERE cp.id = v_id_cuenta
        AND cp.id_colaborador = v_liquidacion.id_colaborador
        AND cp.moneda = 'PEN'
        AND UPPER(e.nombre) = 'ACTIVO'
        AND cp.fecha_inicio <= p_fecha_pago::date
        AND (cp.fecha_fin IS NULL OR cp.fecha_fin >= p_fecha_pago::date)
    ) THEN
      RAISE EXCEPTION 'La cuenta no pertenece al colaborador o no estaba vigente';
    END IF;
  END IF;

  INSERT INTO public.tb_compensacion_pago (
    id_liquidacion, tipo_movimiento, componente, monto, moneda,
    fecha_pago, medio_pago, referencia, id_cuenta_pago,
    observacion, id_usuario
  ) VALUES (
    p_id_liquidacion, 'PAGO', v_componente, v_monto, 'PEN',
    p_fecha_pago, NULLIF(TRIM(p_medio_pago), ''), v_referencia,
    v_id_cuenta, NULLIF(TRIM(p_observacion), ''), v_id_actor
  ) RETURNING id INTO v_id_pago;

  v_resumen := public.f_private_compensacion_pago_sincronizar(
    p_id_liquidacion, v_id_actor
  );

  RETURN jsonb_build_object(
    'id_pago', v_id_pago,
    'id_liquidacion', p_id_liquidacion,
    'componente', v_componente,
    'monto', v_monto,
    'referencia', v_referencia,
    'resumen', v_resumen,
    'mensaje', 'Pago registrado'
  );
END;
$function$
