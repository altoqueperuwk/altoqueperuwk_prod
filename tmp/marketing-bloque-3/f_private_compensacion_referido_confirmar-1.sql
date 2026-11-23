CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_confirmar(p_evento bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_ev public.tb_compensacion_evento%ROWTYPE; v_ref bigint; v_op public.tb_operacion_proceso%ROWTYPE;
BEGIN
 SELECT * INTO v_ev FROM public.tb_compensacion_evento WHERE id=p_evento;
 IF v_ev.estado_evento='RECHAZADO' THEN
   UPDATE public.tb_compensacion_referido SET estado_referido='RECHAZADO',fecha_actualizacion=now() WHERE id_evento=p_evento;
   RETURN;
 END IF;
 IF v_ev.estado_evento<>'APROBADO' THEN RAISE EXCEPTION 'El evento no esta aprobado'; END IF;
 IF v_ev.criterios_validacion_snapshot->>'tipo_calculo' IS DISTINCT FROM 'PORCENTAJE' THEN RAISE EXCEPTION 'La regla del referido debe ser porcentual'; END IF;
 v_ref:=public.f_private_compensacion_referido_validar(p_evento,v_ev.base_calculo,v_ev.cantidad);
 SELECT op.* INTO v_op FROM public.tb_operacion_proceso op JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=op.id WHERE er.id_evento=p_evento;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_evento=p_evento
   AND (ro.base_comision IS DISTINCT FROM v_ev.base_calculo OR ro.tasa_referido IS DISTINCT FROM v_ev.tarifa_aplicada
     OR ro.importe_comision IS DISTINCT FROM v_ev.importe_aprobado)) THEN
   RAISE EXCEPTION 'La comisión cambió respecto de su validación original; requiere un ajuste';
 END IF;
 INSERT INTO public.tb_compensacion_referido_operacion(id_referido,id_operacion,id_evento,fecha_operacion_snapshot,banco_snapshot,
   monto_operacion_snapshot,porcentaje_operacion_snapshot,base_comision,tasa_referido,importe_comision,id_usuario)
 VALUES(v_ref,v_op.id,p_evento,COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),v_op.nombre_banco_cliente,
   v_op.monto_deposito_cliente,v_op.comision_servicio,v_ev.base_calculo,v_ev.tarifa_aplicada,v_ev.importe_aprobado,
   (public.f_private_compensacion_contexto('REFERIDOS','APROBAR')->>'id_usuario')::bigint)
 ON CONFLICT (id_operacion) DO NOTHING;
 UPDATE public.tb_compensacion_referido SET estado_referido='VALIDADO',fecha_actualizacion=now() WHERE id=v_ref AND id_evento=p_evento;
END;
$function$
