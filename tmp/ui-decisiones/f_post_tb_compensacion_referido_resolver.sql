CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_referido_resolver(p_id bigint, p_decision character varying, p_id_operacion bigint DEFAULT NULL::bigint, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_referido public.tb_compensacion_referido%ROWTYPE; v_contexto jsonb; v_resultado jsonb;
 v_periodo_original date; v_periodo_operacion date; v_fecha_operacion timestamptz;
BEGIN
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id;
  IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  SELECT periodo_imputacion INTO v_periodo_original FROM public.tb_compensacion_evento WHERE id=v_referido.id_evento;
  IF upper(btrim(p_decision))='APROBADO' THEN
    SELECT COALESCE(fecha_pagado,fecha_deposito_cliente,fecha_registro) INTO v_fecha_operacion FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
    v_periodo_operacion:=date_trunc('month',v_fecha_operacion AT TIME ZONE 'America/Lima')::date;
  END IF;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo IN (v_periodo_original,v_periodo_operacion) ORDER BY id FOR UPDATE;
  -- Orden consistente con Cierres: periodo -> evento -> referido -> operacion.
  v_contexto:=public.f_private_compensacion_evento_validar_alcance(v_referido.id_evento,
    CASE WHEN upper(btrim(p_decision))='APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,true);
  SELECT * INTO v_referido FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
  IF v_referido.estado_referido<>'PENDIENTE' OR v_contexto->>'estado_evento'<>'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver referidos pendientes y enviados';
  END IF;
  IF upper(btrim(p_decision))='APROBADO' THEN
    IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'Debe indicar la primera operacion elegible para aprobar'; END IF;
    IF v_fecha_operacion IS NULL THEN RAISE EXCEPTION 'La operacion indicada no existe o no tiene fecha'; END IF;
    IF v_periodo_original IS DISTINCT FROM (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=v_referido.id_evento) THEN RAISE EXCEPTION 'El periodo cambio. Intenta nuevamente'; END IF;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=v_periodo_original AND estado_periodo='CERRADO') THEN RAISE EXCEPTION 'El periodo original ya se encuentra cerrado'; END IF;
    PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
    IF v_fecha_operacion IS DISTINCT FROM (SELECT COALESCE(fecha_pagado,fecha_deposito_cliente,fecha_registro) FROM public.tb_operacion_proceso WHERE id=p_id_operacion) THEN RAISE EXCEPTION 'La fecha de operacion cambio. Intenta nuevamente'; END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('REFERIDO:OPERACION:'||p_id_operacion,0));
    IF NOT EXISTS(SELECT 1 FROM public.f_private_compensacion_referido_coincidencias(p_id) j WHERE (j->>'id')::bigint=p_id_operacion) THEN
      RAISE EXCEPTION 'No coincide: requiere DNI, monto, banco y efectivizacion pagada al 1%% dentro de los siete dias posteriores al registro'; END IF;
    UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('flujo_referido','MATCH_7_DIAS_V2') WHERE id=v_referido.id_evento;
    -- Solo pendientes: la referencia y la tarifa capturada permanecen intactas.
    UPDATE public.tb_compensacion_evento SET fecha_evento=v_fecha_operacion,periodo_imputacion=v_periodo_operacion
    WHERE id=v_referido.id_evento;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=v_referido.id_evento AND id_operacion IS NOT NULL AND id_operacion<>p_id_operacion) THEN
      RAISE EXCEPTION 'El referido ya tiene una operacion vinculada';
    END IF;
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,id_usuario)
    VALUES(v_referido.id_evento,'OPERACION',p_id_operacion,(v_contexto->>'id_usuario')::bigint)
    ON CONFLICT (id_evento,id_operacion) WHERE id_operacion IS NOT NULL DO NOTHING;
    v_resultado:=public.f_post_tb_compensacion_evento_resolver(v_referido.id_evento,'APROBADO',p_comentario,
      (SELECT monto_deposito_cliente FROM public.tb_operacion_proceso WHERE id=p_id_operacion),1);
  ELSE
    v_resultado:=public.f_post_tb_compensacion_evento_resolver(v_referido.id_evento,p_decision,p_comentario);
  END IF;
  RETURN v_resultado||jsonb_build_object('id_referido',p_id,'id_operacion',p_id_operacion);
END;
$function$
