CREATE OR REPLACE FUNCTION public.f_private_compensacion_atc_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
  SELECT COALESCE((p_ruta NOT LIKE '/compensaciones/%' AND p_ruta<>'/compensaciones')
    OR p_ruta = ANY(ARRAY[
    '/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/calificaciones',
    '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/referidos',
    '/compensaciones/llamadas','/compensaciones/tarjetas-erroneas','/compensaciones/atenciones',
    '/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/tiktok_live'
  ]::text[]), false);
$function$
