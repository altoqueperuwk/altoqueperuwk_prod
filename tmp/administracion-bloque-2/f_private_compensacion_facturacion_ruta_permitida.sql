CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 SELECT coalesce(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta=ANY(ARRAY['/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia','/compensaciones/referidos','/compensaciones/incidencias','/compensaciones/evidencias','/compensaciones/auditoria-activa','/compensaciones/mis-bonos-descuentos','/compensaciones/otros-bonos/bono_puntualidad','/compensaciones/otros-bonos/propuesta_innovacion' ]::text[]),false);
$function$
