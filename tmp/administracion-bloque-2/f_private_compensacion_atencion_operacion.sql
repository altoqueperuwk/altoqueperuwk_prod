CREATE OR REPLACE FUNCTION public.f_private_compensacion_atencion_operacion(p_id bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object('id',op.id,'raiz',raiz.id,
    'asesor',COALESCE(raiz.id_usuario_solicitud,raiz.id_usuario),
    'codigo',coalesce(nullif(btrim(op.codigo_operacion_deposito_cliente),''),raiz.codigo_operacion_deposito_cliente),
    'cliente',coalesce(nullif(btrim(op.nombre_cliente),''),raiz.nombre_cliente),
    'dni',coalesce(nullif(btrim(op.dni_cliente),''),btrim(raiz.dni_cliente)),
    'servicio',op.tipo_servicio,'monto',op.monto_deposito_cliente,
    -- La fecha del archivo original determina el mes de la atencion, no su pago.
    'fecha',COALESCE(raiz.fecha_deposito_cliente,op.fecha_deposito_cliente),
    'fuente_fecha','FECHA_DEPOSITO_CLIENTE_V1',
    'pagada',upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
      AND upper(regexp_replace(btrim(op.tipo_servicio),'[^a-zA-Z0-9]+','_','g')) IN('EFECTIVIZACION','POS','LINKPAGO','LINK_PAGO','PAGO_DEUDA','PAGO_DE_DEUDA')
      AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso IN(op.id,raiz.id)))
  FROM public.tb_operacion_proceso solicitada
  JOIN public.tb_operacion_proceso raiz ON raiz.id=coalesce(solicitada.id_operacion_padre,solicitada.id)
  CROSS JOIN LATERAL (SELECT p.* FROM public.tb_operacion_proceso p
    WHERE p.id=raiz.id OR p.id_operacion_padre=raiz.id
    ORDER BY (p.id_operacion_padre IS NOT NULL) DESC,p.id DESC LIMIT 1) op
  WHERE solicitada.id=p_id;
$function$
