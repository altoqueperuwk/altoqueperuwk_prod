CREATE OR REPLACE FUNCTION public.f_post_compensacion_tarjeta_trazable(p_dni character varying, p_nombre character varying, p_fecha date, p_notas character varying, p_clave uuid, p_evidencia text, p_codigo_operacion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE resultado jsonb;
BEGIN
  resultado:=public.f_post_compensacion_tarjeta_tercero(p_dni,p_nombre,p_fecha,p_notas,p_clave);
  PERFORM public.f_post_compensacion_atc_sustento((resultado->>'id')::bigint,p_evidencia,p_codigo_operacion);
  RETURN resultado;
END;
$function$
