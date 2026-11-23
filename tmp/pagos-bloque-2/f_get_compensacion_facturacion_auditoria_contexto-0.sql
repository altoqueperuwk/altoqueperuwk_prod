CREATE OR REPLACE FUNCTION public.f_get_compensacion_facturacion_auditoria_contexto()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR');
$function$
