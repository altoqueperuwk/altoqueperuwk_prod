CREATE OR REPLACE FUNCTION public.f_private_asistencia_minutos_tardanza(p_entrada_programada timestamp with time zone, p_entrada_real timestamp with time zone, p_minutos_tolerancia integer)
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
  SELECT CASE
    WHEN p_entrada_programada IS NULL OR p_entrada_real IS NULL THEN 0
    WHEN p_entrada_real <= p_entrada_programada
      + INTERVAL '5 minutes' THEN 0
    ELSE GREATEST(
      FLOOR(EXTRACT(EPOCH FROM (p_entrada_real - p_entrada_programada)) / 60)::integer,
      0
    )
  END;
$function$
