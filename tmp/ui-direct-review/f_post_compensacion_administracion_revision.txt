CREATE OR REPLACE FUNCTION public.f_post_compensacion_administracion_revision(p_id bigint, p_version text, p_accion text, p_motivo text, p_base numeric DEFAULT NULL::numeric, p_cantidad numeric DEFAULT NULL::numeric, p_chats_revisados boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE antes jsonb; actual jsonb; v_periodo date; tipo text; accion text:=upper(btrim(p_accion));
BEGIN
 antes:=public.f_private_compensacion_administracion_revision(p_id);
 IF length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'Explica el motivo de la decision (minimo diez caracteres)'; END IF;
 SELECT periodo_imputacion INTO v_periodo FROM public.tb_compensacion_evento WHERE id=p_id;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=v_periodo ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 -- Mantener estable la fuente operativa mientras se registra la decision.
 PERFORM r.id FROM public.tb_compensacion_evento_referencia r WHERE r.id_evento=p_id ORDER BY r.id FOR SHARE;
 PERFORM o.id FROM public.tb_operacion_proceso o WHERE coalesce(o.id_operacion_padre,o.id) IN(
  SELECT coalesce(s.id_operacion_padre,s.id) FROM public.tb_compensacion_evento_referencia r JOIN public.tb_operacion_proceso s ON s.id=r.id_operacion WHERE r.id_evento=p_id)
 ORDER BY o.id FOR SHARE;
 PERFORM c.id FROM public.tb_operacion_caja c WHERE c.id_operacion_proceso IN(
  SELECT coalesce(s.id_operacion_padre,s.id) FROM public.tb_compensacion_evento_referencia r JOIN public.tb_operacion_proceso s ON s.id=r.id_operacion WHERE r.id_evento=p_id)
 ORDER BY c.id FOR SHARE;
 actual:=public.f_private_compensacion_administracion_revision(p_id);
 IF p_version IS NULL OR actual->>'version' IS DISTINCT FROM p_version OR actual->>'version' IS DISTINCT FROM antes->>'version' THEN RAISE EXCEPTION 'El expediente o su operacion cambiaron; actualiza el detalle antes de decidir'; END IF;
 IF (accion='APROBADO' AND NOT(actual->>'puede_aprobar')::boolean) OR
  (accion='RECHAZADO' AND NOT(actual->>'puede_revisar')::boolean) OR
  (accion='OBSERVADO' AND NOT(actual->>'puede_observar')::boolean) OR
  (accion='ANULADO' AND NOT(actual->>'puede_anular')::boolean) THEN
  RAISE EXCEPTION '%',coalesce(nullif(actual->>'motivo',''),'El expediente no admite esta decision'); END IF;
 SELECT t.codigo INTO tipo FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id=p_id;
 IF accion='APROBADO' AND actual->>'estado'<>'PENDIENTE' THEN RAISE EXCEPTION 'La propuesta ya fue aprobada; comprueba su implementacion por el flujo especifico'; END IF;
 IF accion='APROBADO' AND tipo='META_SEDE_SAFETYPAY' THEN RETURN public.f_post_compensacion_meta_jefatura_resolver(p_id,p_motivo,NULL,NULL,p_chats_revisados); END IF;
 IF accion IN('APROBADO','RECHAZADO') THEN RETURN public.f_post_tb_compensacion_evento_resolver(p_id,accion::varchar,p_motivo,p_base,p_cantidad); END IF;
 IF accion='OBSERVADO' THEN RETURN public.f_post_tb_compensacion_evento_observar(p_id,p_motivo); END IF;
 IF accion='ANULADO' THEN RETURN public.f_post_tb_compensacion_evento_anular(p_id,p_motivo); END IF;
 RAISE EXCEPTION 'Decision no valida';
END; $function$
