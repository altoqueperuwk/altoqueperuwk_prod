CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_detalles(p_periodo bigint, p_col bigint)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT jsonb_build_object('id_asignacion',NULL,'id_plan_version',NULL,'id_concepto',co.id,'id_regla',e.id_regla_aplicada,
 'tipo_origen','EVENTO','clave_origen','EVENTO:'||e.id,'id_evento',e.id,'id_operacion',(e.datos->>'id_operacion')::bigint,
 'concepto_codigo',co.codigo,'concepto_nombre',co.nombre,'categoria',co.categoria,'naturaleza',co.naturaleza,
 'regla_snapshot',e.criterios_validacion_snapshot,'formula_snapshot','Evento de Pagos confirmado con fuente vigente',
 'base_calculo',e.base_calculo,'cantidad',e.cantidad,'tarifa',e.tarifa_aplicada,'importe',e.importe_aprobado,
 'datos_origen',jsonb_build_object('fecha_evento',e.fecha_evento,'tipo_evento',t.codigo))
 FROM public.tb_compensacion_periodo p JOIN public.tb_compensacion_evento e ON e.periodo_imputacion=p.periodo AND e.id_colaborador_beneficiario=p_col AND e.estado_evento='APROBADO'
 JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.categoria='AUDITORIA_PAGO'
 JOIN public.tb_compensacion_concepto co ON co.id=t.id_concepto
 JOIN public.tb_compensacion_colaborador c ON c.id=p_col JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
 WHERE p.id=p_periodo AND e.id_penalidad_tipo IS NULL AND t.codigo IN('DETECCION_ERROR_MANUAL','CUADRE_PERFECTO')
 AND public.f_private_compensacion_pagos_evento_vigente(e.id);
$function$
