CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_validar(p_evento bigint, p_base numeric, p_cantidad numeric)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_ev public.tb_compensacion_evento%ROWTYPE; v_ref public.tb_compensacion_referido%ROWTYPE;
 v_op public.tb_operacion_proceso%ROWTYPE; v_config jsonb; v_tasa numeric; v_id bigint;
BEGIN
 SELECT * INTO v_ev FROM public.tb_compensacion_evento WHERE id=p_evento;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id_evento=p_evento FOR UPDATE;
 IF NOT FOUND THEN
   IF COALESCE(v_ev.datos->>'id_referido','') !~ '^[0-9]+$' THEN RAISE EXCEPTION 'Falta el referido vinculado'; END IF;
   SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=(v_ev.datos->>'id_referido')::bigint FOR UPDATE;
   IF NOT FOUND OR v_ref.estado_referido<>'VALIDADO' THEN RAISE EXCEPTION 'Primero valida el referido'; END IF;
 ELSIF v_ref.estado_referido<>'PENDIENTE' THEN RAISE EXCEPTION 'El referido no esta pendiente';
 END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'CONSULTAR',false);
 IF v_ev.id_colaborador_beneficiario IS DISTINCT FROM v_ref.id_colaborador_referente THEN RAISE EXCEPTION 'El beneficiario no corresponde al referido'; END IF;
 IF v_ev.id_tipo_evento IS DISTINCT FROM (SELECT id_tipo_evento FROM public.tb_compensacion_evento WHERE id=v_ref.id_evento) THEN RAISE EXCEPTION 'El tipo no corresponde al referido'; END IF;
 IF (SELECT count(*) FROM public.tb_compensacion_evento_referencia WHERE id_evento=p_evento AND id_operacion IS NOT NULL)<>1 THEN
   RAISE EXCEPTION 'El referido requiere exactamente una operacion por evento';
 END IF;
 SELECT id_operacion INTO v_id FROM public.tb_compensacion_evento_referencia WHERE id_evento=p_evento AND id_operacion IS NOT NULL;
 SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id=v_id FOR SHARE;
 SELECT configuracion INTO v_config FROM public.tb_compensacion_evento_tipo WHERE id=v_ev.id_tipo_evento;
 IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN RAISE EXCEPTION 'Falta configurar el porcentaje requerido'; END IF;
 v_tasa:=COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
 IF NOT public.f_private_compensacion_referido_elegible(v_op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa) THEN
   RAISE EXCEPTION 'Operacion no elegible: debe ser una efectivizacion pagada, del mismo cliente y con porcentaje de 1%%';
 END IF;
 IF p_base IS DISTINCT FROM v_op.monto_deposito_cliente OR COALESCE(p_cantidad,1)<>1 THEN RAISE EXCEPTION 'La base debe coincidir con el monto de la operacion'; END IF;
 IF (v_ev.periodo_imputacion IS DISTINCT FROM date_trunc('month',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro) AT TIME ZONE 'America/Lima')::date
   OR v_ev.fecha_evento IS DISTINCT FROM COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro)) THEN RAISE EXCEPTION 'El evento debe conservar la fecha y el periodo de la operacion'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_operacion=v_op.id AND id_evento IS DISTINCT FROM p_evento) THEN RAISE EXCEPTION 'La operacion ya fue consumida por un referido'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=v_op.id AND ro.id_evento=p_evento
   AND (ro.monto_operacion_snapshot IS DISTINCT FROM v_op.monto_deposito_cliente
     OR ro.porcentaje_operacion_snapshot IS DISTINCT FROM v_op.comision_servicio
     OR ro.banco_snapshot IS DISTINCT FROM v_op.nombre_banco_cliente
     OR ro.fecha_operacion_snapshot IS DISTINCT FROM COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro))) THEN
   RAISE EXCEPTION 'La operacion cambió respecto de su validación original; requiere revisión';
 END IF;
 IF v_ref.id_evento=p_evento AND EXISTS(SELECT 1 FROM public.tb_operacion_proceso op
   WHERE public.f_private_compensacion_referido_elegible(op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa)
   AND (COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro),op.id)
      < (COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),v_op.id)) THEN
   RAISE EXCEPTION 'Selecciona la primera operacion elegible para validar el referido';
 END IF;
 RETURN v_ref.id;
END;
$function$
