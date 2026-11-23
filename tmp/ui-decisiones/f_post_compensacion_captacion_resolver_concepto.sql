CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_resolver_concepto(p_cliente bigint, p_colaborador bigint, p_concepto text, p_version text, p_decision text, p_motivo text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE j jsonb; fuente jsonb; revision jsonb; periodo_pago date;
BEGIN
 j:=public.f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto);
 IF p_decision IS NULL OR p_decision NOT IN('APROBADO','RECHAZADO') THEN RAISE EXCEPTION 'Decision invalida'; END IF;
 -- Confirmacion simple: registra la accion sin exigir una nota escrita por el usuario.
 p_motivo:=coalesce(nullif(btrim(p_motivo),''),CASE WHEN p_decision='APROBADO' THEN 'Aprobado mediante confirmacion administrativa' ELSE 'Rechazado mediante confirmacion administrativa' END);
 IF length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'Indica el motivo de la decision (minimo diez caracteres)'; END IF;
 periodo_pago:=date_trunc('month',(j->>'fecha_efectiva')::timestamptz AT TIME ZONE 'America/Lima')::date;
 PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=periodo_pago ORDER BY id FOR UPDATE;
 PERFORM id FROM public.tb_cliente WHERE id=p_cliente FOR UPDATE;
 PERFORM id FROM public.tb_operacion_proceso WHERE id_cliente=p_cliente OR id_operacion_padre=(j->>'id_operacion')::bigint ORDER BY id FOR SHARE;
 PERFORM id FROM public.tb_compensacion_regla WHERE id=(j->>'id_regla')::bigint FOR SHARE;
 j:=public.f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto);
 IF p_version IS NULL OR p_version IS DISTINCT FROM j->>'revision_version' THEN RAISE EXCEPTION 'La captacion o su operacion cambiaron; actualiza antes de decidir'; END IF;
 IF NOT coalesce((j->>'puede_resolver')::boolean,false) THEN RAISE EXCEPTION '%',coalesce(nullif(j->>'bloqueo_revision',''),'La captacion ya fue resuelta o no admite decision'); END IF;
 fuente:=public.f_private_compensacion_captacion_fuente_concepto(p_cliente,p_colaborador,p_concepto);
 INSERT INTO public.tb_compensacion_captacion_revision(id_cliente,id_colaborador,concepto_codigo,decision,motivo,huella,fuente_snapshot,id_usuario_revisa)
 VALUES(p_cliente,p_colaborador,p_concepto,p_decision,btrim(p_motivo),public.f_private_compensacion_captacion_huella(fuente),fuente,(SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()));
 PERFORM public.f_private_compensacion_seguimiento_encolar(periodo_pago,'Decision administrativa de captacion');
 RETURN public.f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto);
END; $function$
