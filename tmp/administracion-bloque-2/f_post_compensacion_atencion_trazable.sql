CREATE OR REPLACE FUNCTION public.f_post_compensacion_atencion_trazable(p_id_operacion bigint, p_pancake text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE resultado jsonb;
BEGIN
  IF nullif(btrim(p_pancake),'') IS NULL OR length(btrim(p_pancake))>250 OR btrim(p_pancake) !~ '^https://[^[:space:]]+$'
    THEN RAISE EXCEPTION 'Ingresa el enlace HTTPS de la conversacion de Pancake'; END IF;
  resultado:=public.f_post_compensacion_atencion(p_id_operacion);
  IF resultado#>>'{operacion_snapshot,pancake}' IS NOT NULL AND resultado#>>'{operacion_snapshot,pancake}' IS DISTINCT FROM btrim(p_pancake)
    THEN RAISE EXCEPTION 'La atencion ya tiene otra conversacion vinculada'; END IF;
  UPDATE public.tb_compensacion_atencion SET operacion_snapshot=operacion_snapshot||jsonb_build_object('pancake',btrim(p_pancake))
    WHERE id=(resultado->>'id')::bigint;
  RETURN (SELECT to_jsonb(a) FROM public.tb_compensacion_atencion a WHERE a.id=(resultado->>'id')::bigint);
END;
$function$
