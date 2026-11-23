CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_avisar(p_id bigint)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE e public.tb_compensacion_evento%ROWTYPE; jefe record; paso integer;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 IF e.estado_evento<>'PENDIENTE' OR (SELECT codigo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento)<>'ALERTA_TEMPRANA' THEN RETURN; END IF;
 FOR jefe IN SELECT DISTINCT c.id FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo LIKE 'JEFE%'
 JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=3
 JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
 WHERE a.id_sucursal=e.id_sucursal_origen AND (e.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
 LOOP
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_revision WHERE id_evento=e.id AND etapa='AVISO_JEFATURA' AND datos_decision->>'id_colaborador_destino'=jefe.id::text) THEN
   SELECT coalesce(max(numero_paso),0)+1 INTO paso FROM public.tb_compensacion_evento_revision WHERE id_evento=e.id;
   INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
   VALUES(e.id,paso,'AVISO_JEFATURA','ENVIADO','Alerta disponible en la bandeja de Jefatura',e.id_usuario_registra,jsonb_build_object('id_colaborador_destino',jefe.id,'canal','BANDEJA_INTERNA','fecha',clock_timestamp()));
  END IF;
 END LOOP;
END; $function$
