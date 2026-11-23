CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
  SELECT nullif(upper(regexp_replace(btrim(coalesce(p_codigo,'')),'[[:space:]]+','','g')),'');
$function$
