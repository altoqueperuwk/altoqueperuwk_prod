CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_operacion(p_id bigint, p_dni character varying)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
  SELECT jsonb_build_object('id',o.id,'id_cliente',o.id_cliente,'dni',btrim(o.dni_cliente),
    'cliente',o.nombre_cliente,'codigo',o.codigo_operacion_deposito_cliente,
    'monto',o.monto_deposito_cliente,'estado',s->>'estado','pagada',(s->>'pagada')::boolean,
    'fecha_registro',o.fecha_registro,'fecha_pago',s->>'fecha_pago','servicio',o.tipo_servicio)
  FROM public.tb_operacion_proceso o
  CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) s
  CROSS JOIN LATERAL public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR') ctx
  WHERE o.id=p_id AND btrim(o.dni_cliente)=p_dni AND o.id_cliente IS NOT NULL
    AND (coalesce((ctx->>'es_admin')::boolean,false) OR nullif(ctx->>'id_asignacion','')::bigint IS NOT NULL OR EXISTS(
      SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=(ctx->>'id_usuario')::bigint
        AND pm.ruta='/operaciones/'||CASE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
          CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda'
            WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
            WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END)))
          WHEN 'safetypay' THEN 'interbank' WHEN 'link_pago' THEN 'linkpago'
          ELSE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
            CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda'
              WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
              WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END))) END
    ))
    AND coalesce((s->>'es_final')::boolean,false)
    AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
    AND upper(btrim(coalesce(o.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
    AND upper(coalesce(o.tipo_servicio,'')) NOT LIKE '%CUOTA%'
    AND upper(coalesce(o.tipo_servicio,'')) NOT LIKE '%PLAN%'
    AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=o.id)
    AND EXISTS(SELECT 1 FROM public.tb_cliente c WHERE c.id=o.id_cliente AND btrim(c.numero_documento)=p_dni);
$function$
