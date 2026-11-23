CREATE OR REPLACE FUNCTION public.f_private_asistencia_minutos_extra(p_salida_programada timestamp with time zone, p_entrada_real timestamp with time zone, p_salida_real timestamp with time zone, p_estado_dia character varying)
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
  SELECT CASE WHEN p_salida_programada IS NULL OR p_entrada_real IS NULL
    OR p_salida_real IS NULL OR p_estado_dia IS DISTINCT FROM 'COMPLETO'
    OR p_salida_real < p_entrada_real THEN 0
    ELSE GREATEST(FLOOR(EXTRACT(EPOCH FROM (
      p_salida_real - GREATEST(p_salida_programada, p_entrada_real)
    )) / 60)::integer, 0) END;
$function$
