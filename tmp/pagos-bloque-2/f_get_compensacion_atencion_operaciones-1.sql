CREATE OR REPLACE FUNCTION public.f_get_compensacion_atencion_operaciones(p_codigo text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$ SELECT public.f_get_compensacion_atencion_operaciones(p_codigo,NULL::text); $function$
