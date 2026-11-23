CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_clientes(p_colaborador bigint DEFAULT NULL::bigint)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
 SELECT DISTINCT ON(c.id,ev.id_colaborador_beneficiario) jsonb_build_object(
   'id',c.id,'id_evento',ev.id,'id_colaborador',ev.id_colaborador_beneficiario,'id_usuario',c.id_usuario,
   'id_sucursal',ev.id_sucursal_origen,'nombre',c.nombre,'documento',c.numero_documento,
   'tipo_documento',c.tipo_documento,'celular',c.celular,'id_comunidad',c.id_comunidad,
   'fecha_registro',c.fecha_registro,'vence',c.fecha_registro+interval '168 hours',
   'estado',CASE WHEN pagada.id IS NOT NULL AND regla.id IS NULL THEN 'EN_REVISION'
     WHEN pagada.id IS NOT NULL THEN 'BONO_HABILITADO'
     WHEN EXISTS(SELECT 1 FROM public.tb_operacion_proceso x
       WHERE x.id_cliente=c.id AND x.fecha_pagado IS NULL AND upper(btrim(x.nombre_estado))='PAGADO'
         AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(x.id)->>'es_final')::boolean) THEN 'EN_REVISION'
     WHEN now()>c.fecha_registro+interval '168 hours' THEN 'BLOQUEADO'
     WHEN pendiente.id IS NOT NULL THEN 'OPERACION_PENDIENTE' ELSE 'ESPERANDO_OPERACION' END,
   'requiere_cuota',false,'revision_cuota',ev.criterios_validacion_snapshot->'revision_cuota_tiktok',
   'motivo',NULL,
   'puede_editar',EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.id=c.id_usuario AND u.auth_user_id=auth.uid()) AND now()<=c.fecha_registro+interval '168 hours' AND NOT EXISTS(
     SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=c.id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=c.numero_documento),
   'id_operacion',coalesce(pagada.id,pendiente.id),
   'operacion',coalesce(pagada.codigo_operacion_deposito_cliente,pendiente.codigo_operacion_deposito_cliente),
   'servicio',coalesce(pagada.tipo_servicio,pendiente.tipo_servicio),
   'monto',coalesce(pagada.monto_deposito_cliente,pendiente.monto_deposito_cliente),
   'estado_operacion',coalesce(pagada.estado_operacion,pendiente.estado_operacion,'Sin operación'),
   'fecha_efectiva',pagada.fecha_efectiva,'ganancia',CASE WHEN pagada.id IS NULL THEN 0 ELSE regla.importe END,
   'id_regla',regla.id,'id_concepto',tipo.id_concepto,'id_asignacion',regla.id_asignacion,
   'id_plan_version',regla.id_plan_version,'regla_snapshot',regla.snapshot,'evidencia',ev.evidencia)
 FROM public.tb_compensacion_evento ev
 JOIN public.tb_compensacion_evento_tipo tipo ON tipo.id=ev.id_tipo_evento AND tipo.codigo='TIKTOK_LIVE'
 JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.tipo_referencia='CLIENTE'
 JOIN public.tb_cliente c ON c.id=ref.id_cliente AND c.id_usuario=ev.id_usuario_registra
 LEFT JOIN LATERAL (
   SELECT op.*, (s.estado->>'fecha_pago')::timestamptz fecha_efectiva,s.estado->>'estado' estado_operacion
   FROM public.tb_operacion_proceso op
   CROSS JOIN LATERAL (SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id) estado) s
   WHERE op.id_cliente=c.id AND (s.estado->>'pagada')::boolean
     AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=c.id_usuario AND id_rol=2)
       OR coalesce(op.id_usuario_gestor,op.id_usuario)=c.id_usuario)
     AND (s.estado->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
   ORDER BY (s.estado->>'fecha_pago')::timestamptz,op.id LIMIT 1
 ) pagada ON true
 LEFT JOIN LATERAL (
   SELECT op.*,s.estado->>'estado' estado_operacion FROM public.tb_operacion_proceso op
   CROSS JOIN LATERAL (SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id) estado) s
   WHERE op.id_cliente=c.id AND (s.estado->>'es_final')::boolean AND NOT (s.estado->>'pagada')::boolean
     AND op.fecha_registro BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
   ORDER BY op.fecha_registro,op.id LIMIT 1
 ) pendiente ON true
 LEFT JOIN LATERAL (
   SELECT r.id,a.id id_asignacion,r.id_plan_version,to_jsonb(r) snapshot,
     round(least(CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100 ELSE coalesce(r.monto,0) END,
       coalesce(r.tope_importe,CASE WHEN r.tipo_calculo='PORCENTAJE' THEN greatest(coalesce(pagada.monto_deposito_cliente,0),0)*coalesce(r.porcentaje,0)/100 ELSE coalesce(r.monto,0) END)),2) importe
   FROM public.tb_compensacion_asignacion a JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
   CROSS JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(a.id_plan,(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date,ev.id_colaborador_beneficiario) r
   JOIN public.tb_estado er ON er.id=r.id_estado AND upper(btrim(er.nombre))='ACTIVO'
   WHERE pagada.id IS NOT NULL AND a.id_colaborador=ev.id_colaborador_beneficiario
     AND a.fecha_inicio<=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date
     AND (a.fecha_fin IS NULL OR a.fecha_fin>=(pagada.fecha_efectiva AT TIME ZONE 'America/Lima')::date)
     AND r.id_concepto=tipo.id_concepto AND r.tipo_calculo IN('FIJO','POR_UNIDAD','PORCENTAJE')
     AND (r.id_cargo IS NULL OR r.id_cargo=a.id_cargo) AND (r.id_sucursal IS NULL OR r.id_sucursal=a.id_sucursal)
     AND (r.valor_minimo IS NULL OR pagada.monto_deposito_cliente>=r.valor_minimo)
     AND (r.valor_maximo IS NULL OR pagada.monto_deposito_cliente<=r.valor_maximo)
   ORDER BY ((r.id_cargo IS NOT NULL)::integer+(r.id_sucursal IS NOT NULL)::integer) DESC,r.prioridad DESC,r.id DESC LIMIT 1
 ) regla ON true
 WHERE ev.fuente='CLIENTE' AND ev.clave_origen='TIKTOK_REGISTRO:'||c.id
   AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'
   AND ev.estado_evento NOT IN('RECHAZADO','ANULADO')
   AND (p_colaborador IS NULL OR ev.id_colaborador_beneficiario=p_colaborador)
   AND EXISTS(SELECT 1 FROM jsonb_array_elements(ev.evidencia) e JOIN storage.objects o
     ON o.bucket_id=e->>'bucket' AND o.name=e->>'path' WHERE e->>'tipo'='IMAGEN_TIKTOK' AND o.bucket_id='compensaciones-tiktok-live')
 ORDER BY c.id,ev.id_colaborador_beneficiario,ev.id;
$function$
