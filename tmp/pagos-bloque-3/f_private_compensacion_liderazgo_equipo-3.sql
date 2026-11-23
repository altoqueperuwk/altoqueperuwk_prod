CREATE OR REPLACE FUNCTION public.f_private_compensacion_liderazgo_equipo(p_mes date, p_id_jefe bigint, p_hasta date DEFAULT NULL::date)
 RETURNS TABLE(id bigint, nombre_completo text, numero_documento text, fecha_desde date, fecha_hasta date, id_asignacion bigint)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  WITH limite AS (
    SELECT date_trunc('month',p_mes)::date inicio,
      least(coalesce(p_hasta,(date_trunc('month',p_mes)+interval '1 month - 1 day')::date),
        (date_trunc('month',p_mes)+interval '1 month - 1 day')::date) corte
  ), jefe AS (
    SELECT a.*,greatest(a.fecha_inicio,c.fecha_ingreso) inicio_laboral,c.fecha_cese
    FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
    JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    CROSS JOIN limite l
    WHERE a.id_colaborador=p_id_jefe AND a.fecha_inicio<=l.corte AND c.fecha_ingreso<=l.corte
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=l.corte) AND (c.fecha_cese IS NULL OR c.fecha_cese>=l.corte)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
  )
  SELECT DISTINCT ON(c.id) c.id,c.nombre_completo::text,c.numero_documento::text,
    greatest(l.inicio,j.inicio_laboral,a.fecha_inicio,c.fecha_ingreso,eq.fecha_desde),
    least(j.fecha_fin,j.fecha_cese,a.fecha_fin,c.fecha_cese,eq.fecha_hasta),a.id
  FROM public.tb_compensacion_asignacion a
  JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador
  JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
  JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
  JOIN public.tb_compensacion_equipo_liderazgo eq ON eq.id_subordinado=c.id AND eq.id_jefe=p_id_jefe
  CROSS JOIN jefe j
  CROSS JOIN limite l
  WHERE eq.fecha_desde<=l.corte AND (eq.fecha_hasta IS NULL OR eq.fecha_hasta>=l.corte)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_equipo_liderazgo posterior
      WHERE posterior.id_subordinado=eq.id_subordinado AND posterior.fecha_desde>eq.fecha_desde AND posterior.fecha_desde<=l.corte)
    AND EXISTS(SELECT 1 FROM public.tb_estado ec WHERE ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO')
    AND c.id<>p_id_jefe AND a.fecha_inicio<=l.corte AND c.fecha_ingreso<=l.corte
    AND (a.fecha_fin IS NULL OR a.fecha_fin>=l.corte) AND (c.fecha_cese IS NULL OR c.fecha_cese>=l.corte)
  ORDER BY c.id,a.fecha_inicio DESC,a.id DESC;
$function$
