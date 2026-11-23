CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_vigente(p_id bigint)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
BEGIN
 RETURN EXISTS(SELECT 1 FROM public.tb_compensacion_evento e
   JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')
   JOIN public.tb_compensacion_evento_referencia r ON r.id_evento=e.id AND r.tipo_referencia='OPERACION'
   JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
   JOIN public.tb_cliente c ON c.id=o.id_cliente AND btrim(c.numero_documento)=e.datos->>'cliente_documento'
   CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) st
   WHERE e.id=p_id AND e.estado_evento='APROBADO' AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
     AND (e.datos->'operacion'->>'id')::bigint=o.id AND btrim(o.dni_cliente)=e.datos->>'cliente_documento'
     AND (SELECT count(*) FROM public.tb_compensacion_evento_referencia x WHERE x.id_evento=e.id AND x.tipo_referencia='OPERACION')=1
     AND coalesce((st->>'es_final')::boolean,false) AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
     AND upper(btrim(coalesce(o.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
     AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=o.id)
     AND e.importe_aprobado IS NOT NULL AND e.importe_aprobado>=0
     AND e.criterios_validacion_snapshot->>'politica_tarifa'='REGISTRO_V1'
     AND e.importe_aprobado=round(least((e.criterios_validacion_snapshot#>>'{regla_registro,monto}')::numeric,
       coalesce((e.criterios_validacion_snapshot#>>'{regla_registro,tope_importe}')::numeric,(e.criterios_validacion_snapshot#>>'{regla_registro,monto}')::numeric)),2)
     AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento_revision rev WHERE rev.id_evento=e.id
       AND rev.etapa='ADMIN_FACTURACION' AND rev.decision='APROBADO' AND rev.id_usuario_revisor<>e.id_usuario_registra
       AND (rev.datos_decision->>'importe_aprobado')::numeric=e.importe_aprobado
       AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador co
         WHERE co.id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable) AND co.id_usuario=rev.id_usuario_revisor))
     AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia rr JOIN public.tb_compensacion_evento ee ON ee.id=rr.id_evento
       WHERE rr.id_operacion=o.id AND ee.id<>e.id AND ee.id_tipo_evento=e.id_tipo_evento AND ee.estado_evento IN('APROBADO','LIQUIDADO'))
     AND (t.codigo<>'OPERACION_EXTRA' OR (o.fecha_registro>=e.fecha_registro
       AND public.f_private_compensacion_facturacion_auditoria_codigo(o.codigo_operacion_deposito_cliente)
         =public.f_private_compensacion_facturacion_auditoria_codigo(e.datos->>'codigo_externo')
       AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso previa WHERE previa.id<>o.id
         AND btrim(previa.dni_cliente)=e.datos->>'cliente_documento' AND previa.fecha_registro<e.fecha_registro
         AND public.f_private_compensacion_facturacion_auditoria_codigo(previa.codigo_operacion_deposito_cliente)
           =public.f_private_compensacion_facturacion_auditoria_codigo(e.datos->>'codigo_externo')
         AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(previa.id)->>'es_final')::boolean,false)
         AND upper(btrim(previa.nombre_estado)) IN('PENDIENTE','PAGADO')
         AND upper(btrim(coalesce(previa.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
         AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=previa.id))))) ;
EXCEPTION WHEN invalid_text_representation OR numeric_value_out_of_range THEN RETURN false;
END;
$function$
