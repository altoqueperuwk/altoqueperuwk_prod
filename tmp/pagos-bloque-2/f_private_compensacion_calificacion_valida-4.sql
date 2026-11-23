CREATE OR REPLACE FUNCTION public.f_private_compensacion_calificacion_valida(p_datos jsonb, p_comentario text, p_asesor bigint, p_politica jsonb)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE(p_datos->>'estrellas' IN ('4','5'),false)
    AND (NOT COALESCE((p_politica->>'dni_obligatorio')::boolean,true)
      OR COALESCE(p_datos->>'cliente_documento' ~ '^[0-9]{8}$',false))
    AND (NOT COALESCE((p_politica->>'comentario_obligatorio')::boolean,false)
      OR length(btrim(COALESCE(p_comentario,'')))>0)
    AND (NOT COALESCE((p_politica->>'asesor_obligatorio')::boolean,false) OR p_asesor IS NOT NULL);
$function$
