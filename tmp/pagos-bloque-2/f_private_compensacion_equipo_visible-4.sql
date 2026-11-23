CREATE OR REPLACE FUNCTION public.f_private_compensacion_equipo_visible(p_contexto jsonb, p_colaborador bigint, p_fecha date, p_incluir_propio boolean DEFAULT true)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT CASE WHEN NOT EXISTS (
    SELECT 1 FROM public.tb_usuario u WHERE u.id=(p_contexto->>'id_usuario')::bigint
      AND u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false)
  ) THEN true ELSE coalesce((
    (p_incluir_propio AND p_colaborador=(p_contexto->>'id_colaborador')::bigint)
    OR (p_colaborador IS DISTINCT FROM (p_contexto->>'id_colaborador')::bigint
      AND EXISTS (
        SELECT 1 FROM public.tb_compensacion_equipo_liderazgo eq
        JOIN public.tb_compensacion_colaborador c ON c.id=eq.id_subordinado
        JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
        WHERE eq.id_jefe=(p_contexto->>'id_colaborador')::bigint
          AND eq.id_subordinado=p_colaborador AND eq.fecha_desde<=p_fecha
          AND (eq.fecha_hasta IS NULL OR eq.fecha_hasta>=p_fecha)
          AND c.fecha_ingreso<=p_fecha AND (c.fecha_cese IS NULL OR c.fecha_cese>=p_fecha)
          AND NOT EXISTS (SELECT 1 FROM public.tb_compensacion_equipo_liderazgo posterior
            WHERE posterior.id_subordinado=eq.id_subordinado AND posterior.fecha_desde>eq.fecha_desde
              AND posterior.fecha_desde<=p_fecha)
          AND EXISTS (SELECT 1 FROM public.tb_compensacion_asignacion a
            JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
            JOIN public.tb_compensacion_cargo cargo ON cargo.id=a.id_cargo AND cargo.codigo<>'JEFE_TIENDA'
            WHERE a.id_colaborador=c.id AND a.fecha_inicio<=p_fecha
              AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_fecha))
          AND EXISTS (SELECT 1 FROM public.tb_compensacion_asignacion a
            JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
            JOIN public.tb_compensacion_cargo cargo ON cargo.id=a.id_cargo AND cargo.codigo='JEFE_TIENDA'
            WHERE a.id_colaborador=eq.id_jefe AND a.fecha_inicio<=p_fecha
              AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_fecha))
      ))),false) END;
$function$
