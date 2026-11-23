CREATE OR REPLACE FUNCTION public.f_private_asistencia_estados_visualizacion(p_entrada_programada timestamp with time zone, p_salida_programada timestamp with time zone, p_entrada_real timestamp with time zone, p_salida_real timestamp with time zone, p_minutos_tardanza integer, p_estado_dia character varying, p_es_virtual boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
  SELECT jsonb_build_object(
    'estado_entrada', CASE
      WHEN p_es_virtual THEN 'NO_APLICA'
      WHEN p_salida_real < p_entrada_real THEN 'DATOS_INCONSISTENTES'
      WHEN p_estado_dia IN ('JUSTIFICADO','VACACIONES','LICENCIA','DESCANSO','AUSENTE','PENDIENTE') THEN p_estado_dia
      WHEN p_entrada_real IS NULL THEN 'SIN_MARCACION'
      WHEN p_entrada_programada IS NULL THEN 'SIN_HORARIO'
      WHEN COALESCE(p_minutos_tardanza,0) > 0 THEN 'TARDE'
      ELSE 'A_TIEMPO' END,
    'estado_salida', CASE
      WHEN p_es_virtual THEN 'NO_APLICA'
      WHEN p_salida_real < p_entrada_real THEN 'DATOS_INCONSISTENTES'
      WHEN p_estado_dia IN ('JUSTIFICADO','VACACIONES','LICENCIA','DESCANSO','AUSENTE','PENDIENTE') THEN p_estado_dia
      WHEN p_salida_real IS NULL THEN 'SIN_MARCACION'
      WHEN p_salida_programada IS NULL THEN 'SIN_HORARIO'
      WHEN p_salida_real < p_salida_programada THEN 'ANTICIPADA'
      ELSE 'A_TIEMPO' END);
$function$
