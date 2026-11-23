CREATE OR REPLACE FUNCTION public.f_private_compensacion_calendario_asignacion(p_id_asignacion bigint, p_fecha date)
 RETURNS date[]
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE((
    SELECT public.f_private_compensacion_fechas_no_laborables(r.configuracion)
    FROM public.tb_compensacion_asignacion a
    CROSS JOIN LATERAL public.f_private_compensacion_reglas_fecha(a.id_plan, p_fecha) r
    JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto AND co.categoria = 'SUELDO'
    JOIN public.tb_estado e ON e.id = r.id_estado AND UPPER(e.nombre) = 'ACTIVO'
    WHERE a.id = p_id_asignacion
      AND (r.id_cargo IS NULL OR r.id_cargo = a.id_cargo)
      AND (r.id_sucursal IS NULL OR r.id_sucursal = a.id_sucursal)
    ORDER BY ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
      r.prioridad DESC, r.id DESC LIMIT 1
  ), ARRAY[]::date[]);
$function$
