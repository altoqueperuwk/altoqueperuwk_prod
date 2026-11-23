CREATE OR REPLACE FUNCTION public.f_private_compensacion_calificacion_operacion(p_id bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  WITH raiz AS (
    SELECT r.* FROM public.tb_operacion_proceso o
    JOIN public.tb_operacion_proceso r ON r.id=coalesce(o.id_operacion_padre,o.id)
    WHERE o.id=p_id
  ), final AS (
    SELECT r.id raiz,r.dni_cliente dni_raiz,r.nombre_cliente cliente_raiz,r.codigo_operacion_deposito_cliente codigo_raiz,
      upper(regexp_replace(btrim(r.tipo_servicio),'[^a-zA-Z0-9]+','_','g')) servicio_raiz,o.*
    FROM raiz r CROSS JOIN LATERAL (
      SELECT op.* FROM public.tb_operacion_proceso op
      WHERE (op.id=r.id OR op.id_operacion_padre=r.id)
        AND coalesce(upper(btrim(op.tipo_flujo_pago_deuda)),'') NOT IN('RETORNO','RETORNO_DIRECTO','SOLICITUD')
      ORDER BY (op.id_operacion_padre IS NOT NULL) DESC,op.id DESC LIMIT 1
    ) o
  )
  SELECT jsonb_build_object('id',o.id,'raiz',o.raiz,
    'codigo',coalesce(nullif(btrim(o.codigo_operacion_deposito_cliente),''),o.codigo_raiz),'dni',coalesce(nullif(btrim(o.dni_cliente),''),btrim(o.dni_raiz)),
    'cliente',coalesce(nullif(btrim(o.nombre_cliente),''),o.cliente_raiz),
    'servicio',CASE WHEN o.servicio_raiz='EFECTIVIZACION' THEN 'Efectivización' ELSE 'Pago Deuda' END,
    'monto',o.monto_deposito_cliente,'fecha',coalesce(o.fecha_deposito_cliente,o.fecha_registro),
    'pagada',true,'estado','Pagado','paso',CASE WHEN o.servicio_raiz='EFECTIVIZACION' THEN NULL ELSE 4 END)
  FROM final o
  WHERE o.servicio_raiz IN('EFECTIVIZACION','PAGO_DEUDA','PAGO_DE_DEUDA')
    AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id)->>'pagada')::boolean,false)
    AND (o.servicio_raiz='EFECTIVIZACION' OR EXISTS(
      SELECT 1 FROM public.tb_operacion_caja c WHERE c.id_operacion_proceso=o.raiz AND c.tipo_origen='PAGO_DEUDA_COMISION'));
$function$
