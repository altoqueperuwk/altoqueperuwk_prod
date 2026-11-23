CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_cuota(p_id bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
 ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'CONSULTAR',false);
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN
   RAISE EXCEPTION 'Solo administración puede consultar la revisión de cuota TikTok'; END IF;
 SELECT jsonb_build_object('requiere_cuota',j->'requiere_cuota','revision',j->'revision_cuota','motivo',j->'motivo')
 INTO resultado FROM public.f_private_compensacion_tiktok_clientes(
   (SELECT id_colaborador_beneficiario FROM public.tb_compensacion_evento WHERE id=p_id)) j
 WHERE (j->>'id_evento')::bigint=p_id;
 IF resultado IS NULL THEN RAISE EXCEPTION 'Selecciona un registro automático TikTok con cliente y evidencia existentes'; END IF;
 RETURN resultado;
END;
$function$
