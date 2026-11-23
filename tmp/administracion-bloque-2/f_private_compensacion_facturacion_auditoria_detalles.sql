CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_detalles(p_id_periodo bigint, p_id_colaborador bigint)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT jsonb_build_object('id_asignacion',NULL,
    'id_plan_version',NULL,
    'fecha_inicio_tramo',NULL,'fecha_fin_tramo',NULL,'id_concepto',c.id,'id_regla',e.id_regla_aplicada,
    'tipo_origen','EVENTO','clave_origen','EVENTO:'||e.id,'id_evento',e.id,'id_jornada',NULL,
    'id_operacion',(e.datos->'operacion'->>'id')::bigint,'id_excepcion',NULL,
    'concepto_codigo',c.codigo,'concepto_nombre',c.nombre,'categoria',c.categoria,'naturaleza',c.naturaleza,
    'regla_snapshot',e.criterios_validacion_snapshot,'formula_snapshot','importe aprobado del evento',
    'base_calculo',e.base_calculo,'cantidad',e.cantidad,'tarifa',e.tarifa_aplicada,'importe',e.importe_aprobado,
    'datos_origen',jsonb_build_object('id_evento',e.id,'tipo_evento',t.codigo,'categoria_evento',t.categoria,
      'fecha_evento',e.fecha_evento,'id_asignacion_registro',e.criterios_validacion_snapshot->'id_asignacion_registro','evidencia',e.evidencia,'flujo','FACTURACION_AUDITORIA_V1'))
  FROM public.tb_compensacion_periodo p JOIN public.tb_compensacion_evento e ON e.periodo_imputacion=p.periodo
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
  JOIN public.tb_compensacion_concepto c ON c.id=t.id_concepto
  WHERE p.id=p_id_periodo AND e.id_colaborador_beneficiario=p_id_colaborador AND e.estado_evento='APROBADO'
    AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1' AND t.categoria='AUDITORIA_PAGO'
    AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')
    AND public.f_private_compensacion_facturacion_auditoria_vigente(e.id);
$function$
