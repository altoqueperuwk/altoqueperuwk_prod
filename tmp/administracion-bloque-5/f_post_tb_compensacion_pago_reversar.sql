CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_pago_reversar(p_id_pago bigint, p_referencia character varying, p_motivo text, p_fecha_reversa timestamp with time zone DEFAULT now())
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_pago public.tb_compensacion_pago%ROWTYPE;
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_contexto jsonb;
  v_id_actor bigint;
  v_referencia text := NULLIF(TRIM(p_referencia), '');
  v_motivo text := NULLIF(TRIM(p_motivo), '');
  v_id_reversa bigint;
  v_resumen jsonb;
  v_cierre public.tb_compensacion_cierre%ROWTYPE;
BEGIN
  IF v_referencia IS NULL OR v_motivo IS NULL THEN
    RAISE EXCEPTION 'La referencia y el motivo de la reversa son obligatorios';
  END IF;

  IF length(TRIM(p_referencia)) > 200 THEN
    RAISE EXCEPTION 'La referencia de reversa no puede superar 200 caracteres';
  END IF;

  IF p_fecha_reversa IS NULL OR p_fecha_reversa > now() THEN
    RAISE EXCEPTION 'La fecha de reversa no puede ser futura';
  END IF;

  SELECT * INTO v_pago
  FROM public.tb_compensacion_pago
  WHERE id = p_id_pago;

  IF v_pago.id IS NULL OR v_pago.tipo_movimiento <> 'PAGO' THEN
    RAISE EXCEPTION 'El pago de origen no existe o no es reversible';
  END IF;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = v_pago.id_liquidacion;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo
  FOR UPDATE;

  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = v_pago.id_liquidacion
  FOR UPDATE;

  SELECT * INTO v_pago
  FROM public.tb_compensacion_pago
  WHERE id = p_id_pago
  FOR UPDATE;

  IF p_fecha_reversa < v_pago.fecha_pago THEN
    RAISE EXCEPTION 'La reversa no puede ser anterior al pago original';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_pago
    WHERE id_pago_origen = p_id_pago AND tipo_movimiento = 'REVERSA'
  ) THEN
    RAISE EXCEPTION 'El pago ya fue reversado';
  END IF;

  IF v_periodo.estado_periodo = 'CERRADO' THEN
    SELECT * INTO v_cierre
    FROM public.tb_compensacion_cierre
    WHERE id_periodo = v_periodo.id
      AND estado_cierre = 'VIGENTE';

    IF v_cierre.id IS NULL
       OR v_cierre.snapshot_resumen ->> 'politica_pago'
         IS DISTINCT FROM 'PERMITIR_CUENTAS_POR_PAGAR' THEN
      RAISE EXCEPTION
        'El cierre del periodo no permite reversar pagos posteriores';
    END IF;

    IF v_pago.fecha_registro <= v_cierre.fecha_cierre THEN
      RAISE EXCEPTION
        'Para reversar un pago congelado por el cierre debe reabrir el periodo';
    END IF;
  END IF;

  v_contexto := public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador, 'PAGAR', v_periodo.fecha_fin
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_pago
    WHERE tipo_movimiento = 'REVERSA' AND referencia = v_referencia
  ) THEN
    RAISE EXCEPTION 'La referencia de reversa ya fue registrada';
  END IF;

  INSERT INTO public.tb_compensacion_pago (
    id_liquidacion, tipo_movimiento, componente, monto, moneda,
    fecha_pago, medio_pago, referencia, id_cuenta_pago, id_pago_origen,
    observacion, id_usuario
  ) VALUES (
    v_pago.id_liquidacion, 'REVERSA', v_pago.componente, v_pago.monto,
    v_pago.moneda, p_fecha_reversa, v_pago.medio_pago, v_referencia,
    v_pago.id_cuenta_pago, v_pago.id, v_motivo, v_id_actor
  ) RETURNING id INTO v_id_reversa;

  v_resumen := public.f_private_compensacion_pago_sincronizar(
    v_pago.id_liquidacion, v_id_actor
  );

  RETURN jsonb_build_object(
    'id_reversa', v_id_reversa,
    'id_pago_origen', v_pago.id,
    'id_liquidacion', v_pago.id_liquidacion,
    'monto', v_pago.monto,
    'resumen', v_resumen,
    'mensaje', 'Pago reversado sin eliminar el movimiento original'
  );
END;
$function$
