CREATE OR REPLACE FUNCTION public.f_private_compensacion_jefatura_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 SELECT coalesce(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta=ANY(ARRAY[
 '/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia','/compensaciones/calificaciones',
 '/compensaciones/llamadas','/compensaciones/atenciones','/compensaciones/referidos','/compensaciones/tarjetas-erroneas',
 '/compensaciones/incidencias','/compensaciones/evidencias','/compensaciones/auditoria-activa','/compensaciones/mis-bonos-descuentos',
 '/compensaciones/otros-bonos/alerta_temprana','/compensaciones/otros-bonos/bono_puntualidad','/compensaciones/otros-bonos/liderazgo_subordinado',
 '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/tiktok_live'
 ]::text[]),false);
$function$
