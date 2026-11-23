CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_revisor(p_id bigint, p_accion text DEFAULT 'CONSULTAR'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE e public.tb_compensacion_evento%ROWTYPE; ctx jsonb; actor bigint; col bigint; rol bigint; sede bigint; dia date;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF e.id IS NULL OR e.datos->>'flujo' IS DISTINCT FROM 'MARKETING_CAPTURA_V1' THEN RAISE EXCEPTION 'Caso de Marketing inexistente'; END IF;
 SELECT id,id_rol INTO actor,rol FROM public.tb_usuario WHERE auth_user_id=auth.uid();
 ctx:=public.f_private_compensacion_contexto('BONO:'||(SELECT codigo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento),'CONSULTAR');
 col:=nullif(ctx->>'id_colaborador','')::bigint;
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN
  IF rol<>3 OR (SELECT codigo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento)<>'ALERTA_TEMPRANA' OR e.estado_evento='BORRADOR' THEN RAISE EXCEPTION 'Revision exclusiva de Administracion o Jefatura de la sede'; END IF;
  dia:=(e.fecha_evento AT TIME ZONE 'America/Lima')::date;sede:=(ctx->>'id_sucursal_alcance')::bigint;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
     JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4
     WHERE a.id_colaborador=e.id_colaborador_responsable AND a.id_sucursal=sede AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date))
   OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
     JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
     WHERE a.id_colaborador=col AND a.id_sucursal=sede AND ca.codigo LIKE 'JEFE%' AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date))
   THEN RAISE EXCEPTION 'La alerta no pertenece al equipo historico de su sede'; END IF;
 END IF;
 IF p_accion<>'CONSULTAR' AND (e.id_usuario_registra=actor OR col IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable)
    OR EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador WHERE id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable) AND id_usuario=actor)) THEN RAISE EXCEPTION 'El hecho requiere un revisor independiente'; END IF;
 RETURN ctx||jsonb_build_object('id_evento',p_id,'estado_evento',e.estado_evento);
END; $function$
