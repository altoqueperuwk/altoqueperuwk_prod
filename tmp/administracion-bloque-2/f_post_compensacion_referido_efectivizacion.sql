CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_efectivizacion(p_id bigint, p_id_operacion bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
 SET "TimeZone" TO 'America/Lima'
AS $function$
DECLARE v_ref public.tb_compensacion_referido%ROWTYPE; v_op public.tb_operacion_proceso%ROWTYPE;
 v_parent public.tb_compensacion_evento%ROWTYPE; v_evento jsonb; v_clave varchar; v_id bigint; v_periodo date; v_config jsonb; v_tasa numeric;
BEGIN
 IF NOT coalesce((public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR')->>'es_super_admin')::boolean,false) THEN
   RAISE EXCEPTION 'Las efectivizaciones adicionales requieren Administracion';
 END IF;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'REGISTRAR',false);
 SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
 v_periodo:=date_trunc('month',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro) AT TIME ZONE 'America/Lima')::date;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=v_periodo ORDER BY id FOR UPDATE;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
 IF v_ref.estado_referido<>'VALIDADO' THEN RAISE EXCEPTION 'Primero valida el referido'; END IF;
 v_clave:='REFERIDO_OPERACION:'||p_id::text||':'||p_id_operacion::text;
 PERFORM pg_advisory_xact_lock(hashtextextended('referido_operacion:'||p_id_operacion::text,0));
 SELECT id INTO v_id FROM public.tb_compensacion_evento WHERE fuente='CLIENTE' AND clave_origen=v_clave;
 IF FOUND THEN RETURN jsonb_build_object('id',v_id,'reintento',true); END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=v_periodo AND estado_periodo='CERRADO') THEN RAISE EXCEPTION 'El periodo de la operacion ya se encuentra cerrado'; END IF;
 SELECT * INTO v_parent FROM public.tb_compensacion_evento WHERE id=v_ref.id_evento;
 SELECT configuracion INTO v_config FROM public.tb_compensacion_evento_tipo WHERE id=v_parent.id_tipo_evento;
 IF COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida','') !~ '^[0-9]+([.][0-9]+)?$' THEN RAISE EXCEPTION 'Falta configurar el porcentaje requerido'; END IF;
 v_tasa:=COALESCE(v_config->>'porcentaje_operacion_requerido',v_config->>'tasa_operacion_requerida')::numeric;
 SELECT * INTO v_op FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
 IF NOT public.f_private_compensacion_referido_elegible(v_op,v_ref.id_cliente,v_ref.fecha_referencia,v_tasa) THEN RAISE EXCEPTION 'Operacion no elegible: solo efectivizacion pagada del mismo cliente con porcentaje de 1%%'; END IF;
 IF v_periodo IS DISTINCT FROM date_trunc('month',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro) AT TIME ZONE 'America/Lima')::date THEN RAISE EXCEPTION 'La fecha de operacion cambio. Intenta nuevamente'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_operacion=p_id_operacion) OR EXISTS(
   SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
   JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
   WHERE er.id_operacion=p_id_operacion AND t.categoria='REFERIDO' AND e.estado_evento NOT IN ('RECHAZADO','ANULADO')) THEN
   RAISE EXCEPTION 'La operacion ya esta vinculada a un referido';
 END IF;
 v_evento:=public.f_post_tb_compensacion_evento(
   p_id_tipo_evento=>v_parent.id_tipo_evento,
   p_fecha_evento=>COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro),
   p_id_colaborador_beneficiario=>v_ref.id_colaborador_referente,p_periodo_imputacion=>v_periodo,
   p_fuente=>'CLIENTE',p_clave_origen=>v_clave,p_titulo=>'Efectivizacion de referido',
   p_datos=>jsonb_build_object('id_referido',p_id,'cliente_nombre',v_ref.nombre_referido_snapshot,'cliente_documento',v_ref.documento_referido_snapshot),
   p_evidencia=>jsonb_build_array(jsonb_build_object('tipo','OPERACION_VINCULADA','id_operacion',p_id_operacion)),
   p_referencias=>jsonb_build_array(jsonb_build_object('tipo_referencia','CLIENTE','id_cliente',v_ref.id_cliente),
     jsonb_build_object('tipo_referencia','OPERACION','id_operacion',p_id_operacion,
     'datos_snapshot',jsonb_build_object('nombre_banco',v_op.nombre_banco_cliente,'monto_deposito',v_op.monto_deposito_cliente,
       'fecha_operacion',COALESCE(v_op.fecha_pagado,v_op.fecha_deposito_cliente,v_op.fecha_registro)))));
 RETURN public.f_post_tb_compensacion_evento_enviar((v_evento->>'id')::bigint);
END;
$function$
