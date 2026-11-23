CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_resolver(p_cliente bigint, p_colaborador bigint, p_version text, p_decision text, p_motivo text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$ SELECT public.f_post_compensacion_captacion_resolver_concepto(p_cliente,p_colaborador,'COMISION_REGISTRO_EFECTIVIZACION',p_version,p_decision,p_motivo); $function$
