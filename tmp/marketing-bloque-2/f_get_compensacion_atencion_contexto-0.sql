CREATE OR REPLACE FUNCTION public.f_get_compensacion_atencion_contexto()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$ SELECT public.f_private_compensacion_atencion_contexto(); $function$
