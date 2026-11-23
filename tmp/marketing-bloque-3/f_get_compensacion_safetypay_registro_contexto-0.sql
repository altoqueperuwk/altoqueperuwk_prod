CREATE OR REPLACE FUNCTION public.f_get_compensacion_safetypay_registro_contexto()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
  SELECT jsonb_build_object('comunidades',public.f_private_compensacion_safetypay_registro_configuracion()->'comunidades');
$function$
