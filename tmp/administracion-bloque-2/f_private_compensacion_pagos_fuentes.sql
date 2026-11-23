CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_fuentes(p_col bigint, p_mes date)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT d||jsonb_build_object('fecha',coalesce((d->>'fecha_pago')::timestamptz,o.fecha_registro),'transferencia',o.monto_transferencia_cliente,
  'cierre_id',ch.id,'fecha_cierre',ch.fecha_cierre,
  'limite',(d->>'fecha_pago')::timestamptz+interval '48 hours',
  'cierre_estado',CASE WHEN NOT coalesce((d->>'pagada')::boolean,false) THEN 'OPERACION_PENDIENTE'
    WHEN ch.id IS NULL THEN CASE WHEN now()>(d->>'fecha_pago')::timestamptz+interval '48 hours' THEN 'POR_REVISAR' ELSE 'PENDIENTE' END
    WHEN ch.fecha_cierre>(d->>'fecha_pago')::timestamptz+interval '48 hours' THEN 'FUERA_DE_PLAZO' ELSE 'CERRADO' END,
  'entrega_id',v.id,'voucher_estado',CASE WHEN v.id IS NULL THEN 'SIN_ENTREGA' ELSE v.estado END,
  'fecha_entrega',v.fecha_entrega,'entrega_tardia',CASE WHEN v.id IS NULL THEN NULL ELSE v.fecha_entrega>(d->>'fecha_pago')::timestamptz+interval '48 hours' END,
  'voucher_evidencia',v.evidencia,'motivo_revision',v.motivo_revision)
 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
 JOIN public.tb_operacion_proceso o ON coalesce(o.id_usuario_gestor,o.id_usuario)=u.id
 CROSS JOIN LATERAL public.f_private_compensacion_pagos_operacion(o.id,u.id) d
 LEFT JOIN public.tb_caja_operativa_cierre ch ON ch.id=coalesce(o.id_caja_cierre_salida,o.id_caja_cierre)
  AND ch.id_empresa=o.id_empresa_salida AND ch.id_empresa_cuenta_bancaria=o.id_empresa_cuenta_salida AND ch.fecha_cierre>=(d->>'fecha_pago')::timestamptz
 LEFT JOIN public.tb_compensacion_pagos_entrega v ON v.id_operacion=o.id AND v.id_colaborador=c.id
 WHERE c.id=p_col AND d IS NOT NULL
 AND (coalesce((d->>'fecha_pago')::timestamptz,o.fecha_registro) AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
 AND (coalesce((d->>'fecha_pago')::timestamptz,o.fecha_registro) AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date;
$function$
