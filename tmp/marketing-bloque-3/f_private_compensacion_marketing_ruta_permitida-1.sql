CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 SELECT CASE WHEN p_ruta IS NULL THEN false
 WHEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1) IN('/sistema','/reportes','/dashboard')
   OR p_ruta LIKE '/sistema/%' OR p_ruta LIKE '/reportes/%' THEN false
 WHEN p_ruta='/compensaciones' OR p_ruta LIKE '/compensaciones/%' THEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1)
   IN('/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos','/compensaciones/referidos','/compensaciones/otros-bonos/tiktok_live','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/video_viral','/compensaciones/otros-bonos/recuperacion_cliente','/compensaciones/otros-bonos/alerta_temprana')
 ELSE true END;
$function$
