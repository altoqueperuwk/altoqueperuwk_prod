CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificacion_propia_contexto()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'pg_temp'
AS $function$
  SELECT public.f_private_compensacion_calificacion_propia()-'id_colaborador'-'id_usuario';
$function$
