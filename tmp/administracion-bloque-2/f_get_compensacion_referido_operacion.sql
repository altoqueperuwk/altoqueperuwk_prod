CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_operacion(p_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_referido public.tb_compensacion_referido%ROWTYPE; v_config jsonb; v_resultado jsonb; v_tasa numeric;
BEGIN
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  PERFORM public.f_private_compensacion_evento_validar_alcance(v_referido.id_evento,'CONSULTAR',false);
  IF v_referido.estado_referido NOT IN ('PENDIENTE','VALIDADO') THEN RETURN NULL; END IF;
  SELECT t.configuracion INTO v_config FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id=v_referido.id_evento;
  IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN
    RAISE EXCEPTION 'Falta configurar el porcentaje requerido del referido';
  END IF;
  v_tasa := COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
  SELECT jsonb_build_object('id',op.id,'codigo',op.codigo_operacion_deposito_cliente,
    'banco',op.nombre_banco_cliente,'monto',op.monto_deposito_cliente,
    'conversacion',(SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=v_referido.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1),
    'fecha',COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro))
  INTO v_resultado FROM public.tb_operacion_proceso op
  WHERE public.f_private_compensacion_referido_elegible(op,v_referido.id_cliente,v_referido.fecha_referencia,v_tasa)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=op.id AND (ro.id_evento IS DISTINCT FROM v_referido.id_evento OR v_referido.estado_referido<>'PENDIENTE'))
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
      JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
      WHERE er.id_operacion=op.id AND t.categoria='REFERIDO' AND (er.id_evento<>v_referido.id_evento OR v_referido.estado_referido<>'PENDIENTE'))
    AND (v_referido.estado_referido<>'PENDIENTE' OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=v_referido.id_evento AND er.id_operacion IS NOT NULL)
      OR EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er WHERE er.id_evento=v_referido.id_evento AND er.id_operacion=op.id))
  ORDER BY COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro),op.id LIMIT 1;
  RETURN v_resultado;
END;
$function$
