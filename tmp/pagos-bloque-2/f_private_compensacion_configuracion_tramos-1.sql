CREATE OR REPLACE FUNCTION public.f_private_compensacion_configuracion_tramos(p_id_plan bigint)
 RETURNS TABLE(id bigint, numero_version integer, fecha_inicio date, fecha_fin date)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH guardados AS (
    SELECT DISTINCT ON (ce.fecha_desde) ce.*
    FROM public.tb_compensacion_configuracion_efectiva ce
    WHERE ce.id_plan = p_id_plan
    ORDER BY ce.fecha_desde, ce.id DESC
  ), limites AS (
    SELECT g.*, lead(g.fecha_desde) OVER (ORDER BY g.fecha_desde) - 1 AS hasta
    FROM guardados g
  ), primero AS (SELECT min(fecha_desde) AS desde FROM guardados)
  SELECT l.id_plan_version_origen, pv.numero_version, l.fecha_desde, l.hasta
  FROM limites l JOIN public.tb_compensacion_plan_version pv ON pv.id = l.id_plan_version_origen
  UNION ALL
  SELECT pv.id, pv.numero_version, pv.fecha_inicio,
    CASE WHEN pr.desde IS NULL THEN pv.fecha_fin
         ELSE LEAST(COALESCE(pv.fecha_fin, pr.desde - 1), pr.desde - 1) END
  FROM public.tb_compensacion_plan_version pv CROSS JOIN primero pr
  WHERE pv.id_plan = p_id_plan AND pv.estado_version = 'PUBLICADA'
    AND (pr.desde IS NULL OR pv.fecha_inicio < pr.desde);
$function$
