CREATE OR REPLACE FUNCTION public.f_private_compensacion_jornada_tramos(p_id_jornada bigint)
 RETURNS TABLE(fecha_inicio date, fecha_fin date)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH fechas AS (
    SELECT DISTINCT fecha_desde FROM public.tb_compensacion_jornada_vigencia WHERE id_jornada = p_id_jornada
  )
  SELECT fecha_desde, lead(fecha_desde) OVER(ORDER BY fecha_desde) - 1 FROM fechas
  UNION ALL
  SELECT '-infinity'::date,NULL::date WHERE NOT EXISTS(SELECT 1 FROM fechas);
$function$
