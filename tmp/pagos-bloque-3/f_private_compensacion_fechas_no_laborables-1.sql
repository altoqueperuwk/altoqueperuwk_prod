CREATE OR REPLACE FUNCTION public.f_private_compensacion_fechas_no_laborables(p_configuracion jsonb)
 RETURNS date[]
 LANGUAGE plpgsql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE v_fecha jsonb; v_texto text; v_fechas date[] := ARRAY[]::date[];
BEGIN
  IF NOT COALESCE(p_configuracion ? 'fechas_no_laborables', false) THEN RETURN v_fechas; END IF;
  IF jsonb_typeof(p_configuracion -> 'fechas_no_laborables') IS DISTINCT FROM 'array' THEN
    RAISE EXCEPTION 'fechas_no_laborables debe ser un arreglo de fechas YYYY-MM-DD';
  END IF;
  FOR v_fecha IN SELECT value FROM jsonb_array_elements(p_configuracion -> 'fechas_no_laborables') LOOP
    v_texto := v_fecha #>> '{}';
    IF jsonb_typeof(v_fecha) <> 'string' OR v_texto !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN
      RAISE EXCEPTION 'Fecha no laborable invalida: %', v_fecha;
    END IF;
    BEGIN v_fechas := array_append(v_fechas, v_texto::date);
    EXCEPTION WHEN datetime_field_overflow OR invalid_datetime_format THEN
      RAISE EXCEPTION 'Fecha no laborable inexistente: %', v_texto;
    END;
  END LOOP;
  RETURN ARRAY(SELECT DISTINCT fecha FROM unnest(v_fechas) fecha ORDER BY fecha);
END;
$function$
