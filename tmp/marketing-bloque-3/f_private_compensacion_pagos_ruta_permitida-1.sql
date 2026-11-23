CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 SELECT CASE WHEN p_ruta IS NULL THEN false
 WHEN p_ruta='/sistema' OR p_ruta LIKE '/sistema/%' THEN false
 WHEN p_ruta LIKE '/compensaciones/%' THEN split_part(split_part(rtrim(p_ruta,'/'), '?',1),'#',1)
 IN('/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos','/compensaciones/atenciones','/compensaciones/referidos',
 '/compensaciones/calificaciones','/compensaciones/auditoria-activa','/compensaciones/otros-bonos/tiktok_live',
 '/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/reporte_abandono')
 ELSE true END;
$function$
