CREATE OR REPLACE FUNCTION public.f_private_compensacion_validar_configuracion_asistencia(p_configuracion jsonb)
 RETURNS void
 LANGUAGE plpgsql
 IMMUTABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog'
AS $function$
DECLARE v_clave text; v_valor numeric;
BEGIN
  IF p_configuracion IS NOT NULL AND jsonb_typeof(p_configuracion) <> 'object' THEN
    RAISE EXCEPTION 'La configuracion de regla debe ser un objeto JSON';
  END IF;
  PERFORM public.f_private_compensacion_fechas_no_laborables(p_configuracion);
  IF p_configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS' THEN
    IF p_configuracion ->> 'fuente_asistencia' IS DISTINCT FROM 'MINUTOS_EXTRA' THEN
      RAISE EXCEPTION 'RECARGO_TRAMOS requiere fuente_asistencia MINUTOS_EXTRA';
    END IF;
    FOREACH v_clave IN ARRAY ARRAY['recargo_primero', 'recargo_siguiente', 'limite_primer_tramo'] LOOP
      IF p_configuracion ? v_clave THEN
        IF jsonb_typeof(p_configuracion -> v_clave) <> 'number' THEN
          RAISE EXCEPTION '% debe ser numerico', v_clave;
        END IF;
        v_valor := (p_configuracion ->> v_clave)::numeric;
        IF v_valor < 0 OR v_valor > 1440 OR (v_clave = 'limite_primer_tramo' AND (v_valor < 1 OR v_valor <> trunc(v_valor))) THEN
          RAISE EXCEPTION 'Valor fuera de rango para %', v_clave;
        END IF;
      END IF;
    END LOOP;
  ELSIF p_configuracion ? 'metodo_extra' THEN
    RAISE EXCEPTION 'metodo_extra no soportado';
  END IF;
END;
$function$
