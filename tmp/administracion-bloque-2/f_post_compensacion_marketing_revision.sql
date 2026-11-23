CREATE OR REPLACE FUNCTION public.f_post_compensacion_marketing_revision(p_id bigint, p_decision text, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; e public.tb_compensacion_evento%ROWTYPE; paso integer;
BEGIN
 ctx:=public.f_private_compensacion_marketing_revisor(p_id,'REVISAR');
 IF length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'Explica el motivo de revision (minimo diez caracteres)'; END IF;
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=e.periodo_imputacion) THEN RAISE EXCEPTION 'Abre el periodo en Sueldos antes de revisar'; END IF;
 PERFORM public.f_private_compensacion_pagos_periodo_editable(e.id_colaborador_beneficiario,e.periodo_imputacion);
 IF e.id_colaborador_responsable IS NOT NULL THEN PERFORM public.f_private_compensacion_pagos_periodo_editable(e.id_colaborador_responsable,e.periodo_imputacion); END IF;
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 IF p_decision='ANULADO' THEN
  IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) OR e.estado_evento NOT IN('APROBADO','PENDIENTE') THEN RAISE EXCEPTION 'Solo Administracion puede anular un caso no consolidado'; END IF;
  SELECT coalesce(max(numero_paso),0)+1 INTO paso FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
  VALUES(p_id,paso,'ANULACION','ANULADO',btrim(p_motivo),(ctx->>'id_usuario')::bigint,jsonb_build_object('estado_anterior',e.estado_evento,'importe_anterior',e.importe_aprobado,'consecuencias_enlazadas',true));
  UPDATE public.tb_compensacion_evento SET estado_evento='ANULADO',fecha_actualizacion=clock_timestamp() WHERE id=p_id;
  RETURN jsonb_build_object('id',p_id,'estado_evento','ANULADO');
 END IF;
 IF p_decision NOT IN('APROBADO','RECHAZADO') THEN RAISE EXCEPTION 'Decision invalida'; END IF;
 RETURN public.f_post_tb_compensacion_evento_resolver(p_id,p_decision,p_motivo,0,1);
END; $function$
