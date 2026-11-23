CREATE OR REPLACE FUNCTION public.f_post_compensacion_facturacion_auditoria_reabrir(p_id bigint, p_version timestamp with time zone, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; mes date; paso integer;
BEGIN
 ctx:=public.f_private_compensacion_facturacion_auditoria_contexto('REVISAR');
 IF NOT coalesce((ctx->>'es_admin')::boolean,false) OR nullif(btrim(p_motivo),'') IS NULL THEN
   RAISE EXCEPTION 'Solo Administracion reabre con motivo obligatorio'; END IF;
 SELECT periodo_imputacion INTO mes FROM public.tb_compensacion_evento WHERE id=p_id;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=mes ORDER BY id FOR UPDATE;
 SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 IF ev.id IS NULL OR ev.datos->>'flujo' IS DISTINCT FROM 'FACTURACION_AUDITORIA_V1' OR ev.estado_evento<>'APROBADO' THEN
   RAISE EXCEPTION 'Solo se reabre una auditoria aprobada no liquidada'; END IF;
 IF p_version IS NULL OR p_version IS DISTINCT FROM ev.fecha_actualizacion THEN RAISE EXCEPTION 'El reporte cambio; actualiza el listado'; END IF;
 IF ev.id_usuario_registra=(ctx->>'id_usuario')::bigint OR (ctx->>'id_colaborador')::bigint IN(ev.id_colaborador_beneficiario,ev.id_colaborador_responsable) THEN
   RAISE EXCEPTION 'La revision debe ser independiente del reportante y beneficiario'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=mes AND estado_periodo IN('APROBADO','CERRADO')) OR EXISTS(
   SELECT 1 FROM public.tb_compensacion_liquidacion l JOIN public.tb_compensacion_periodo p ON p.id=l.id_periodo
   WHERE p.periodo=mes AND l.id_colaborador=ev.id_colaborador_beneficiario AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN
   RAISE EXCEPTION 'El periodo esta consolidado; corresponde ajuste autorizado'; END IF;
 SELECT coalesce(max(numero_paso),0)+1 INTO paso FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
 INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
 VALUES(p_id,paso,'ADMIN_FACTURACION','OBSERVADO',btrim(p_motivo),(ctx->>'id_usuario')::bigint,
   jsonb_build_object('accion','REAPERTURA','importe_aprobado_anterior',ev.importe_aprobado,'estado_anterior',ev.estado_evento));
 UPDATE public.tb_compensacion_evento SET estado_evento='PENDIENTE',importe_aprobado=NULL,id_regla_aplicada=NULL,
   base_calculo=NULL,cantidad=NULL,tarifa_aplicada=NULL,fecha_actualizacion=clock_timestamp() WHERE id=p_id;
 RETURN (SELECT to_jsonb(e) FROM public.tb_compensacion_evento e WHERE id=p_id);
END;
$function$
