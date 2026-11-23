CREATE OR REPLACE FUNCTION public.f_private_compensacion_mes_premio_guard()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE ev record; codigo text; BEGIN
 IF TG_OP='UPDATE' AND OLD.id_tipo_evento IS DISTINCT FROM NEW.id_tipo_evento AND EXISTS(
 SELECT 1 FROM public.tb_compensacion_evento_tipo t WHERE t.id=OLD.id_tipo_evento AND t.codigo IN('COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES')) THEN
 RAISE EXCEPTION 'No se cambia el tipo de un premio mensual'; END IF;
 IF TG_OP='DELETE' THEN ev:=OLD; ELSE ev:=NEW; END IF;
 SELECT codigo_tipo.codigo INTO codigo FROM public.tb_compensacion_evento_tipo codigo_tipo WHERE id=ev.id_tipo_evento;
 IF codigo NOT IN('COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES') THEN
 IF TG_OP='DELETE' THEN RETURN OLD; ELSE RETURN NEW; END IF; END IF;
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'Premio mensual inmutable'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_mes_premio p JOIN public.tb_compensacion_mes_adjudicacion a ON a.id=p.id_adjudicacion
 WHERE a.id=nullif(ev.datos->>'id_adjudicacion','')::bigint AND a.periodo=ev.periodo_imputacion
 AND p.id_colaborador=ev.id_colaborador_beneficiario AND ev.importe_aprobado=p.centimos/100.0
 AND codigo=CASE a.criterio WHEN 'ATENCIONES' THEN 'COLABORADOR_MES_ATENCIONES' ELSE 'COLABORADOR_MES_CALIFICACIONES' END
 AND ev.clave_origen='COLABORADOR_MES_79:'||a.id||':'||p.id_colaborador) THEN
 RAISE EXCEPTION 'Usa adjudicación mensual certificada; no premio manual'; END IF;
 IF TG_OP='UPDATE' AND ((to_jsonb(OLD)-'estado_evento'-'fecha_actualizacion') IS DISTINCT FROM (to_jsonb(NEW)-'estado_evento'-'fecha_actualizacion')
 OR (OLD.estado_evento IS DISTINCT FROM NEW.estado_evento AND NOT(OLD.estado_evento='APROBADO' AND NEW.estado_evento='LIQUIDADO'))) THEN
 RAISE EXCEPTION 'Premio sellado; corrección mediante ajuste auditado'; END IF;
 RETURN NEW;
END $function$
