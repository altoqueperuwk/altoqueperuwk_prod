-- Reversión administrativa, sin borrar snapshots ni referencias append-only.
-- Depende de 18, 19, 27 y 28. Sin cambios estructurales de tablas.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_revertir(
  p_id bigint, p_version timestamptz, p_motivo text
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public,auth
AS $$
DECLARE
 v_ctx jsonb; v_ref public.tb_compensacion_referido%ROWTYPE;
 v_event public.tb_compensacion_evento%ROWTYPE; v_ids bigint[]; v_actual bigint[]; v_actor bigint; v_count integer:=0;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','REVISAR');
 IF NOT COALESCE((v_ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'Solo el administrador puede revertir referidos'; END IF;
 IF NULLIF(btrim(p_motivo),'') IS NULL OR length(btrim(p_motivo))>2000 THEN RAISE EXCEPTION 'Indica el motivo de la reversión (hasta 2000 caracteres)'; END IF;
 v_actor:=(v_ctx->>'id_usuario')::bigint;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
 IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
 SELECT array_agg(id ORDER BY id) INTO v_ids FROM public.tb_compensacion_evento
 WHERE id=v_ref.id_evento OR datos->>'id_referido'=p_id::text;
 -- Orden compartido con Cierres y resoluciones: periodos -> eventos -> referido.
 PERFORM p.id FROM public.tb_compensacion_periodo p WHERE p.periodo IN
   (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=ANY(v_ids)) ORDER BY p.id FOR UPDATE;
 PERFORM e.id FROM public.tb_compensacion_evento e WHERE id=ANY(v_ids) ORDER BY e.id FOR UPDATE;
 SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
 SELECT array_agg(id ORDER BY id) INTO v_actual FROM public.tb_compensacion_evento
 WHERE id=v_ref.id_evento OR datos->>'id_referido'=p_id::text;
 IF v_actual IS DISTINCT FROM v_ids THEN RAISE EXCEPTION 'El referido cambió. Actualiza la lista e intenta nuevamente'; END IF;
 PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'REVISAR',false);
 SELECT * INTO v_event FROM public.tb_compensacion_evento WHERE id=v_ref.id_evento;
 IF p_version IS NULL OR p_version IS DISTINCT FROM v_event.fecha_actualizacion THEN RAISE EXCEPTION 'El referido cambió. Actualiza la lista e intenta nuevamente'; END IF;
 IF v_ref.estado_referido<>'VALIDADO' OR v_event.estado_evento<>'APROBADO' THEN RAISE EXCEPTION 'Solo se puede revertir un referido validado y no liquidado'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.id=ANY(v_ids) AND e.estado_evento='LIQUIDADO')
   OR EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_periodo p ON p.periodo=e.periodo_imputacion
     WHERE e.id=ANY(v_ids) AND p.estado_periodo IN ('APROBADO','CERRADO'))
   OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion_detalle d JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion
     WHERE d.id_evento=ANY(v_ids) AND l.estado_liquidacion NOT IN ('REEMPLAZADA','ANULADA')) THEN
   RAISE EXCEPTION 'El referido tiene una liquidación vigente o un periodo aprobado/cerrado; requiere un ajuste, no una reversión';
 END IF;
 FOR v_event IN SELECT * FROM public.tb_compensacion_evento WHERE id=ANY(v_ids) AND estado_evento='APROBADO' ORDER BY id LOOP
   INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
   SELECT v_event.id,COALESCE(max(numero_paso),0)+1,'ADMIN_REFERIDO_REVERSION','OBSERVADO',btrim(p_motivo),v_actor,
     jsonb_build_object('accion','REVERTIR_VALIDACION','anterior',to_jsonb(v_event),'nuevo_estado','PENDIENTE',
       'operaciones',COALESCE((SELECT jsonb_agg(to_jsonb(ro)) FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_evento=v_event.id),'[]'::jsonb))
   FROM public.tb_compensacion_evento_revision WHERE id_evento=v_event.id;
   UPDATE public.tb_compensacion_evento SET estado_evento='PENDIENTE',id_regla_aplicada=NULL,base_calculo=NULL,
     cantidad=NULL,tarifa_aplicada=NULL,importe_aprobado=NULL,fecha_actualizacion=clock_timestamp() WHERE id=v_event.id;
   v_count:=v_count+1;
 END LOOP;
 UPDATE public.tb_compensacion_referido SET estado_referido='PENDIENTE',fecha_actualizacion=clock_timestamp() WHERE id=p_id;
 RETURN jsonb_build_object('id',p_id,'estado_referido','PENDIENTE','validaciones_revertidas',v_count);
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_referido_revertir(bigint,timestamptz,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_referido_revertir(bigint,timestamptz,text) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN ('f_post_compensacion_referido_revertir')
ORDER BY n.nspname,p.proname;
