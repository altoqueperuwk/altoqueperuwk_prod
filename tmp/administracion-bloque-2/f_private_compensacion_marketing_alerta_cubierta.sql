CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_alerta_cubierta(p_id bigint)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento x ON x.id<>e.id
  AND x.id_colaborador_responsable=e.id_colaborador_responsable AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_penalidad_tipo IS NOT NULL
  AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(e.fecha_evento AT TIME ZONE 'America/Lima')::date
 WHERE e.id=p_id AND nullif(lower(btrim(e.datos#>>'{captura,conversacion}')),'') IS NOT NULL
 AND coalesce(x.criterios_validacion_snapshot->>'codigo_penalidad',x.datos#>>'{penalidad_tipo_snapshot,codigo}',(SELECT codigo FROM public.tb_compensacion_penalidad_tipo WHERE id=x.id_penalidad_tipo))=e.datos#>>'{revision_marketing,codigo_penalidad}'
 AND lower(btrim(coalesce(x.datos->>'conversacion',x.datos->>'pancake_conversacion_id',x.datos#>>'{captura,conversacion}',x.datos#>>'{operacion,conversacion}')))=lower(btrim(e.datos#>>'{captura,conversacion}'))
 AND coalesce((x.criterios_validacion_snapshot->>'importe_descuento')::numeric,x.importe_aprobado,0)>0);
$function$
