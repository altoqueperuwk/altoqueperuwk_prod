CREATE OR REPLACE FUNCTION public.f_private_compensacion_pago_sincronizar(p_id_liquidacion bigint, p_id_usuario bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_liquidacion public.tb_compensacion_liquidacion%ROWTYPE;
  v_resumen jsonb;
  v_pagado numeric(14, 2);
  v_estado character varying(20);
BEGIN
  SELECT * INTO v_liquidacion
  FROM public.tb_compensacion_liquidacion
  WHERE id = p_id_liquidacion
  FOR UPDATE;

  IF v_liquidacion.id IS NULL THEN
    RAISE EXCEPTION 'La liquidacion no existe';
  END IF;

  v_resumen := public.f_private_compensacion_pago_resumen(p_id_liquidacion);
  v_pagado := (v_resumen ->> 'pagado_acumulado')::numeric;

  IF v_pagado < 0 OR v_pagado > v_liquidacion.total_pagar THEN
    RAISE EXCEPTION 'El acumulado pagado no es consistente con el total aprobado';
  END IF;

  v_estado := CASE
    WHEN v_pagado = 0 THEN 'APROBADA'
    WHEN v_pagado = v_liquidacion.total_pagar THEN 'PAGADA'
    ELSE 'PAGO_PARCIAL'
  END;

  UPDATE public.tb_compensacion_liquidacion
  SET total_pagado = v_pagado,
      estado_liquidacion = v_estado,
      id_usuario_actualiza = p_id_usuario,
      fecha_actualizacion = now()
  WHERE id = p_id_liquidacion;

  RETURN v_resumen || jsonb_build_object('estado_liquidacion', v_estado);
END;
$function$
