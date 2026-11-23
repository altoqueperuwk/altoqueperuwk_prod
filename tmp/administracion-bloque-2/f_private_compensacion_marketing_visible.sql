CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_visible(p_id bigint, p_ctx jsonb)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
BEGIN
 IF coalesce((p_ctx->>'es_super_admin')::boolean,false) OR EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.id=p_id AND e.id_colaborador_beneficiario=nullif(p_ctx->>'id_colaborador','')::bigint) THEN RETURN true; END IF;
 PERFORM public.f_private_compensacion_marketing_revisor(p_id);RETURN true;
EXCEPTION WHEN raise_exception THEN RETURN false;
END; $function$
