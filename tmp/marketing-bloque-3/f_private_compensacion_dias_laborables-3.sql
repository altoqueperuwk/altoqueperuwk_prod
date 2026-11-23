CREATE OR REPLACE FUNCTION public.f_private_compensacion_dias_laborables(p_fecha_inicio date, p_fecha_fin date, p_dias_semana smallint[])
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
  SELECT COUNT(*)::integer
  FROM generate_series(p_fecha_inicio::timestamp, p_fecha_fin::timestamp, INTERVAL '1 day') dia
  WHERE EXTRACT(isodow FROM dia)::smallint = ANY(p_dias_semana);
$function$
