CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_descuentos(p_periodo bigint, p_col bigint)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT jsonb_build_object('id_asignacion',NULL,'id_plan_version',NULL,'id_concepto',co.id,'id_regla',NULL,'tipo_origen','EVENTO',
 'clave_origen','MARKETING_ALERTA_DESCUENTO:'||e.id,'id_evento',e.id,'id_jornada',NULL,'id_operacion',NULL,'id_excepcion',NULL,
 'concepto_codigo',co.codigo,'concepto_nombre','Alerta Temprana Confirmada','categoria',co.categoria,'naturaleza','DESCUENTO',
 'regla_snapshot',e.datos->'revision_marketing','formula_snapshot','Contrapartida unica del bono al detector del mismo expediente',
 'base_calculo',1,'cantidad',1,'tarifa',e.importe_aprobado,'importe',e.importe_aprobado,
 'datos_origen',jsonb_build_object('id_penalidad_tipo',e.datos#>'{revision_marketing,id_penalidad_tipo}','codigo_penalidad',e.datos#>>'{revision_marketing,codigo_penalidad}','fecha_evento',e.fecha_evento,'hecho_clave',e.datos->>'hecho_clave'))
 FROM public.tb_compensacion_periodo pe JOIN public.tb_compensacion_evento e ON e.periodo_imputacion=pe.periodo AND e.id_colaborador_responsable=p_col
 JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo='ALERTA_TEMPRANA'
 JOIN public.tb_compensacion_concepto co ON co.id=(e.datos#>>'{revision_marketing,id_concepto_descuento}')::bigint
 WHERE pe.id=p_periodo AND e.estado_evento='APROBADO' AND public.f_private_compensacion_marketing_evento_vigente(e.id)
 AND NOT public.f_private_compensacion_marketing_alerta_cubierta(e.id);
$function$
