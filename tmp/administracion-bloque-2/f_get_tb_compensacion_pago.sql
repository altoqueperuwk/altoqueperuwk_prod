CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_pago(p_id_liquidacion bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_periodo public.tb_compensacion_periodo%ROWTYPE;
  v_resumen jsonb;
  v_movimientos jsonb;
BEGIN
  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion;

  IF v_liquidacion.id IS NULL THEN
    RAISE EXCEPTION 'La liquidacion no existe';
  END IF;

  SELECT * INTO v_periodo
  FROM public.tb_compensacion_periodo
  WHERE id = v_liquidacion.id_periodo;

  PERFORM public.f_private_compensacion_liquidacion_validar_alcance(
    v_liquidacion.id_colaborador, 'CONSULTAR', v_periodo.fecha_fin
  );

  v_resumen := public.f_private_compensacion_pago_resumen(p_id_liquidacion);

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'id', p.id,
    'tipo_movimiento', p.tipo_movimiento,
    'componente', p.componente,
    'monto', p.monto,
    'moneda', p.moneda,
    'fecha_pago', p.fecha_pago,
    'medio_pago', p.medio_pago,
    'referencia', p.referencia,
    'id_cuenta_pago', p.id_cuenta_pago,
    'id_pago_origen', p.id_pago_origen,
    'observacion', p.observacion,
    'id_usuario', p.id_usuario,
    'usuario', u.nombre,
    'fecha_registro', p.fecha_registro
  ) ORDER BY p.fecha_pago, p.id), '[]'::jsonb)
  INTO v_movimientos
  FROM public.tb_compensacion_pago p
  JOIN public.tb_usuario u ON u.id = p.id_usuario
  WHERE p.id_liquidacion = p_id_liquidacion;

  RETURN jsonb_build_object(
    'id_liquidacion', p_id_liquidacion,
    'estado_liquidacion', v_liquidacion.estado_liquidacion,
    'resumen', v_resumen,
    'movimientos', v_movimientos
  );
END;
$function$
