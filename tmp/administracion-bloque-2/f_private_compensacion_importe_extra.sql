CREATE OR REPLACE FUNCTION public.f_private_compensacion_importe_extra(p_minutos integer, p_valor_minuto numeric, p_configuracion jsonb)
 RETURNS numeric
 LANGUAGE plpgsql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE v_limite integer; v_primero numeric; v_siguiente numeric;
BEGIN
  PERFORM public.f_private_compensacion_validar_configuracion_asistencia(p_configuracion);
  IF p_minutos IS NULL OR p_minutos <= 0 THEN RETURN 0; END IF;
  IF p_valor_minuto IS NULL OR p_valor_minuto <= 0 THEN
    RAISE EXCEPTION 'Las horas extra requieren valor minuto ordinario positivo';
  END IF;
  v_limite := COALESCE((p_configuracion ->> 'limite_primer_tramo')::integer, 120);
  v_primero := 1 + COALESCE((p_configuracion ->> 'recargo_primero')::numeric, 25) / 100;
  v_siguiente := 1 + COALESCE((p_configuracion ->> 'recargo_siguiente')::numeric, 35) / 100;
  RETURN ROUND(p_valor_minuto * (
    LEAST(p_minutos, v_limite) * v_primero + GREATEST(p_minutos - v_limite, 0) * v_siguiente
  ), 2);
END;
$function$
