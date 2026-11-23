CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_operacion(p_id bigint, p_dni text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT jsonb_build_object('id',o.id,'dni',o.dni_cliente,'cliente',c.nombre,'id_cliente',c.id,'codigo',o.codigo_operacion_deposito_cliente,
  'servicio',o.tipo_servicio,'monto',o.monto_deposito_cliente,'estado',d->>'estado','pagada',d->>'pagada','fecha_pago',d->>'fecha_pago')
 FROM public.tb_operacion_proceso o JOIN public.tb_cliente c ON c.id=o.id_cliente
 CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) d
 WHERE o.id=p_id AND c.numero_documento=p_dni AND o.dni_cliente=p_dni AND d->>'es_final'='true'
 AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id);
$function$
