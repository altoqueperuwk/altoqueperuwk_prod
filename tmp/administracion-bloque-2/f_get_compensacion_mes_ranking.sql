CREATE OR REPLACE FUNCTION public.f_get_compensacion_mes_ranking(p_mes date, p_criterio text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
BEGIN PERFORM public.f_private_compensacion_pancake_actor();
 RETURN public.f_private_compensacion_mes_ranking(p_mes,p_criterio); END $function$
