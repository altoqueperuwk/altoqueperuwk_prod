CREATE OR REPLACE FUNCTION public.f_post_compensacion_marketing_captura(p_tipo text, p_valores jsonb, p_clave uuid, p_enviar boolean DEFAULT true, p_id bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$ DECLARE r jsonb; BEGIN
 r:=public.f_private_compensacion_marketing_captura_base(p_tipo,p_valores,p_clave,p_enviar,p_id);
 IF p_tipo='ALERTA_TEMPRANA' AND p_enviar THEN PERFORM public.f_private_compensacion_marketing_avisar((r->>'id')::bigint); END IF;
 RETURN r; END; $function$
