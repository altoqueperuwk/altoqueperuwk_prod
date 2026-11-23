-- TikTok Live: registro nuevo con evidencia y conversion automatica en 168 horas.
-- Dependencias: 18, 20, 22, 27, 45, 55, 56 y 57. Instalar antes del simulador 30 actualizado.
-- Reutiliza cliente/evento/referencia; no cambia tablas ni aprueba/desembolsa pagos.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_clientes(p_colaborador bigint DEFAULT NULL)
RETURNS SETOF jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
 SELECT jsonb_build_object(
   'id',c.id,'id_evento',ev.id,'id_colaborador',ev.id_colaborador_beneficiario,'id_usuario',c.id_usuario,
   'id_sucursal',ev.id_sucursal_origen,'nombre',c.nombre,'documento',c.numero_documento,
   'tipo_documento',c.tipo_documento,'celular',c.celular,'id_comunidad',c.id_comunidad,
   'fecha_registro',c.fecha_registro,'vence',c.fecha_registro+interval '168 hours',
   'estado',CASE WHEN pagada.id IS NOT NULL AND cuota.requiere_cuota AND NOT cuota.cumplida THEN 'OPERACION_PENDIENTE'
     WHEN pagada.id IS NOT NULL THEN 'BONO_HABILITADO'
     WHEN now()>c.fecha_registro+interval '168 hours' THEN 'BLOQUEADO'
     WHEN pendiente.id IS NOT NULL THEN 'OPERACION_PENDIENTE' ELSE 'ESPERANDO_OPERACION' END,
   'requiere_cuota',cuota.requiere_cuota,'revision_cuota',ev.criterios_validacion_snapshot->'revision_cuota_tiktok',
   'motivo',CASE WHEN cuota.requiere_cuota AND NOT cuota.cumplida THEN
     CASE WHEN ev.criterios_validacion_snapshot#>'{revision_cuota_tiktok,cuota_cumplida}'='false'::jsonb
       THEN 'Cuota de efectivizaciones de sede no confirmada como cumplida; pendiente de revisión administrativa'
       ELSE 'Pendiente de revisión administrativa de la cuota de efectivizaciones de sede' END END,
   'puede_editar',now()<=c.fecha_registro+interval '168 hours' AND NOT EXISTS(
     SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=c.id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g')=c.numero_documento),
   'id_operacion',coalesce(pagada.id,pendiente.id),
   'operacion',coalesce(pagada.codigo_operacion_deposito_cliente,pendiente.codigo_operacion_deposito_cliente),
   'servicio',coalesce(pagada.tipo_servicio,pendiente.tipo_servicio),
   'monto',coalesce(pagada.monto_deposito_cliente,pendiente.monto_deposito_cliente),
   'estado_operacion',coalesce(pagada.estado_operacion,pendiente.estado_operacion,'Sin operación'),
   'fecha_efectiva',pagada.fecha_efectiva,'ganancia',CASE WHEN pagada.id IS NULL OR (cuota.requiere_cuota AND NOT cuota.cumplida) THEN 0 ELSE regla.importe END,
   'id_regla',regla.id,'id_concepto',tipo.id_concepto,'id_asignacion',regla.id_asignacion,
   'id_plan_version',regla.id_plan_version,'regla_snapshot',regla.snapshot,'evidencia',ev.evidencia)
 FROM public.tb_compensacion_evento ev
 JOIN public.tb_compensacion_evento_tipo tipo ON tipo.id=ev.id_tipo_evento AND tipo.codigo='TIKTOK_LIVE'
 JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.tipo_referencia='CLIENTE'
 JOIN public.tb_cliente c ON c.id=ref.id_cliente AND c.id_usuario=ev.id_usuario_registra
 -- Cargo a la fecha del registro; no depende del cargo vigente al convertir.
 LEFT JOIN LATERAL (
   SELECT ca.codigo FROM public.tb_compensacion_asignacion a
   JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
   WHERE a.id_colaborador=ev.id_colaborador_beneficiario
     AND (ev.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
   ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
 ) cargo ON true
 CROSS JOIN LATERAL (
   SELECT coalesce(cargo.codigo='JEFE_TIENDA',EXISTS(
     SELECT 1 FROM public.tb_usuario u JOIN public.tb_compensacion_colaborador col ON col.id_usuario=u.id
     WHERE col.id=ev.id_colaborador_beneficiario AND u.id_rol=3)) requiere_cuota,
     coalesce(ev.criterios_validacion_snapshot#>'{revision_cuota_tiktok,cuota_cumplida}'='true'::jsonb,false) cumplida
 ) cuota
 LEFT JOIN LATERAL (
   SELECT op.*, (s.estado->>'fecha_pago')::timestamptz fecha_efectiva,s.estado->>'estado' estado_operacion
   FROM public.tb_operacion_proceso op
   CROSS JOIN LATERAL (SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id) estado) s
   WHERE op.id_cliente=c.id AND (s.estado->>'pagada')::boolean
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
     ON o.bucket_id=e->>'bucket' AND o.name=e->>'path' WHERE e->>'tipo'='IMAGEN_TIKTOK' AND o.bucket_id='compensaciones-tiktok-live');
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_clientes(bigint) FROM PUBLIC,anon,authenticated;

-- Consulta acotada al detalle: la UI no infiere el cargo por nombre ni por sede.
CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_cuota(p_id bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
 ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'CONSULTAR',false);
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN
   RAISE EXCEPTION 'Solo administración puede consultar la revisión de cuota TikTok'; END IF;
 SELECT jsonb_build_object('requiere_cuota',j->'requiere_cuota','revision',j->'revision_cuota','motivo',j->'motivo')
 INTO resultado FROM public.f_private_compensacion_tiktok_clientes(
   (SELECT id_colaborador_beneficiario FROM public.tb_compensacion_evento WHERE id=p_id)) j
 WHERE (j->>'id_evento')::bigint=p_id;
 IF resultado IS NULL THEN RAISE EXCEPTION 'Selecciona un registro automático TikTok con cliente y evidencia existentes'; END IF;
 RETURN resultado;
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_cuota(bigint) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_cuota(bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_tiktok_cuota_resolver(p_id bigint,p_comentario text,p_cuota_cumplida boolean)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; cliente jsonb; revision jsonb; paso integer;
BEGIN
 ctx:=public.f_private_compensacion_evento_validar_alcance(p_id,'APROBAR',true);
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN
   RAISE EXCEPTION 'Solo administración puede revisar la cuota TikTok'; END IF;
 IF nullif(btrim(p_comentario),'') IS NULL OR p_cuota_cumplida IS NULL THEN
   RAISE EXCEPTION 'Indica el resultado de la cuota y un comentario de revisión'; END IF;
 SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id;
 IF ev.estado_evento<>'PENDIENTE' THEN RAISE EXCEPTION 'El registro TikTok debe continuar pendiente'; END IF;
 IF ev.id_usuario_registra=(ctx->>'id_usuario')::bigint OR
   ev.id_colaborador_beneficiario=nullif(ctx->>'id_colaborador','')::bigint THEN
   RAISE EXCEPTION 'No puedes revisar tu propia cuota TikTok'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=ev.periodo_imputacion AND estado_periodo='CERRADO') THEN
   RAISE EXCEPTION 'El periodo de imputación ya está cerrado'; END IF;
 SELECT j INTO cliente FROM public.f_private_compensacion_tiktok_clientes(ev.id_colaborador_beneficiario) j
 WHERE (j->>'id_evento')::bigint=p_id;
 IF cliente IS NULL OR cliente->'requiere_cuota' IS DISTINCT FROM 'true'::jsonb THEN
   RAISE EXCEPTION 'La revisión requiere un registro automático TikTok de Jefe de Tienda con cliente y evidencia existentes'; END IF;
 revision:=jsonb_build_object('cuota_cumplida',p_cuota_cumplida,'comentario',btrim(p_comentario),
   'id_usuario',(ctx->>'id_usuario')::bigint,'fecha',now(),'metodo','DECLARACION_REVISOR_CON_EVIDENCIA');
 -- Solo revisión de la condición: no cambia estado ni importes económicos.
 UPDATE public.tb_compensacion_evento
 SET criterios_validacion_snapshot=criterios_validacion_snapshot||jsonb_build_object('revision_cuota_tiktok',revision),
   fecha_actualizacion=now() WHERE id=p_id;
 SELECT coalesce(max(numero_paso),0)+1 INTO paso FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
 INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
 VALUES(p_id,paso,'CUOTA_TIKTOK','OBSERVADO',btrim(p_comentario),(ctx->>'id_usuario')::bigint,revision);
 RETURN jsonb_build_object('id',p_id,'estado_evento',ev.estado_evento,'revision',revision);
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_tiktok_cuota_resolver(bigint,text,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_tiktok_cuota_resolver(bigint,text,boolean) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_tiktok_cliente(p_documento text,p_nombre text,p_tipo_documento bigint,p_celular text,p_id_comunidad bigint,p_evidencia jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; usuario bigint; cliente jsonb; tipo bigint; col bigint; sede bigint; evento bigint;
BEGIN
 ctx:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','REGISTRAR');
 usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
 col:=(ctx->>'id_colaborador')::bigint;
 IF col IS NULL THEN RAISE EXCEPTION 'No tienes colaborador activo'; END IF;
 IF p_evidencia->>'tipo' IS DISTINCT FROM 'IMAGEN_TIKTOK' OR p_evidencia->>'bucket' IS DISTINCT FROM 'compensaciones-tiktok-live'
   OR NOT coalesce(public.f_private_compensacion_tiktok_storage('SUBIR',p_evidencia->>'path'),false)
   OR NOT EXISTS(SELECT 1 FROM storage.objects o WHERE o.bucket_id=p_evidencia->>'bucket' AND o.name=p_evidencia->>'path'
     AND o.metadata->>'mimetype' IN('image/jpeg','image/png','image/webp')
     AND (o.metadata->>'size')::numeric BETWEEN 1 AND 5242880) THEN
   RAISE EXCEPTION 'Adjunta una captura de evidencia propia de TikTok Live (hasta 5 MB)'; END IF;
 SELECT t.id INTO tipo FROM public.tb_compensacion_evento_tipo t JOIN public.tb_estado e ON e.id=t.id_estado
   WHERE t.codigo='TIKTOK_LIVE' AND upper(btrim(e.nombre))='ACTIVO';
 IF tipo IS NULL THEN RAISE EXCEPTION 'TikTok Live no disponible'; END IF;
 SELECT a.id_sucursal INTO sede FROM public.tb_compensacion_asignacion a JOIN public.tb_estado e ON e.id=a.id_estado
   WHERE a.id_colaborador=col AND upper(btrim(e.nombre))='ACTIVO'
     AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
   ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
 IF sede IS NULL THEN RAISE EXCEPTION 'No tienes asignación vigente'; END IF;
 cliente:=public.f_post_compensacion_cliente_nuevo(p_documento,p_nombre,p_tipo_documento,p_celular,p_id_comunidad);
 INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,datos,evidencia,estado_evento,id_usuario_registra)
 VALUES(tipo,col,sede,(cliente->>'fecha_registro')::timestamptz,date_trunc('month',(cliente->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date,
   'CLIENTE','TIKTOK_REGISTRO:'||(cliente->>'id'),'Registro TikTok Live',jsonb_build_object('flujo','TIKTOK_CLIENTE_NUEVO_7_DIAS'),jsonb_build_array(p_evidencia),'PENDIENTE',usuario) RETURNING id INTO evento;
 INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_cliente,id_usuario)
   VALUES(evento,'CLIENTE',(cliente->>'id')::bigint,usuario);
 RETURN cliente||jsonb_build_object('id_evento',evento);
END;
$$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_tiktok_cliente(text,text,bigint,text,bigint,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_tiktok_cliente(text,text,bigint,text,bigint,jsonb) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_clientes(p_mes date,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20,p_tipo_documento bigint DEFAULT NULL,p_documento text DEFAULT '',p_estado text DEFAULT '',p_desde date DEFAULT NULL,p_hasta date DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
 IF p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100) THEN RAISE EXCEPTION 'Consulta o paginación inválida'; END IF;
 IF coalesce(p_estado,'') NOT IN('','ESPERANDO_OPERACION','OPERACION_PENDIENTE','BONO_HABILITADO','BLOQUEADO') THEN RAISE EXCEPTION 'Estado inválido'; END IF;
 IF p_desde>p_hasta THEN RAISE EXCEPTION 'Desde no puede ser posterior a Hasta'; END IF;
 WITH clientes AS MATERIALIZED (
   SELECT j FROM public.f_private_compensacion_tiktok_clientes(NULL) j
   WHERE (ctx->>'alcance'='GLOBAL' OR (ctx->>'alcance'='PROPIO' AND (j->>'id_usuario')::bigint=(ctx->>'id_usuario')::bigint)
     OR (ctx->>'alcance'='SEDE' AND (j->>'id_sucursal')::bigint=(ctx->>'id_sucursal_alcance')::bigint))
     AND ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date>=date_trunc('month',p_mes)::date
     AND ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date<(date_trunc('month',p_mes)+interval '1 month')::date
 ), filtradas AS (
   SELECT j FROM clientes WHERE (p_tipo_documento IS NULL OR (j->>'tipo_documento')::bigint=p_tipo_documento)
     AND (coalesce(btrim(p_documento),'')='' OR strpos(j->>'documento',btrim(p_documento))>0 OR strpos(lower(j->>'nombre'),lower(btrim(p_documento)))>0)
     AND (coalesce(p_estado,'')='' OR j->>'estado'=p_estado)
     AND (p_desde IS NULL OR ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date>=p_desde)
     AND (p_hasta IS NULL OR ((j->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date<=p_hasta)
 ), pagina AS (SELECT j FROM filtradas ORDER BY (j->>'fecha_registro')::timestamptz DESC,(j->>'id')::bigint DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(j ORDER BY (j->>'fecha_registro')::timestamptz DESC,(j->>'id')::bigint DESC) FROM pagina),'[]'::jsonb),
   'total',(SELECT count(*) FROM filtradas),'total_comision',(SELECT coalesce(sum((j->>'ganancia')::numeric),0) FROM clientes WHERE j->>'estado'='BONO_HABILITADO'),
   'esperando',(SELECT count(*) FROM clientes WHERE j->>'estado' IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')),
   'habilitados',(SELECT count(*) FROM clientes WHERE j->>'estado'='BONO_HABILITADO'),
   'bloqueados',(SELECT count(*) FROM clientes WHERE j->>'estado'='BLOQUEADO')) INTO resultado;
 RETURN resultado;
END;
$$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_clientes(date,integer,integer,bigint,text,text,date,date) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_detalles(p_periodo bigint,p_colaborador bigint)
RETURNS SETOF jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT jsonb_build_object('id_asignacion',j->'id_asignacion','id_plan_version',j->'id_plan_version',
   'fecha_inicio_tramo',pe.fecha_inicio,'fecha_fin_tramo',pe.fecha_fin,
   'id_concepto',co.id,'id_regla',j->'id_regla','tipo_origen','OPERACION',
   'clave_origen','TIKTOK_CLIENTE:'||(j->>'id')||':'||co.id,
   'id_evento',NULL,'id_jornada',NULL,'id_operacion',j->'id_operacion','id_excepcion',NULL,
   'concepto_codigo',co.codigo,'concepto_nombre',co.nombre,'categoria',co.categoria,'naturaleza',co.naturaleza,
   'regla_snapshot',j->'regla_snapshot','formula_snapshot','primera operación final pagada en 168 horas desde el registro TikTok',
   'base_calculo',j->'monto','cantidad',1,'tarifa',j->'ganancia','importe',j->'ganancia',
   'datos_origen',j||jsonb_build_object('fuente_operacion','TIKTOK_CLIENTE_NUEVO_7_DIAS'))
 FROM public.tb_compensacion_periodo pe CROSS JOIN LATERAL public.f_private_compensacion_tiktok_clientes(p_colaborador) j
 JOIN public.tb_compensacion_concepto co ON co.id=(j->>'id_concepto')::bigint
 WHERE pe.id=p_periodo AND j->>'estado'='BONO_HABILITADO' AND (j->>'ganancia')::numeric IS NOT NULL
   AND ((j->>'fecha_efectiva')::timestamptz AT TIME ZONE pe.zona_horaria)::date BETWEEN pe.fecha_inicio AND pe.fecha_fin;
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_detalles(bigint,bigint) FROM PUBLIC,anon,authenticated;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_tiktok_clientes','f_get_compensacion_tiktok_cuota','f_post_compensacion_tiktok_cuota_resolver')
ORDER BY n.nspname,p.proname;
