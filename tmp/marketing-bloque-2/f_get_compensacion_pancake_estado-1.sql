CREATE OR REPLACE FUNCTION public.f_get_compensacion_pancake_estado(p_mes date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
BEGIN
 PERFORM public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF p_mes IS NULL OR p_mes<>date_trunc('month',p_mes)::date THEN RAISE EXCEPTION 'Periodo mensual obligatorio'; END IF;
 RETURN jsonb_build_object('periodo',p_mes,'estado',CASE
 WHEN NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes) THEN 'SIN_FUENTE'
 WHEN NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND certificacion IS NOT NULL) THEN 'EN_REVISION'
 ELSE 'CERTIFICADA' END);
END $function$
