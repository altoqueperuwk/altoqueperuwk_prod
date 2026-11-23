CREATE OR REPLACE FUNCTION public.f_private_compensacion_dias_programados(p_inicio date, p_fin date, p_dias smallint[], p_excluidos date[])
 RETURNS integer
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
  SELECT COUNT(*)::integer
  FROM generate_series(p_inicio::timestamp, p_fin::timestamp, INTERVAL '1 day') d
  WHERE EXTRACT(isodow FROM d)::smallint = ANY(p_dias)
    AND NOT (d::date = ANY(COALESCE(p_excluidos, ARRAY[]::date[])));
$function$
