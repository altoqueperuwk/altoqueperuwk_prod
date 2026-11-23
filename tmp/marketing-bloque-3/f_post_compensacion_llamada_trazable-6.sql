CREATE OR REPLACE FUNCTION public.f_post_compensacion_llamada_trazable(p_dni character varying, p_nombre character varying, p_clave uuid, p_celular text, p_id_colaborador bigint, p_evidencia text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE resultado jsonb;
BEGIN
  resultado:=public.f_post_compensacion_llamada_contacto(p_dni,p_nombre,p_clave,p_celular,p_id_colaborador);
  PERFORM public.f_post_compensacion_atc_sustento((resultado->>'id')::bigint,p_evidencia,NULL);
  RETURN resultado;
END;
$function$
