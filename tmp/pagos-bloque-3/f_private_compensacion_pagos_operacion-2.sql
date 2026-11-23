CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_operacion(p_id bigint, p_actor bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT jsonb_build_object('id',o.id,'id_cliente',o.id_cliente,'dni',btrim(o.dni_cliente),'cliente',o.nombre_cliente,
   'codigo',o.codigo_operacion_deposito_cliente,'monto',o.monto_deposito_cliente,'estado',o.nombre_estado,
   'pagada',coalesce((s->>'pagada')::boolean,false),'fecha_pago',s->>'fecha_pago','servicio',o.tipo_servicio,
   'id_usuario_registro',o.id_usuario,'id_usuario_gestor',o.id_usuario_gestor,
   'transferida',EXISTS(SELECT 1 FROM public.tb_operacion_caja m WHERE upper(btrim(m.tipo_movimiento))='SALIDA' AND m.monto_salida>0
     AND (m.id_operacion_proceso=coalesce(o.id_operacion_padre,o.id) OR m.id_operacion_proceso=o.id
       OR m.id_operacion_proceso IN(SELECT h.id FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=coalesce(o.id_operacion_padre,o.id)))))
 FROM public.tb_operacion_proceso o
 CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) s
 WHERE o.id=p_id AND o.id_cliente IS NOT NULL
 AND EXISTS(SELECT 1 FROM public.tb_cliente c WHERE c.id=o.id_cliente AND btrim(c.numero_documento)=btrim(o.dni_cliente))
 AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso IN(o.id,coalesce(o.id_operacion_padre,o.id)))
 AND coalesce((s->>'es_final')::boolean,false)
 AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
 AND EXISTS(SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
   JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
   JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
   WHERE pu.id_usuario=p_actor AND pm.ruta='/operaciones/'||CASE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
     CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda' WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
       WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END)))
     WHEN 'safetypay' THEN 'interbank' WHEN 'link_pago' THEN 'linkpago'
     ELSE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
       CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda' WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
       WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END))) END);
$function$
