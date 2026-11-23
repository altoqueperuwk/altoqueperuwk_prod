-- Marketing bloque 3; requiere SQL92. Sin cambios a tarifas ni permisos asignados.
-- Primer hecho pierde bono; posteriores descuentan. Conceptos distintos acumulables.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_publicacion(p_url text)
RETURNS text LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog AS $$
DECLARE u text:=regexp_replace(btrim(p_url),'#.*$',''); ident text;
BEGIN
 IF u ~* '^https://(www\.)?(youtube\.com|youtu\.be)/' THEN
  ident:=coalesce(substring(u from '(?:[?&]v=|youtu\.be/|/shorts/)([A-Za-z0-9_-]+)'),'');
  IF ident<>'' THEN RETURN 'youtube:'||ident; END IF;
 ELSIF u ~* '^https://([a-z]+\.)?tiktok\.com/' THEN
  ident:=substring(u from '/video/([0-9]+)'); IF ident IS NOT NULL THEN RETURN 'tiktok:'||ident; END IF;
 ELSIF u ~* '^https://(www\.)?instagram\.com/' THEN
  ident:=substring(u from '/(?:reel|p|tv)/([A-Za-z0-9_-]+)'); IF ident IS NOT NULL THEN RETURN 'instagram:'||ident; END IF;
 END IF;
 RETURN regexp_replace(regexp_replace(u,'([?&])(utm_[^=&]+|fbclid)=[^&]*','\1','gi'),'[?&]+$','');
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_publicacion(text) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_revisor(p_id bigint,p_accion text DEFAULT 'CONSULTAR')
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE e public.tb_compensacion_evento%ROWTYPE; ctx jsonb; actor bigint; col bigint; rol bigint; sede bigint; dia date;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF e.id IS NULL OR e.datos->>'flujo' IS DISTINCT FROM 'MARKETING_CAPTURA_V1' THEN RAISE EXCEPTION 'Caso de Marketing inexistente'; END IF;
 SELECT id,id_rol INTO actor,rol FROM public.tb_usuario WHERE auth_user_id=auth.uid();
 ctx:=public.f_private_compensacion_contexto('BONO:'||(SELECT codigo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento),'CONSULTAR');
 col:=nullif(ctx->>'id_colaborador','')::bigint;
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN
  IF rol<>3 OR (SELECT codigo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento)<>'ALERTA_TEMPRANA' OR e.estado_evento='BORRADOR' THEN RAISE EXCEPTION 'Revision exclusiva de Administracion o Jefatura de la sede'; END IF;
  dia:=(e.fecha_evento AT TIME ZONE 'America/Lima')::date;sede:=(ctx->>'id_sucursal_alcance')::bigint;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
     JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4
     WHERE a.id_colaborador=e.id_colaborador_responsable AND a.id_sucursal=sede AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date))
   OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
     JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
     WHERE a.id_colaborador=col AND a.id_sucursal=sede AND ca.codigo LIKE 'JEFE%' AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date))
   THEN RAISE EXCEPTION 'La alerta no pertenece al equipo historico de su sede'; END IF;
 END IF;
 IF p_accion<>'CONSULTAR' AND (e.id_usuario_registra=actor OR col IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable)
    OR EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador WHERE id IN(e.id_colaborador_beneficiario,e.id_colaborador_responsable) AND id_usuario=actor)) THEN RAISE EXCEPTION 'El hecho requiere un revisor independiente'; END IF;
 RETURN ctx||jsonb_build_object('id_evento',p_id,'estado_evento',e.estado_evento);
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_revisor(bigint,text) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_visible(p_id bigint,p_ctx jsonb)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
BEGIN
 IF coalesce((p_ctx->>'es_super_admin')::boolean,false) OR EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.id=p_id AND e.id_colaborador_beneficiario=nullif(p_ctx->>'id_colaborador','')::bigint) THEN RETURN true; END IF;
 PERFORM public.f_private_compensacion_marketing_revisor(p_id);RETURN true;
EXCEPTION WHEN raise_exception THEN RETURN false;
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_visible(bigint,jsonb) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_evento_vigente(p_id bigint)
RETURNS boolean LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE e public.tb_compensacion_evento%ROWTYPE; tipo text;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF e.id IS NULL THEN RETURN false; END IF;
 IF e.datos->>'flujo' IS DISTINCT FROM 'MARKETING_CAPTURA_V1' AND NOT EXISTS(
  SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='DISENO_MARKETING'
  WHERE a.id_colaborador=e.id_colaborador_beneficiario AND (e.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN RETURN true; END IF;
 SELECT codigo INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento;
 IF tipo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') THEN
  PERFORM public.f_private_compensacion_marketing_validar(e.id);
  IF tipo='ALERTA_TEMPRANA' AND e.estado_evento IN('APROBADO','LIQUIDADO') AND e.datos#>>'{revision_marketing,id_concepto_descuento}' IS NULL THEN RETURN false; END IF;
  IF tipo='VIDEO_VIRAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>e.id AND x.id_tipo_evento=e.id_tipo_evento AND x.estado_evento IN('APROBADO','LIQUIDADO')
    AND public.f_private_compensacion_marketing_publicacion(x.datos#>>'{captura,publicacion}')=public.f_private_compensacion_marketing_publicacion(e.datos#>>'{captura,publicacion}') AND (x.fecha_registro,x.id)<(e.fecha_registro,e.id)) THEN RETURN false; END IF;
  IF tipo='ALERTA_TEMPRANA' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>e.id AND x.id_tipo_evento=e.id_tipo_evento AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_colaborador_responsable=e.id_colaborador_responsable
    AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(e.fecha_evento AT TIME ZONE 'America/Lima')::date
    AND lower(btrim(x.datos#>>'{captura,conversacion}'))=lower(btrim(e.datos#>>'{captura,conversacion}')) AND (x.fecha_registro,x.id)<(e.fecha_registro,e.id)) THEN RETURN false; END IF;
  RETURN true;
 ELSIF tipo='PROPUESTA_INNOVACION' THEN RETURN public.f_private_compensacion_innovacion_comprobada(p_id);
 ELSIF tipo='REFERIDO' THEN
  RETURN EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro JOIN public.tb_compensacion_referido r ON r.id=ro.id_referido
    JOIN public.tb_operacion_proceso o ON o.id=ro.id_operacion JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
    WHERE ro.id_evento=e.id AND r.estado_referido='VALIDADO' AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id)
      AND public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id)->>'pagada'='true' AND public.f_private_compensacion_referido_elegible(o,r.id_cliente,r.fecha_referencia,
      coalesce(t.configuracion->>'porcentaje_operacion_requerido',t.configuracion->>'tasa_operacion_requerida')::numeric)
      AND ro.monto_operacion_snapshot IS NOT DISTINCT FROM o.monto_deposito_cliente AND ro.porcentaje_operacion_snapshot IS NOT DISTINCT FROM o.comision_servicio
      AND ro.banco_snapshot IS NOT DISTINCT FROM o.nombre_banco_cliente AND ro.fecha_operacion_snapshot IS NOT DISTINCT FROM coalesce(o.fecha_pagado,o.fecha_deposito_cliente,o.fecha_registro));
 ELSIF tipo='TIKTOK_LIVE' AND e.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS' THEN RETURN false;
 END IF;
 RETURN true;
EXCEPTION WHEN raise_exception OR data_exception THEN RETURN false;
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_evento_vigente(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_alerta_cubierta(p_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento x ON x.id<>e.id
  AND x.id_colaborador_responsable=e.id_colaborador_responsable AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_penalidad_tipo IS NOT NULL
  AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(e.fecha_evento AT TIME ZONE 'America/Lima')::date
 WHERE e.id=p_id AND nullif(lower(btrim(e.datos#>>'{captura,conversacion}')),'') IS NOT NULL
 AND coalesce(x.criterios_validacion_snapshot->>'codigo_penalidad',x.datos#>>'{penalidad_tipo_snapshot,codigo}',(SELECT codigo FROM public.tb_compensacion_penalidad_tipo WHERE id=x.id_penalidad_tipo))=e.datos#>>'{revision_marketing,codigo_penalidad}'
 AND lower(btrim(coalesce(x.datos->>'conversacion',x.datos->>'pancake_conversacion_id',x.datos#>>'{captura,conversacion}',x.datos#>>'{operacion,conversacion}')))=lower(btrim(e.datos#>>'{captura,conversacion}'))
 AND coalesce((x.criterios_validacion_snapshot->>'importe_descuento')::numeric,x.importe_aprobado,0)>0);
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_alerta_cubierta(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_confirmar(p_id bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE e public.tb_compensacion_evento%ROWTYPE; pt public.tb_compensacion_penalidad_tipo%ROWTYPE; validacion jsonb;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 validacion:=public.f_private_compensacion_marketing_validar(p_id);
 IF (SELECT codigo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento)='ALERTA_TEMPRANA' THEN
  PERFORM public.f_private_compensacion_pagos_periodo_editable(e.id_colaborador_responsable,e.periodo_imputacion);
  SELECT p.* INTO STRICT pt FROM (SELECT ax.* FROM public.tb_compensacion_asignacion ax JOIN public.tb_estado es ON es.id=ax.id_estado AND upper(btrim(es.nombre))='ACTIVO'
    WHERE ax.id_colaborador=e.id_colaborador_responsable AND (e.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN ax.fecha_inicio AND coalesce(ax.fecha_fin,'infinity'::date)
    ORDER BY ax.fecha_inicio DESC,ax.id DESC LIMIT 1) a
  CROSS JOIN LATERAL public.f_private_compensacion_penalidades_fecha(a.id_plan,(e.fecha_evento AT TIME ZONE 'America/Lima')::date) p
  JOIN public.tb_estado es ON es.id=p.id_estado AND upper(btrim(es.nombre))='ACTIVO'
  WHERE p.id_cargo=a.id_cargo AND p.codigo=CASE WHEN e.datos#>>'{captura,motivo_tipo}'='ERROR_DATOS' THEN 'ATC_ERROR_DATOS' ELSE 'ATC_ABANDONO_CHAT' END
  ORDER BY p.id DESC LIMIT 1;
  validacion:=validacion||jsonb_build_object('id_penalidad_tipo',pt.id,'id_concepto_descuento',pt.id_concepto_descuento,'importe_descuento',e.importe_aprobado,'codigo_penalidad',pt.codigo,'deduplicacion','CONVERSACION_RESPONSABLE_DIA');
 END IF;
 UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('revision_marketing',validacion||jsonb_build_object('fecha',clock_timestamp(),'id_usuario',(SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()))) WHERE id=e.id;
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_confirmar(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_descuentos(p_periodo bigint,p_col bigint)
RETURNS SETOF jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT jsonb_build_object('id_asignacion',NULL,'id_plan_version',NULL,'id_concepto',co.id,'id_regla',NULL,'tipo_origen','EVENTO',
 'clave_origen','MARKETING_ALERTA_DESCUENTO:'||e.id,'id_evento',e.id,'id_jornada',NULL,'id_operacion',NULL,'id_excepcion',NULL,
 'concepto_codigo',co.codigo,'concepto_nombre','Alerta Temprana Confirmada','categoria',co.categoria,'naturaleza','DESCUENTO',
 'regla_snapshot',e.datos->'revision_marketing','formula_snapshot','Contrapartida unica del bono al detector del mismo expediente',
 'base_calculo',1,'cantidad',1,'tarifa',e.importe_aprobado,'importe',e.importe_aprobado,
 'datos_origen',jsonb_build_object('id_penalidad_tipo',e.datos#>'{revision_marketing,id_penalidad_tipo}','codigo_penalidad',e.datos#>>'{revision_marketing,codigo_penalidad}','fecha_evento',e.fecha_evento,'hecho_clave',e.datos->>'hecho_clave'))
 FROM public.tb_compensacion_periodo pe JOIN public.tb_compensacion_evento e ON e.periodo_imputacion=pe.periodo AND e.id_colaborador_responsable=p_col
 JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo='ALERTA_TEMPRANA'
 JOIN public.tb_compensacion_concepto co ON co.id=(e.datos#>>'{revision_marketing,id_concepto_descuento}')::bigint
 WHERE pe.id=p_periodo AND e.estado_evento='APROBADO' AND public.f_private_compensacion_marketing_evento_vigente(e.id)
 AND NOT public.f_private_compensacion_marketing_alerta_cubierta(e.id);
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_descuentos(bigint,bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_consolidado(p_id bigint)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion_detalle d JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion
 WHERE d.id_evento=p_id AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_consolidado(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_marketing_revision(p_id bigint,p_decision text,p_motivo text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; e public.tb_compensacion_evento%ROWTYPE; paso integer;
BEGIN
 ctx:=public.f_private_compensacion_marketing_revisor(p_id,'REVISAR');
 IF length(btrim(coalesce(p_motivo,'')))<10 THEN RAISE EXCEPTION 'Explica el motivo de revision (minimo diez caracteres)'; END IF;
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id;
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=e.periodo_imputacion) THEN RAISE EXCEPTION 'Abre el periodo en Sueldos antes de revisar'; END IF;
 PERFORM public.f_private_compensacion_pagos_periodo_editable(e.id_colaborador_beneficiario,e.periodo_imputacion);
 IF e.id_colaborador_responsable IS NOT NULL THEN PERFORM public.f_private_compensacion_pagos_periodo_editable(e.id_colaborador_responsable,e.periodo_imputacion); END IF;
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 IF p_decision='ANULADO' THEN
  IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) OR e.estado_evento NOT IN('APROBADO','PENDIENTE') THEN RAISE EXCEPTION 'Solo Administracion puede anular un caso no consolidado'; END IF;
  SELECT coalesce(max(numero_paso),0)+1 INTO paso FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
  VALUES(p_id,paso,'ANULACION','ANULADO',btrim(p_motivo),(ctx->>'id_usuario')::bigint,jsonb_build_object('estado_anterior',e.estado_evento,'importe_anterior',e.importe_aprobado,'consecuencias_enlazadas',true));
  UPDATE public.tb_compensacion_evento SET estado_evento='ANULADO',fecha_actualizacion=clock_timestamp() WHERE id=p_id;
  RETURN jsonb_build_object('id',p_id,'estado_evento','ANULADO');
 END IF;
 IF p_decision NOT IN('APROBADO','RECHAZADO') THEN RAISE EXCEPTION 'Decision invalida'; END IF;
 RETURN public.f_post_tb_compensacion_evento_resolver(p_id,p_decision,p_motivo,0,1);
END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_marketing_revision(bigint,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_marketing_revision(bigint,text,text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_avisar(p_id bigint)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE e public.tb_compensacion_evento%ROWTYPE; jefe record; paso integer;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
 IF e.estado_evento<>'PENDIENTE' OR (SELECT codigo FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento)<>'ALERTA_TEMPRANA' THEN RETURN; END IF;
 FOR jefe IN SELECT DISTINCT c.id FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo LIKE 'JEFE%'
 JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=3
 JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
 WHERE a.id_sucursal=e.id_sucursal_origen AND (e.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
 LOOP
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_revision WHERE id_evento=e.id AND etapa='AVISO_JEFATURA' AND datos_decision->>'id_colaborador_destino'=jefe.id::text) THEN
   SELECT coalesce(max(numero_paso),0)+1 INTO paso FROM public.tb_compensacion_evento_revision WHERE id_evento=e.id;
   INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
   VALUES(e.id,paso,'AVISO_JEFATURA','ENVIADO','Alerta disponible en la bandeja de Jefatura',e.id_usuario_registra,jsonb_build_object('id_colaborador_destino',jefe.id,'canal','BANDEJA_INTERNA','fecha',clock_timestamp()));
  END IF;
 END LOOP;
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_avisar(bigint) FROM PUBLIC,anon,authenticated;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_validar(p_evento bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE e public.tb_compensacion_evento%ROWTYPE; t text; camp public.tb_compensacion_marketing_campana%ROWTYPE; cfg jsonb; op jsonb; anterior timestamptz; pago timestamptz;
BEGIN
 SELECT * INTO e FROM public.tb_compensacion_evento WHERE id=p_evento;
 SELECT codigo INTO t FROM public.tb_compensacion_evento_tipo WHERE id=e.id_tipo_evento;
 IF e.id IS NULL OR e.datos->>'flujo' IS DISTINCT FROM 'MARKETING_CAPTURA_V1' THEN RAISE EXCEPTION 'El caso requiere captura de Marketing trazable'; END IF;
 IF coalesce(jsonb_array_length(e.evidencia),0)=0 THEN RAISE EXCEPTION 'Adjunta evidencia antes de revisar'; END IF;
 IF t IN('VIDEO_VIRAL','RECUPERACION_CLIENTE') THEN
  SELECT * INTO camp FROM public.tb_compensacion_marketing_campana WHERE id=(e.datos#>>'{captura,campana_id}')::bigint AND id_colaborador=e.id_colaborador_beneficiario;
  IF camp.id IS NULL THEN RAISE EXCEPTION 'Campana no disponible'; END IF;
 END IF;
 IF t='VIDEO_VIRAL' THEN
  cfg:=e.criterios_validacion_snapshot#>'{regla_registro,configuracion}';
  IF cfg->>'vistas_minimas' IS NULL OR cfg->>'reacciones_minimas' IS NULL OR cfg->>'comentarios_minimos' IS NULL THEN RAISE EXCEPTION 'Falta la configuracion de metricas'; END IF;
  IF date_trunc('month',e.fecha_evento AT TIME ZONE 'America/Lima') IS DISTINCT FROM date_trunc('month',(e.datos->>'fecha_medicion')::timestamptz AT TIME ZONE 'America/Lima') THEN RAISE EXCEPTION 'La medicion debe corresponder al mes de publicacion'; END IF;
  IF (e.datos#>>'{captura,vistas}')::bigint<(cfg->>'vistas_minimas')::bigint OR (e.datos#>>'{captura,likes}')::bigint<(cfg->>'reacciones_minimas')::bigint
   OR (e.datos#>>'{captura,comentarios}')::bigint<(cfg->>'comentarios_minimos')::bigint THEN RAISE EXCEPTION 'El video aun no cumple los tres minimos'; END IF;
  RETURN jsonb_build_object('tipo',t,'campana',camp.id,'metricas',cfg);
 ELSIF t='RECUPERACION_CLIENTE' THEN
  op:=public.f_private_compensacion_marketing_operacion((e.datos#>>'{captura,operacion_id}')::bigint,e.datos#>>'{captura,dni}');
  IF op IS NULL OR op->>'pagada'<>'true' THEN RAISE EXCEPTION 'La operacion final debe estar pagada'; END IF;
  pago:=(op->>'fecha_pago')::timestamptz;
  IF date_trunc('month',e.fecha_evento AT TIME ZONE 'America/Lima') IS DISTINCT FROM date_trunc('month',pago AT TIME ZONE 'America/Lima') THEN RAISE EXCEPTION 'La recuperacion debe imputarse al mes del pago'; END IF;
  IF camp.fecha_registro>pago OR camp.fecha_inicio>(pago AT TIME ZONE 'America/Lima')::date THEN RAISE EXCEPTION 'La campana debe estar registrada antes del retorno'; END IF;
  SELECT max((d->>'fecha_pago')::timestamptz) INTO anterior FROM public.tb_operacion_proceso o
  CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) d
  WHERE o.id_cliente=(op->>'id_cliente')::bigint AND o.id<>(op->>'id')::bigint AND d->>'pagada'='true' AND (d->>'fecha_pago')::timestamptz<pago;
  IF anterior IS NULL OR pago-anterior<=interval '60 days' THEN RAISE EXCEPTION 'Requiere historial previo y mas de 60 dias sin operar'; END IF;
  RETURN jsonb_build_object('tipo',t,'operacion',op,'pago_anterior',anterior,'dias_inactivo',extract(epoch from pago-anterior)/86400);
 ELSIF t='ALERTA_TEMPRANA' THEN
  IF e.datos#>>'{captura,motivo_tipo}'='CHAT_SIN_RESPUESTA' AND e.fecha_registro-(e.datos#>>'{captura,desde}')::timestamptz<=interval '20 minutes' THEN RAISE EXCEPTION 'El chat debe superar veinte minutos sin respuesta al reportar'; END IF;
  RETURN jsonb_build_object('tipo',t,'responsable',e.id_colaborador_responsable,'requiere_confirmacion_humana',true);
 ELSE RAISE EXCEPTION 'Concepto de Marketing invalido'; END IF;
END; $function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_descuento_incidente(p_id_evento bigint)
 RETURNS numeric
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  ev public.tb_compensacion_evento%ROWTYPE;
  pt public.tb_compensacion_penalidad_tipo%ROWTYPE;
  dia date;
  mes date;
  perdio boolean;
BEGIN
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Incidencia inexistente'; END IF;
  pt:=public.f_private_compensacion_incidencia_penalidad_registrada(p_id_evento);
  IF pt.codigo IS NULL OR pt.codigo NOT IN ('MKT_UNIFORME','MKT_INDISCIPLINA') THEN
    RAISE EXCEPTION 'El calculo cronologico solo aplica a uniforme e indisciplina de Marketing';
  END IF;
  dia:=(ev.fecha_evento AT TIME ZONE 'America/Lima')::date;
  mes:=date_trunc('month',dia)::date;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN
    RAISE EXCEPTION 'La incidencia debe imputarse al mes del hecho';
  END IF;
  IF ev.estado_evento NOT IN ('PENDIENTE','APROBADO','LIQUIDADO') THEN RETURN 0::numeric; END IF;

  -- Validar el cargo del responsable a la fecha del hecho, no el rol del actor
  -- administrativo que resuelve ni la sede actual del usuario de Marketing.
  -- La ultima asignacion activa vigente debe corresponder a la penalidad registrada.
  IF NOT EXISTS (
    SELECT 1 FROM (
      SELECT a.id_cargo FROM public.tb_compensacion_asignacion a
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      WHERE a.id_colaborador=ev.id_colaborador_responsable
        AND dia BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1
    ) vigente
    JOIN public.tb_compensacion_cargo ca ON ca.id=vigente.id_cargo
    WHERE ca.codigo='DISENO_MARKETING' AND ca.id=pt.id_cargo
  ) THEN RAISE EXCEPTION 'La incidencia requiere cargo DISENO_MARKETING vigente para el responsable'; END IF;

  -- Orden cronologico (fecha_evento,id), no orden de aprobacion. El candidato
  -- puede estar PENDIENTE; los antecedentes solo APROBADO/LIQUIDADO, excluyendo self.
  -- Uniforme: una sola multa por persona/dia, incluso entre versiones de PT.
  IF pt.codigo='MKT_UNIFORME' AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)='MKT_UNIFORME'
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date=dia
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
  ) THEN RETURN 0::numeric; END IF;

  SELECT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ant
    LEFT JOIN public.tb_compensacion_penalidad_tipo ap ON ap.id=ant.id_penalidad_tipo
    WHERE ant.id<>ev.id AND ant.id_colaborador_responsable=ev.id_colaborador_responsable
      AND ant.estado_evento IN ('APROBADO','LIQUIDADO')
      AND ant.periodo_imputacion=mes
      AND (ant.fecha_evento AT TIME ZONE 'America/Lima')::date>=mes
      AND (ant.fecha_evento,ant.id)<(ev.fecha_evento,ev.id)
      AND coalesce(ant.criterios_validacion_snapshot->>'codigo_penalidad',
        ant.datos#>>'{penalidad_tipo_snapshot,codigo}',ap.codigo)
          IN ('MKT_UNIFORME','MKT_INDISCIPLINA')
  ) OR EXISTS (
    -- Una tardanza confirmada mayor a cinco minutos pierde puntualidad;
    -- solo dias previos del mismo mes habilitan multa para este candidato.
    SELECT 1 FROM public.tb_asistencia_jornada j
    LEFT JOIN public.tb_asistencia_carga c ON c.id=j.id_carga
    WHERE j.id_colaborador=ev.id_colaborador_responsable AND j.fecha>=mes AND j.fecha<=dia AND j.entrada_real<ev.fecha_evento
      AND (j.id_carga IS NULL OR c.estado_carga='CONFIRMADA')
      AND j.estado_dia NOT IN ('PENDIENTE','DATOS_INCONSISTENTES','SIN_MARCACION')
      AND j.entrada_real>j.entrada_programada+interval '5 minutes'
  ) INTO perdio;
  -- Importe de la PT registrada (snapshot), nunca una tarifa fija nueva.
  RETURN CASE WHEN perdio THEN pt.monto_referencia ELSE 0::numeric END;
END;
$function$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_descuento_incidente(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_resolver(p_id bigint, p_decision character varying, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id_actor bigint;
  v_id_colaborador_actor bigint;
  v_decision character varying := UPPER(TRIM(COALESCE(p_decision, '')));
  v_paso integer;
  v_snapshot jsonb;
  v_importe_descuento numeric;
  v_revision_admin boolean := false;
BEGIN
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  v_contexto := public.f_private_compensacion_incidencia_validar_alcance(
    p_id,
    CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;
  v_penalidad := public.f_private_compensacion_incidencia_penalidad_registrada(p_id);

  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver incidencias pendientes';
  END IF;

  IF v_id_actor = v_evento.id_usuario_registra
     OR v_id_colaborador_actor IN (
       v_evento.id_colaborador_beneficiario,
       v_evento.id_colaborador_responsable
     ) THEN
    RAISE EXCEPTION 'El reportante, el responsable o el registrador no pueden resolver la incidencia';
  END IF;

  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo del rechazo';
  END IF;

  IF v_decision = 'APROBADO'
     AND v_penalidad.requiere_respuesta
     AND NOT EXISTS (
       SELECT 1 FROM public.tb_compensacion_evento_revision
       WHERE id_evento = p_id
         AND etapa = 'DESCARGO'
         AND numero_paso > COALESCE((
           SELECT MAX(enviado.numero_paso)
           FROM public.tb_compensacion_evento_revision enviado
           WHERE enviado.id_evento = p_id
             AND enviado.decision = 'ENVIADO'
         ), 0)
     ) THEN
    RAISE EXCEPTION 'La penalidad requiere el descargo previo del responsable';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo = v_evento.periodo_imputacion
      AND pe.estado_periodo = 'CERRADO'
  ) THEN
    RAISE EXCEPTION 'El periodo de imputacion ya esta cerrado';
  END IF;

  IF v_decision = 'APROBADO' THEN
    -- Orden fijo: tipo (evidencia compartida), despues persona/mes
    -- (uniforme/indisciplina entre tipos o versiones). Antes de leer confirmados.
    PERFORM pg_advisory_xact_lock(hashtextextended(
      'compensacion:incidencia:tipo:'||v_evento.id_penalidad_tipo::text,0));
    PERFORM pg_advisory_xact_lock(hashtextextended(
      'compensacion:incidencia:persona:'||v_evento.id_colaborador_responsable::text
      ||':'||v_evento.periodo_imputacion::text,0));
  END IF;

  IF v_decision = 'APROBADO' AND EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento_referencia actual
    JOIN public.tb_compensacion_evento_referencia otra
      ON otra.id_evento <> actual.id_evento
     AND (
       (actual.id_operacion IS NOT NULL AND otra.id_operacion = actual.id_operacion)
       OR (
         actual.identificador_externo IS NOT NULL
         AND otra.tipo_referencia = actual.tipo_referencia
         AND otra.identificador_externo = actual.identificador_externo
       )
     )
    JOIN public.tb_compensacion_evento ev_otra ON ev_otra.id = otra.id_evento
    WHERE actual.id_evento = p_id
      AND ev_otra.id_penalidad_tipo = v_evento.id_penalidad_tipo
      AND ev_otra.estado_evento IN ('APROBADO', 'LIQUIDADO')
  ) THEN
    RAISE EXCEPTION 'La evidencia ya tiene una penalidad aprobada del mismo tipo';
  END IF;

  IF v_decision = 'APROBADO' THEN
    v_importe_descuento := v_penalidad.monto_referencia;
    IF v_penalidad.codigo IN ('JEFE_UNIFORME','JEFE_INDISCIPLINA') THEN
      v_importe_descuento := public.f_private_compensacion_jefatura_descuento_incidente(p_id);
    ELSIF v_penalidad.codigo = 'JEFE_ERROR_CUADRO' THEN
      SELECT EXISTS (SELECT 1 FROM public.tb_usuario u WHERE u.id=v_id_actor
        AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))) INTO v_revision_admin;
      IF NOT v_revision_admin OR NULLIF(TRIM(p_comentario),'') IS NULL THEN
        RAISE EXCEPTION 'El error de cuadro requiere confirmacion administrativa explicita y comentario';
      END IF;
      -- Confirma el hecho; el importe mensual depende de todas las comisiones.
      v_importe_descuento := 0;
    END IF;
    v_snapshot := jsonb_build_object(
      'id_penalidad_tipo', v_penalidad.id,
      'codigo_penalidad', v_penalidad.codigo,
      'id_plan_version', v_penalidad.id_plan_version,
      'id_concepto_descuento', v_penalidad.id_concepto_descuento,
      'importe_descuento', v_importe_descuento,
      'id_colaborador_responsable', v_evento.id_colaborador_responsable,
      'id_concepto_bono_reportante', v_penalidad.id_concepto_bono_reportante,
      'importe_bono_reportante', CASE WHEN v_evento.datos->>'rol_reportante_registro'='5'
        THEN 0 ELSE COALESCE(v_penalidad.monto_bono_reportante, 0) END,
      'id_colaborador_reportante', v_evento.id_colaborador_beneficiario,
      'categoria', v_tipo.categoria,
      'configuracion_penalidad', v_penalidad.configuracion,
      'fecha_decision', now()
    );
    IF v_penalidad.codigo IN ('JEFE_UNIFORME','JEFE_INDISCIPLINA') THEN
      v_snapshot := v_snapshot || jsonb_build_object(
        'politica_descuento','JEFE_CRONOLOGICO_V1','pierde_bono_puntualidad',true,
        'orden_hechos','fecha_evento,id','recalcular_en_preliquidacion',true);
    ELSIF v_penalidad.codigo = 'JEFE_ERROR_CUADRO' THEN
      v_snapshot := v_snapshot || jsonb_build_object('revision_admin_confirmada',true,
        'id_usuario_revision_admin',v_id_actor,'calculo_mensual','JEFE_ERROR_CUADRO');
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(CIERRE_INCOMPLETO|RETRASO_VOUCHER|DESCUADRE|ERROR_PAGO_CRITICO)$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL OR jsonb_array_length(v_evento.evidencia)=0 THEN
        RAISE EXCEPTION 'El control de Pagos requiere evidencia y revision administrativa independiente'; END IF;
      IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia ref JOIN public.tb_operacion_proceso o ON o.id=ref.id_operacion
        JOIN public.tb_compensacion_colaborador responsable ON responsable.id=v_evento.id_colaborador_responsable
        WHERE ref.id_evento=p_id AND ref.tipo_referencia='OPERACION' AND coalesce(o.id_usuario_gestor,o.id_usuario)=responsable.id_usuario) THEN
        RAISE EXCEPTION 'Vincula la operacion del gestor responsable'; END IF;
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(CIERRE_INCOMPLETO|RETRASO_VOUCHER)$' AND NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento_referencia ref JOIN public.tb_operacion_proceso o ON o.id=ref.id_operacion
      CROSS JOIN LATERAL public.f_private_compensacion_pagos_fuentes(v_evento.id_colaborador_responsable,(o.fecha_pagado AT TIME ZONE 'America/Lima')::date) f
      WHERE ref.id_evento=p_id AND (f->>'id')::bigint=o.id AND f->>'pagada'='true' AND v_evento.fecha_evento>(f->>'limite')::timestamptz
        AND CASE WHEN v_penalidad.codigo ~ '_CIERRE_INCOMPLETO$' THEN f->>'cierre_estado' IN('POR_REVISAR','FUERA_DE_PLAZO')
          ELSE f->>'entrega_tardia'='true' OR (f->>'entrega_id' IS NULL AND now()>(f->>'limite')::timestamptz) END) THEN
      RAISE EXCEPTION 'No se acredita incumplimiento del plazo de 48 horas'; END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN
      v_importe_descuento:=public.f_private_compensacion_pagos_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','PAGOS_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_ERROR_CUADRO$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL THEN
        RAISE EXCEPTION 'Cuadro de Pagos requiere revision administrativa motivada'; END IF;
      v_importe_descuento:=0;
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',0,'revision_admin_confirmada',true,'id_usuario_revision_admin',v_id_actor,'calculo_mensual','PAGOS_ERROR_CUADRO');
    END IF;
    IF v_penalidad.codigo ~ '^PAG_[A-Z_]+_ERROR_PAGO_CRITICO$' THEN
      IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL
        OR coalesce(v_evento.datos->>'monto_perdido','') !~ '^[0-9]+(\.[0-9]{1,2})?$'
        OR (v_evento.datos->>'monto_perdido')::numeric<=0 THEN
        RAISE EXCEPTION 'Error critico requiere perdida monetaria sustentada y revision administrativa'; END IF;
      IF coalesce((v_evento.datos->>'cuotas')::integer,1)<>1 THEN
        RAISE EXCEPTION 'El fraccionamiento requiere plan de ajustes mensual autorizado, no un descuento total automatico'; END IF;
      v_importe_descuento:=greatest(v_penalidad.monto_referencia,(v_evento.datos->>'monto_perdido')::numeric);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'monto_perdido',(v_evento.datos->>'monto_perdido')::numeric,'base_calculo','MONTO_PERDIDO','revision_admin_confirmada',true);
    END IF;
    IF v_penalidad.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN
      PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
      v_importe_descuento:=public.f_private_compensacion_marketing_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','MARKETING_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo IN('ATC_ERROR_DATOS','ATC_ABANDONO_CHAT') AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x
      WHERE x.datos->>'flujo'='MARKETING_CAPTURA_V1' AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_colaborador_responsable=v_evento.id_colaborador_responsable
        AND x.datos#>>'{revision_marketing,codigo_penalidad}'=v_penalidad.codigo
        AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND lower(btrim(x.datos#>>'{captura,conversacion}'))=lower(btrim(coalesce(v_evento.datos->>'conversacion',v_evento.datos->>'pancake_conversacion_id',v_evento.datos#>>'{captura,conversacion}',v_evento.datos#>>'{operacion,conversacion}')))) THEN
      PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
    END IF;
    IF v_penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN
      v_importe_descuento:=public.f_private_compensacion_facturacion_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,
        'politica_descuento','FACTURACION_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'APROBADO',
        base_calculo = 1,
        cantidad = 1,
        tarifa_aplicada = v_importe_descuento,
        importe_aprobado = v_importe_descuento,
        criterios_validacion_snapshot = v_snapshot,
        fecha_actualizacion = now()
    WHERE id = p_id;
  ELSE
    v_snapshot := jsonb_build_object(
      'estado_anterior', 'PENDIENTE',
      'motivo', TRIM(p_comentario),
      'fecha_decision', now()
    );

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'RECHAZADO', fecha_actualizacion = now()
    WHERE id = p_id;
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'DECISION_SEDE', v_decision,
    NULLIF(TRIM(p_comentario), ''), v_id_actor, v_snapshot
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', v_decision,
    'importe_descuento', CASE
      WHEN v_decision = 'APROBADO' THEN v_importe_descuento ELSE NULL
    END,
    'importe_bono_reportante', CASE
      WHEN v_decision = 'APROBADO' THEN COALESCE((v_snapshot->>'importe_bono_reportante')::numeric,0)
      ELSE NULL
    END,
    'mensaje', CASE
      WHEN v_decision = 'APROBADO' THEN 'Incidencia aprobada con efectos congelados'
      ELSE 'Incidencia rechazada'
    END
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_jefatura_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 SELECT coalesce(p_ruta NOT LIKE '/compensaciones/%' OR p_ruta=ANY(ARRAY[
 '/compensaciones/resumen','/compensaciones/colaboradores','/compensaciones/asistencia','/compensaciones/calificaciones',
 '/compensaciones/llamadas','/compensaciones/atenciones','/compensaciones/referidos','/compensaciones/tarjetas-erroneas',
 '/compensaciones/incidencias','/compensaciones/evidencias','/compensaciones/auditoria-activa','/compensaciones/mis-bonos-descuentos',
 '/compensaciones/otros-bonos/alerta_temprana','/compensaciones/otros-bonos/bono_puntualidad','/compensaciones/otros-bonos/liderazgo_subordinado',
 '/compensaciones/otros-bonos/meta_sede_safetypay','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/tiktok_live'
 ]::text[]),false);
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_validar_alcance(p_id_evento bigint, p_accion character varying, p_bloquear boolean DEFAULT false)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_contexto jsonb;
  v_alcance character varying;
  v_id_colaborador_actor bigint;
  v_id_sucursal_alcance bigint;
  v_periodo_bloqueado date;
BEGIN
  IF coalesce(p_bloquear,false) AND upper(p_accion) IN('APROBAR','REVISAR') AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento WHERE id=p_id_evento AND datos->>'flujo'='MARKETING_CAPTURA_V1')
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_periodo p ON p.periodo=e.periodo_imputacion WHERE e.id=p_id_evento) THEN
    RAISE EXCEPTION 'Abre el periodo en Sueldos antes de revisar'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE ev.id=p_id_evento AND t.codigo='ALERTA_TEMPRANA' AND ev.datos->>'flujo'='MARKETING_CAPTURA_V1')
    AND upper(p_accion) IN('APROBAR','REVISAR','CONSULTAR')
    AND EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=3 AND NOT coalesce(flag_super_admin,false)) THEN
    v_contexto:=public.f_private_compensacion_marketing_revisor(p_id_evento,upper(p_accion));
    IF p_bloquear THEN
      SELECT periodo_imputacion INTO v_periodo_bloqueado FROM public.tb_compensacion_evento WHERE id=p_id_evento;
      PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=v_periodo_bloqueado ORDER BY pe.id FOR UPDATE;
      PERFORM id FROM public.tb_compensacion_evento WHERE id=p_id_evento FOR UPDATE;
    END IF;
    RETURN v_contexto;
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE ev.id=p_id_evento AND t.categoria='LLAMADA') THEN
    v_contexto:=public.f_private_compensacion_llamada_contexto(p_accion);
  ELSE
    v_contexto := public.f_private_compensacion_evento_contexto(
      (SELECT id_tipo_evento FROM public.tb_compensacion_evento WHERE id=p_id_evento), p_accion);
  END IF;
  IF COALESCE(p_bloquear, false) THEN
    -- Mismo orden que Cierres: periodo antes del evento, evitando inversion de locks.
    SELECT periodo_imputacion INTO v_periodo_bloqueado
    FROM public.tb_compensacion_evento WHERE id=p_id_evento;
    PERFORM pe.id FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo=v_periodo_bloqueado ORDER BY pe.id FOR UPDATE;
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento
    FOR UPDATE;
    IF v_evento.periodo_imputacion IS DISTINCT FROM v_periodo_bloqueado THEN
      RAISE EXCEPTION 'El periodo del evento cambio durante la revision. Intente nuevamente';
    END IF;
  ELSE
    SELECT * INTO v_evento
    FROM public.tb_compensacion_evento
    WHERE id = p_id_evento;
  END IF;

  IF v_evento.id IS NULL THEN
    RAISE EXCEPTION 'El evento de compensacion no existe';
  END IF;

  IF upper(btrim(p_accion)) IN ('REGISTRAR','APROBAR') AND EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_tipo t WHERE t.id=v_evento.id_tipo_evento AND t.codigo='BONO_PUNTUALIDAD'
  ) THEN
    RAISE EXCEPTION 'El bono de puntualidad se calcula automaticamente desde Asistencia';
  END IF;

  IF EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo
    WHERE id=v_evento.id_tipo_evento AND codigo='PROPUESTA_INNOVACION') THEN
    PERFORM public.f_private_compensacion_innovacion_actor(v_evento, v_contexto, p_accion);
  END IF;

  -- Jefatura revisa la primera operacion del equipo; adicionales y reversas son administrativos.
  -- Se aplica tambien a RPC genericas para impedir saltarse la pantalla especializada.
  IF upper(btrim(p_accion)) IN ('APROBAR','REVISAR')
     AND NOT COALESCE((v_contexto->>'es_super_admin')::boolean,false)
     AND v_evento.datos ? 'id_referido'
     AND EXISTS (SELECT 1 FROM public.tb_compensacion_evento_tipo t
       WHERE t.id=v_evento.id_tipo_evento AND t.categoria='REFERIDO') THEN
    RAISE EXCEPTION 'Las operaciones adicionales del referido requieren Administracion';
  END IF;

  v_alcance := v_contexto ->> 'alcance';
  v_id_colaborador_actor := NULLIF(
    v_contexto ->> 'id_colaborador',
    ''
  )::bigint;
  v_id_sucursal_alcance := NULLIF(
    v_contexto ->> 'id_sucursal_alcance',
    ''
  )::bigint;

  IF NOT public.f_private_compensacion_equipo_visible(v_contexto,coalesce(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable),(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date) THEN
    IF NOT coalesce(v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable),false) THEN
      RAISE EXCEPTION 'El registro no pertenece a su equipo vigente';
    END IF;
  END IF;
  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('REGISTRAR','EDITAR')
    AND v_evento.id_usuario_registra IS DISTINCT FROM (v_contexto->>'id_usuario')::bigint
    AND v_evento.id_colaborador_beneficiario IS DISTINCT FROM v_id_colaborador_actor THEN
    RAISE EXCEPTION 'Solo puede modificar registros propios; la supervision no concede edicion del equipo';
  END IF;
  IF v_alcance='SEDE' AND upper(btrim(p_accion)) IN('APROBAR','REVISAR') THEN
    IF v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable) OR v_evento.id_usuario_registra=(v_contexto->>'id_usuario')::bigint THEN
      RAISE EXCEPTION 'Jefatura no puede resolver ingresos propios ni registros que ella misma creo';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador JOIN public.tb_usuario u ON u.id=c.id_usuario
      WHERE a.id_colaborador=v_evento.id_colaborador_beneficiario AND a.id_sucursal=v_id_sucursal_alcance
        AND u.id_rol=4 AND a.fecha_inicio<=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date)) THEN
      RAISE EXCEPTION 'Jefatura solo puede resolver registros del personal ATC de su sede';
    END IF;
  END IF;

  IF v_alcance = 'PROPIO'
     AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_beneficiario
     AND v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo puede acceder a sus propios eventos';
  END IF;

  IF v_alcance = 'SEDE'
     AND v_evento.id_sucursal_origen IS DISTINCT FROM v_id_sucursal_alcance
     AND v_evento.id_sucursal_responsable IS DISTINCT FROM v_id_sucursal_alcance
     AND NOT EXISTS (
       SELECT 1
       FROM public.tb_compensacion_asignacion a
       WHERE a.id_colaborador IN (
           v_evento.id_colaborador_beneficiario,
           v_evento.id_colaborador_responsable
         )
         AND a.id_sucursal = v_id_sucursal_alcance
         AND a.fecha_inicio <= v_evento.fecha_evento::date
         AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_evento.fecha_evento::date)
     ) THEN
    RAISE EXCEPTION 'El evento no pertenece a su sede autorizada';
  END IF;

  RETURN v_contexto || jsonb_build_object(
    'id_evento', v_evento.id,
    'estado_evento', v_evento.estado_evento
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_evento_resolver(p_id bigint, p_decision character varying, p_comentario text DEFAULT NULL::text, p_base_calculo numeric DEFAULT NULL::numeric, p_cantidad numeric DEFAULT NULL::numeric)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_regla public.tb_compensacion_regla%ROWTYPE;
  v_id_actor bigint;
  v_decision character varying := UPPER(TRIM(COALESCE(p_decision, '')));
  v_id_asignacion bigint;
  v_id_plan_version bigint;
  v_id_cargo bigint;
  v_id_sucursal bigint;
  v_base numeric(16, 4);
  v_cantidad numeric(16, 4);
  v_valor_rango numeric(16, 4);
  v_tarifa numeric(16, 6);
  v_importe numeric(14, 2);
  v_paso integer;
  v_snapshot jsonb;
  v_meta jsonb;
  v_meta_plan bigint;
  v_tope_jefatura numeric;
  v_acumulado_jefatura numeric;
  v_economia_innovacion jsonb;
  v_chats_meta jsonb;
BEGIN
  IF v_decision NOT IN ('APROBADO', 'RECHAZADO') THEN
    RAISE EXCEPTION 'La decision debe ser APROBADO o RECHAZADO';
  END IF;

  v_contexto := public.f_private_compensacion_evento_validar_alcance(
    p_id,
    CASE WHEN v_decision = 'APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END,
    true
  );
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;

  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id = p_id;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id = v_evento.id_tipo_evento;

  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se pueden resolver eventos pendientes';
  END IF;

  IF v_id_actor = v_evento.id_usuario_registra THEN
    RAISE EXCEPTION 'El usuario que registro el evento no puede resolverlo';
  END IF;

  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'Debe indicar el motivo del rechazo';
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_compensacion_periodo pe
    WHERE pe.periodo = v_evento.periodo_imputacion
      AND pe.estado_periodo = 'CERRADO'
  ) THEN
    RAISE EXCEPTION 'El periodo de imputacion ya se encuentra cerrado';
  END IF;

  IF v_tipo.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') THEN
    PERFORM public.f_private_compensacion_marketing_revisor(p_id,'REVISAR');
    IF coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Requiere revision independiente con motivo'; END IF;
    IF coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN RAISE EXCEPTION 'El caso reconoce una sola unidad'; END IF;
    PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_beneficiario,v_evento.periodo_imputacion);
    IF v_decision='APROBADO' THEN
      PERFORM public.f_private_compensacion_marketing_validar(p_id);
      IF v_tipo.codigo='VIDEO_VIRAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>p_id AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_tipo_evento=v_tipo.id
        AND public.f_private_compensacion_marketing_publicacion(x.datos#>>'{captura,publicacion}')=public.f_private_compensacion_marketing_publicacion(v_evento.datos#>>'{captura,publicacion}')) THEN RAISE EXCEPTION 'La publicacion ya obtuvo este bono'; END IF;
      IF v_tipo.codigo='ALERTA_TEMPRANA' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>p_id AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_tipo_evento=v_tipo.id
        AND x.id_colaborador_responsable=v_evento.id_colaborador_responsable AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND lower(btrim(x.datos#>>'{captura,conversacion}'))=lower(btrim(v_evento.datos#>>'{captura,conversacion}'))) THEN RAISE EXCEPTION 'La conversacion ya tiene una alerta reconocida para ese asesor y dia'; END IF;
      IF v_evento.id_colaborador_responsable IS NOT NULL THEN PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion); END IF;
    END IF;
  END IF;
  IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_decision='APROBADO' THEN
    IF NULLIF(btrim(p_comentario),'') IS NULL THEN RAISE EXCEPTION 'Indique el motivo de aprobacion'; END IF;
    IF NOT public.f_private_compensacion_innovacion_comprobada(p_id) THEN
      -- El CHECK vigente exige un importe: cero conserva la aprobacion sin abono.
      UPDATE public.tb_compensacion_evento SET estado_evento='APROBADO', importe_aprobado=0,
        criterios_validacion_snapshot=criterios_validacion_snapshot || jsonb_build_object('innovacion_aprobacion',
          jsonb_build_object('id_usuario',v_id_actor,'fecha',clock_timestamp(),'motivo',btrim(p_comentario))),
        fecha_actualizacion=clock_timestamp() WHERE id=p_id;
      INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
        SELECT p_id,COALESCE(MAX(numero_paso),0)+1,'APROBACION_PROPUESTA','APROBADO',btrim(p_comentario),v_id_actor,
          jsonb_build_object('implementacion_pendiente',true) FROM public.tb_compensacion_evento_revision WHERE id_evento=p_id;
      RETURN jsonb_build_object('id',p_id,'estado_evento','APROBADO','importe_aprobado',0,
        'mensaje','Propuesta aprobada; comision pendiente de implementacion comprobada');
    END IF;
    PERFORM public.f_private_compensacion_innovacion_distinta(p_id);
    IF COALESCE(p_cantidad,1)<>1 OR COALESCE(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'La innovacion reconoce una sola propuesta';
    END IF;
  END IF;

  IF v_evento.datos->>'flujo'='PAGOS_DETECCION_V1' THEN
    IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR nullif(btrim(p_comentario),'') IS NULL THEN
      RAISE EXCEPTION 'La deteccion requiere revision independiente de Administracion y motivo'; END IF;
    IF coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'Un hecho acredita como maximo una unidad'; END IF;
    IF v_decision='APROBADO' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r
      JOIN public.tb_operacion_proceso o ON o.id=r.id_operacion
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION'
        AND btrim(o.dni_cliente)=v_evento.datos#>>'{operacion,dni}'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id)) THEN
      RAISE EXCEPTION 'La fuente operativa fue retirada o cambio de cliente'; END IF;
  END IF;
  IF v_tipo.codigo='REGISTRO_PRESENCIAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
    JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_evento.id_colaborador_beneficiario AND u.id_rol=2)
    AND v_decision='APROBADO' THEN
    IF NOT public.f_private_compensacion_calificacion_valida(v_evento.datos,v_evento.descripcion,v_evento.id_colaborador_beneficiario,
       v_evento.criterios_validacion_snapshot->'validez_calificacion') OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_evento_referencia r
      CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(r.id_operacion) d
      WHERE r.id_evento=p_id AND r.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento') THEN
      RAISE EXCEPTION 'La atencion requiere calificacion valida y operacion final pagada del cliente'; END IF;
  END IF;
  IF v_tipo.codigo='CUADRE_PERFECTO' AND v_decision='APROBADO' THEN
    IF v_evento.datos->>'flujo' IS DISTINCT FROM 'PAGOS_CUADRE_V1'
      OR v_evento.datos#>>'{revision_bancaria,id_usuario}' IS DISTINCT FROM v_id_actor::text
      OR v_evento.datos#>>'{revision_bancaria,huella}' IS DISTINCT FROM public.f_private_compensacion_pagos_cuadre_fuente(v_evento.id_colaborador_beneficiario,v_evento.periodo_imputacion)->>'huella'
      OR coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN
      RAISE EXCEPTION 'Cuadre Perfecto requiere conciliacion bancaria especializada vigente y una sola unidad'; END IF;
  END IF;
  IF v_decision = 'APROBADO' THEN
    IF v_tipo.codigo='CALIFICACION_PRESENCIAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
      JOIN public.tb_usuario u ON u.id=c.id_usuario WHERE c.id=v_evento.id_colaborador_beneficiario AND u.id_rol=3) AND NOT EXISTS(
        SELECT 1 FROM public.tb_compensacion_evento_referencia ref
        CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) d
        JOIN public.tb_operacion_proceso op ON op.id=(d->>'id')::bigint
        WHERE ref.id_evento=v_evento.id AND ref.tipo_referencia='OPERACION' AND d->>'dni'=v_evento.datos->>'cliente_documento'
          AND (d->>'servicio'='Pago Deuda' OR (op.comision_servicio IN(1,2) AND coalesce(op.comision_minima_servicio,0)=0))) THEN
      RAISE EXCEPTION 'La calificacion de Jefatura requiere Pago Deuda final o efectivizacion general de 1%% o 2%%, sin tasa fija/preferencial';
    END IF;
    PERFORM public.f_private_compensacion_atc_trazabilidad_validar(p_id);
    PERFORM public.f_private_compensacion_tiktok_validar(p_id);
    IF v_tipo.categoria='REFERIDO' THEN
      PERFORM public.f_private_compensacion_referido_validar(p_id,p_base_calculo,p_cantidad);
    END IF;
    IF v_tipo.codigo = 'CALIFICACION_PRESENCIAL' AND NOT public.f_private_compensacion_calificacion_valida(
      v_evento.datos, v_evento.descripcion, v_evento.id_colaborador_beneficiario,
      v_evento.criterios_validacion_snapshot->'validez_calificacion'
    ) THEN
      RAISE EXCEPTION 'La calificación no cumple los requisitos de validez (4 o 5 estrellas y campos requeridos)';
    END IF;
    IF v_evento.id_colaborador_beneficiario IS NULL THEN
      RAISE EXCEPTION 'No se puede aprobar un evento sin beneficiario';
    END IF;

    IF v_tipo.id_concepto IS NULL THEN
      RAISE EXCEPTION 'El tipo de evento no tiene un concepto de compensacion configurado';
    END IF;

    IF EXISTS (
      SELECT 1
      FROM public.tb_compensacion_evento_referencia actual
      JOIN public.tb_compensacion_evento_referencia otra
        ON otra.id_evento <> actual.id_evento
       AND (
         (actual.id_operacion IS NOT NULL AND otra.id_operacion = actual.id_operacion)
         OR (
           actual.identificador_externo IS NOT NULL
           AND otra.tipo_referencia = actual.tipo_referencia
           AND otra.identificador_externo = actual.identificador_externo
         )
       )
      JOIN public.tb_compensacion_evento ev_otra ON ev_otra.id = otra.id_evento
      WHERE actual.id_evento = p_id
        AND ev_otra.id_tipo_evento = v_evento.id_tipo_evento
        AND ev_otra.estado_evento IN ('APROBADO', 'LIQUIDADO')
    ) THEN
      RAISE EXCEPTION 'La evidencia ya fue aprobada para este tipo de evento';
    END IF;

    IF v_evento.criterios_validacion_snapshot ->> 'politica_tarifa' = 'REGISTRO_V1' THEN
      IF (v_evento.criterios_validacion_snapshot ->> 'id_tipo_evento_registro')::bigint IS DISTINCT FROM v_tipo.id
         OR (v_evento.criterios_validacion_snapshot ->> 'id_beneficiario_registro')::bigint IS DISTINCT FROM v_evento.id_colaborador_beneficiario THEN
        RAISE EXCEPTION 'La tarifa registrada no corresponde a esta evidencia';
      END IF;
      SELECT * INTO v_regla FROM jsonb_populate_record(
        NULL::public.tb_compensacion_regla, v_evento.criterios_validacion_snapshot -> 'regla_registro'
      );
      IF v_regla.id_concepto IS DISTINCT FROM v_tipo.id_concepto THEN
        RAISE EXCEPTION 'El concepto cambio desde el registro. Revise la evidencia';
      END IF;
      v_id_asignacion := (v_evento.criterios_validacion_snapshot ->> 'id_asignacion_registro')::bigint;
      v_id_plan_version := v_regla.id_plan_version;
    ELSE
      -- Compatibilidad explicita: no inventar snapshots de registros antiguos.
      SELECT a.id, a.id_cargo, a.id_sucursal, pv.id
      INTO v_id_asignacion, v_id_cargo, v_id_sucursal, v_id_plan_version
      FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_plan_version pv
        ON pv.id_plan = a.id_plan
       AND pv.estado_version = 'PUBLICADA'
       AND pv.fecha_inicio <= v_evento.fecha_evento::date
       AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= v_evento.fecha_evento::date)
      WHERE a.id_colaborador = v_evento.id_colaborador_beneficiario
        AND a.fecha_inicio <= v_evento.fecha_evento::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin >= v_evento.fecha_evento::date)
      ORDER BY a.fecha_inicio DESC, pv.numero_version DESC, a.id DESC
      LIMIT 1;

      IF v_id_asignacion IS NULL THEN
        RAISE EXCEPTION 'El beneficiario no tiene asignacion y matriz publicada para la fecha del evento';
      END IF;

      SELECT r.* INTO v_regla
      FROM public.tb_compensacion_regla r
      JOIN public.tb_estado es ON es.id = r.id_estado
      WHERE r.id_plan_version = v_id_plan_version
        AND r.id_concepto = v_tipo.id_concepto
        AND (r.id_cargo IS NULL OR r.id_cargo = v_id_cargo)
        AND (r.id_sucursal IS NULL OR r.id_sucursal = v_id_sucursal)
        AND UPPER(es.nombre) = 'ACTIVO'
      ORDER BY
        ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
        r.prioridad DESC,
        r.id DESC
      LIMIT 1;
    END IF;

    IF v_regla.id IS NULL THEN
      RAISE EXCEPTION 'No existe una regla activa aplicable al evento';
    END IF;

    IF v_tipo.codigo='PROPUESTA_INNOVACION' AND
      (v_regla.tipo_calculo NOT IN ('FIJO','POR_UNIDAD') OR v_regla.monto IS DISTINCT FROM 50::numeric) THEN
      RAISE EXCEPTION 'La regla de innovacion debe reconocer S/50 por propuesta implementada';
    END IF;

    IF v_tipo.codigo='META_AREA' THEN
      RAISE EXCEPTION 'La bolsa de sede se calcula automaticamente en Liquidaciones';
    END IF;
    IF v_tipo.codigo='META_SEDE_SAFETYPAY' THEN
      -- Eventos distintos del mismo beneficiario/mes comparten un lock transaccional.
      -- La consulta de duplicados se ejecuta despues de esperar al primer revisor.
      PERFORM pg_advisory_xact_lock(hashtextextended(
        'compensacion:jefatura:'||v_evento.id_colaborador_beneficiario::text||':'||
        v_evento.periodo_imputacion::text||':'||v_tipo.id_concepto::text,0));
      SELECT a.id_plan,a.id_sucursal,a.id_cargo INTO v_meta_plan,v_id_sucursal,v_id_cargo
      FROM public.tb_compensacion_asignacion a WHERE a.id=v_id_asignacion;
      IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_cargo WHERE id=v_id_cargo AND codigo='JEFE_TIENDA') THEN
        RAISE EXCEPTION 'El bono de jefatura requiere cargo Jefe de Tienda';
      END IF;
      IF v_regla.tipo_calculo<>'FIJO' OR COALESCE(p_cantidad,1)<>1 THEN
        RAISE EXCEPTION 'El bono de jefatura es un importe mensual fijo';
      END IF;
      v_meta:=public.f_private_compensacion_meta_evaluar(v_meta_plan,v_id_sucursal,v_evento.periodo_imputacion);
      IF COALESCE((v_meta->>'valor_meta')::numeric,0)<=0 OR
        COALESCE((v_meta->>'porcentaje')::numeric,0)<100 THEN
        RAISE EXCEPTION 'La sede no alcanzo la meta requerida para jefatura';
      END IF;
      v_chats_meta:=public.f_private_compensacion_meta_sede_chats(v_id_sucursal,v_evento.periodo_imputacion);
      IF (v_chats_meta->>'confirmados')::bigint>0 THEN
        RAISE EXCEPTION 'El bono no aplica: existe descuido de chats confirmado en la sede y mes';
      END IF;
      IF (v_chats_meta->>'pendientes')::bigint>0 THEN
        RAISE EXCEPTION 'El bono sigue en revision: hay reportes de chats pendientes; no esta anulado';
      END IF;
      IF jsonb_array_length(v_evento.evidencia)=0 OR NULLIF(btrim(p_comentario),'') IS NULL OR
        v_evento.criterios_validacion_snapshot#>>'{revision_meta_jefatura,id_usuario}' IS DISTINCT FROM v_id_actor::text OR
        v_evento.criterios_validacion_snapshot#>>'{revision_meta_jefatura,politica}' IS DISTINCT FROM 'META_100_CHATS_V2' OR
        v_evento.criterios_validacion_snapshot#>'{revision_meta_jefatura,sin_chats_descuidados}' IS DISTINCT FROM 'true'::jsonb THEN
        RAISE EXCEPTION 'Confirma ausencia de descuido de chats con evidencia y comentario';
      END IF;
      IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
        WHERE ev.id<>p_id AND ev.id_colaborador_beneficiario=v_evento.id_colaborador_beneficiario
          AND ev.periodo_imputacion=v_evento.periodo_imputacion AND t.id_concepto=v_tipo.id_concepto
          AND ev.estado_evento IN('APROBADO','LIQUIDADO')) THEN
        RAISE EXCEPTION 'El bono de jefatura ya fue aprobado para este mes';
      END IF;
    END IF;

    v_base := COALESCE(p_base_calculo, 0);
    v_cantidad := COALESCE(p_cantidad, 1);

    IF v_regla.tipo_calculo = 'PORCENTAJE' AND p_base_calculo IS NULL THEN
      RAISE EXCEPTION 'La regla porcentual requiere una base de calculo explicita';
    END IF;

    IF v_base < 0 OR v_cantidad < 0 THEN
      RAISE EXCEPTION 'La base y la cantidad no pueden ser negativas';
    END IF;

    v_valor_rango := CASE
      WHEN v_regla.tipo_calculo = 'PORCENTAJE' THEN v_base
      ELSE v_cantidad
    END;

    IF v_regla.valor_minimo IS NOT NULL
       AND v_valor_rango < v_regla.valor_minimo THEN
      RAISE EXCEPTION 'El valor de calculo no alcanza el minimo de la regla';
    END IF;

    IF v_regla.valor_maximo IS NOT NULL
       AND v_valor_rango > v_regla.valor_maximo THEN
      RAISE EXCEPTION 'El valor de calculo supera el maximo de la regla';
    END IF;

    CASE v_regla.tipo_calculo
      WHEN 'FIJO' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_regla.monto, 2);
      WHEN 'PORCENTAJE' THEN
        v_tarifa := v_regla.porcentaje;
        v_importe := ROUND(v_base * v_regla.porcentaje / 100, 2);
      WHEN 'POR_MINUTO' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_HORA' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_DIA' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      WHEN 'POR_UNIDAD' THEN
        v_tarifa := v_regla.monto;
        v_importe := ROUND(v_cantidad * v_regla.monto, 2);
      ELSE
        RAISE EXCEPTION 'Las reglas FORMULA requieren un calculador especializado';
    END CASE;

    IF v_regla.tope_importe IS NOT NULL THEN
      v_importe := LEAST(v_importe, v_regla.tope_importe);
    END IF;
    IF v_tipo.codigo='PROPUESTA_INNOVACION' THEN
      -- La tarifa procede de la regla validada; el importe puede quedar limitado.
      v_economia_innovacion := jsonb_build_object('tarifa_regla',v_tarifa,
        'importe_antes_tope_jefatura',v_importe,'tope_regla',v_regla.tope_importe);
    END IF;
    IF v_tipo.codigo IN('PROPUESTA_INNOVACION','META_SEDE_SAFETYPAY') AND EXISTS(
      SELECT 1 FROM public.tb_compensacion_cargo WHERE id=(SELECT id_cargo FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion) AND codigo='JEFE_TIENDA') THEN
      PERFORM pg_advisory_xact_lock(hashtextextended('jefatura:meta-innovacion:'||v_evento.id_colaborador_beneficiario||':'||v_evento.periodo_imputacion,0));
      SELECT coalesce((v_regla.configuracion->>'acumulado_maximo_con_meta')::numeric,
        (SELECT (r.configuracion->>'acumulado_maximo_con_meta')::numeric
           FROM public.f_private_compensacion_reglas_colaborador_fecha(
             (SELECT id_plan FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion),
             (v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date,v_evento.id_colaborador_beneficiario) r
          JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto AND co.codigo='BONO_INNOVACION'
          WHERE r.id_plan_version=v_id_plan_version AND r.id_cargo=(SELECT id_cargo FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion)
            AND (r.id_sucursal IS NULL OR r.id_sucursal=(SELECT id_sucursal FROM public.tb_compensacion_asignacion WHERE id=v_id_asignacion))
          ORDER BY r.prioridad DESC,r.id DESC LIMIT 1)) INTO v_tope_jefatura;
      SELECT coalesce(sum(e.importe_aprobado),0) INTO v_acumulado_jefatura FROM public.tb_compensacion_evento e
        JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
        WHERE e.id<>v_evento.id AND e.id_colaborador_beneficiario=v_evento.id_colaborador_beneficiario
          AND e.periodo_imputacion=v_evento.periodo_imputacion AND t.codigo IN('PROPUESTA_INNOVACION','META_SEDE_SAFETYPAY')
          AND e.estado_evento IN('APROBADO','LIQUIDADO');
      IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_tope_jefatura IS NOT NULL THEN
        -- Comprobar una implementacion real no depende del margen economico.
        -- El mismo lock serializa meta e innovaciones del beneficiario/mes.
        v_importe := LEAST(v_importe,GREATEST(0,v_tope_jefatura-v_acumulado_jefatura));
        v_economia_innovacion := v_economia_innovacion || jsonb_build_object(
          'tope_jefatura',v_tope_jefatura,'acumulado_previo',v_acumulado_jefatura,
          'margen_disponible',GREATEST(0,v_tope_jefatura-v_acumulado_jefatura));
      ELSIF v_tope_jefatura IS NOT NULL AND v_importe+v_acumulado_jefatura>v_tope_jefatura THEN
        RAISE EXCEPTION 'La suma de meta e innovacion supera el tope mensual configurado de %',v_tope_jefatura;
      END IF;
    END IF;

    v_snapshot := v_evento.criterios_validacion_snapshot || jsonb_build_object(
      'id_tipo_evento', v_tipo.id,
      'tipo_codigo', v_tipo.codigo,
      'configuracion_tipo', v_tipo.configuracion,
      'id_asignacion', v_id_asignacion,
      'id_plan_version', v_id_plan_version,
      'id_regla', v_regla.id,
      'tipo_calculo', v_regla.tipo_calculo,
      'configuracion_regla', v_regla.configuracion,
      'tope_importe', v_regla.tope_importe,
      'meta_sede_aprobacion',v_meta,
      'fecha_calculo', now()
    );
    IF v_tipo.codigo='PROPUESTA_INNOVACION' THEN
      v_snapshot := v_snapshot || jsonb_build_object('innovacion_economia',v_economia_innovacion ||
        jsonb_build_object('importe_habilitado',v_importe,'estado',CASE WHEN v_importe=0 THEN 'SIN_MARGEN'
          WHEN v_importe<v_tarifa THEN 'LIMITADO_POR_TOPE' ELSE 'HABILITADO' END));
    END IF;

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'APROBADO',
        id_regla_aplicada = v_regla.id,
        base_calculo = v_base,
        cantidad = v_cantidad,
        tarifa_aplicada = v_tarifa,
        importe_aprobado = v_importe,
        criterios_validacion_snapshot = v_snapshot,
        fecha_actualizacion = now()
    WHERE id = p_id;
  ELSE
    v_snapshot := jsonb_build_object(
      'estado_anterior', 'PENDIENTE',
      'motivo', TRIM(p_comentario)
    );

    UPDATE public.tb_compensacion_evento
    SET estado_evento = 'RECHAZADO',
        fecha_actualizacion = now()
    WHERE id = p_id;
  END IF;

  IF v_tipo.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') AND v_decision='APROBADO' THEN
    PERFORM public.f_private_compensacion_marketing_confirmar(p_id);
  END IF;
  IF v_tipo.categoria='REFERIDO' THEN
    PERFORM public.f_private_compensacion_referido_confirmar(p_id);
  END IF;
  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision
  WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'REVISION', v_decision, NULLIF(TRIM(p_comentario), ''),
    v_id_actor, COALESCE(v_snapshot, '{}'::jsonb)
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', v_decision,
    'importe_aprobado', CASE WHEN v_decision = 'APROBADO' THEN v_importe ELSE NULL END,
    'mensaje', CASE
      WHEN v_decision = 'APROBADO' THEN 'Evento aprobado y valorizado'
      ELSE 'Evento rechazado'
    END
  );
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_captura_base(p_tipo text, p_valores jsonb, p_clave uuid, p_enviar boolean DEFAULT true, p_id bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; actor bigint; col bigint; camp public.tb_compensacion_marketing_campana%ROWTYPE; r public.tb_compensacion_evento%ROWTYPE;
 tipo bigint; sede bigint; responsable bigint; cliente bigint; fecha timestamptz; clave text; hecho text; url text; snapshot jsonb; op jsonb; payload jsonb;
BEGIN
 IF p_tipo IS NULL OR p_tipo NOT IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') OR p_enviar IS NULL OR p_clave IS NULL
 OR jsonb_typeof(p_valores) IS DISTINCT FROM 'object' OR length(p_valores::text)>16000 THEN RAISE EXCEPTION 'Captura o clave invalida'; END IF;
 ctx:=public.f_private_compensacion_contexto('BONO:'||p_tipo,CASE WHEN p_id IS NULL THEN 'REGISTRAR' ELSE 'EDITAR' END);
 actor:=(ctx->>'id_usuario')::bigint;col:=(ctx->>'id_colaborador')::bigint;
 IF coalesce((ctx->>'es_super_admin')::boolean,false) OR col IS NULL THEN RAISE EXCEPTION 'Registra desde tu propio perfil de Marketing'; END IF;
 IF coalesce(length(btrim(p_valores->>'titulo')),0) NOT BETWEEN 3 AND 250 OR coalesce(length(btrim(p_valores->>'descripcion')),0) NOT BETWEEN 3 AND 2000
  OR coalesce(p_valores->>'fecha','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN RAISE EXCEPTION 'Completa titulo, descripcion y fecha'; END IF;
 fecha:=((p_valores->>'fecha')::date+(clock_timestamp() AT TIME ZONE 'America/Lima')::time) AT TIME ZONE 'America/Lima';
 IF (p_valores->>'fecha')::date>(now() AT TIME ZONE 'America/Lima')::date OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='DISENO_MARKETING' JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
 WHERE a.id_colaborador=col AND (p_valores->>'fecha')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN RAISE EXCEPTION 'Requiere asignacion de Marketing para la fecha indicada'; END IF;
 url:=nullif(btrim(p_valores->>'evidencia'),'');
 IF (p_enviar AND url IS NULL) OR (url IS NOT NULL AND (length(url)>2000 OR url !~ '^https://[^[:space:]]+$')) THEN RAISE EXCEPTION 'Adjunta evidencia HTTPS valida'; END IF;
 SELECT t.id INTO STRICT tipo FROM public.tb_compensacion_evento_tipo t JOIN public.tb_estado es ON es.id=t.id_estado AND upper(btrim(es.nombre))='ACTIVO' WHERE t.codigo=p_tipo;
 SELECT id_sucursal INTO sede FROM public.tb_compensacion_asignacion WHERE id_colaborador=col AND (p_valores->>'fecha')::date BETWEEN fecha_inicio AND coalesce(fecha_fin,'infinity'::date) ORDER BY fecha_inicio DESC,id DESC LIMIT 1;
 IF p_tipo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE') THEN
  SELECT * INTO camp FROM public.tb_compensacion_marketing_campana WHERE id=(p_valores->>'campana_id')::bigint AND id_colaborador=col AND id_usuario=actor;
  IF camp.id IS NULL OR camp.fecha_inicio>(p_valores->>'fecha')::date THEN RAISE EXCEPTION 'Selecciona tu campana y una fecha posterior a su inicio'; END IF;
 END IF;
 IF p_tipo='VIDEO_VIRAL' THEN
  IF coalesce(p_valores->>'publicacion','') !~ '^https://[^[:space:]]+$' OR length(p_valores->>'publicacion')>2000 THEN RAISE EXCEPTION 'Enlace de publicacion HTTPS obligatorio'; END IF;
  IF coalesce(p_valores->>'vistas','') !~ '^[0-9]{1,12}$' OR coalesce(p_valores->>'likes','') !~ '^[0-9]{1,12}$' OR coalesce(p_valores->>'comentarios','') !~ '^[0-9]{1,12}$' THEN RAISE EXCEPTION 'Ingresa metricas enteras no negativas'; END IF;
  hecho:='VIDEO:'||public.f_private_compensacion_marketing_publicacion(p_valores->>'publicacion');
 ELSIF p_tipo='RECUPERACION_CLIENTE' THEN
  IF coalesce(p_valores->>'dni','') !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa el DNI de ocho digitos'; END IF;
  op:=public.f_private_compensacion_marketing_operacion((p_valores->>'operacion_id')::bigint,p_valores->>'dni');
  IF op IS NULL OR op->>'pagada'<>'true' THEN RAISE EXCEPTION 'Selecciona la operacion final pagada del DNI'; END IF;
  cliente:=(op->>'id_cliente')::bigint;hecho:='RECUPERACION:'||(op->>'id');
 ELSE
  responsable:=(p_valores->>'responsable_id')::bigint;
  SELECT a.id_sucursal INTO sede FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4
   JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO'
   WHERE c.id=responsable AND c.id<>col AND (p_valores->>'fecha')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date) ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
  IF sede IS NULL OR coalesce(p_valores->>'motivo_tipo','') NOT IN('ERROR_DATOS','CHAT_SIN_RESPUESTA') OR coalesce(length(btrim(p_valores->>'conversacion')),0) NOT BETWEEN 3 AND 250 THEN RAISE EXCEPTION 'Selecciona asesor, motivo y referencia de conversacion'; END IF;
  IF p_tipo='ALERTA_TEMPRANA' AND (p_valores->>'fecha')::date<>(now() AT TIME ZONE 'America/Lima')::date THEN RAISE EXCEPTION 'La alerta debe registrarse al detectar el hecho'; END IF;
  IF p_valores->>'motivo_tipo'='CHAT_SIN_RESPUESTA' AND ((p_valores->>'desde')::timestamptz IS NULL OR (p_valores->>'desde')::timestamptz>now()) THEN RAISE EXCEPTION 'Indica desde cuando no tiene respuesta'; END IF;
  hecho:='ALERTA:'||responsable||':'||lower(btrim(p_valores->>'conversacion'))||':'||(p_valores->>'fecha');
 END IF;
 clave:='MKT_CAPTURA:'||actor||':'||p_clave;
 PERFORM public.f_private_compensacion_pagos_periodo_editable(col,(p_valores->>'fecha')::date);
 PERFORM pg_advisory_xact_lock(hashtextextended('MKT_HECHO:'||hecho,0));
 SELECT * INTO r FROM public.tb_compensacion_evento WHERE clave_origen=clave;
 IF r.id IS NOT NULL THEN
  IF r.id_usuario_registra<>actor OR r.datos->'captura' IS DISTINCT FROM p_valores OR r.id_tipo_evento<>tipo THEN RAISE EXCEPTION 'La clave corresponde a otra captura'; END IF;
 ELSE
  IF p_id IS NOT NULL THEN
   SELECT * INTO r FROM public.tb_compensacion_evento WHERE id=p_id FOR UPDATE;
   IF r.id IS NULL OR r.id_usuario_registra<>actor OR r.estado_evento<>'BORRADOR' OR r.datos->>'flujo' IS DISTINCT FROM 'MARKETING_CAPTURA_V1' OR r.id_tipo_evento<>tipo THEN RAISE EXCEPTION 'Solo puedes editar tu borrador de este tipo'; END IF;
   IF r.periodo_imputacion<>date_trunc('month',(p_valores->>'fecha')::date)::date THEN RAISE EXCEPTION 'Conserva el mes del borrador; registra otro expediente para un periodo distinto'; END IF;
  END IF;
  IF p_tipo='ALERTA_TEMPRANA' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.id IS DISTINCT FROM r.id AND e.id_tipo_evento=tipo AND e.id_colaborador_responsable=responsable AND e.estado_evento NOT IN('RECHAZADO','ANULADO')
    AND (e.fecha_evento AT TIME ZONE 'America/Lima')::date=(p_valores->>'fecha')::date AND lower(btrim(e.datos#>>'{captura,conversacion}'))=lower(btrim(p_valores->>'conversacion'))) THEN RAISE EXCEPTION 'La conversacion ya tiene un expediente para ese asesor y dia'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.datos->>'hecho_clave'=hecho AND e.id IS DISTINCT FROM r.id AND e.estado_evento NOT IN('RECHAZADO','ANULADO')) THEN RAISE EXCEPTION 'Este hecho ya tiene un expediente; no dupliques el reporte'; END IF;
  snapshot:=public.f_private_compensacion_evento_tarifa_registro(tipo,col,fecha);
  payload:=jsonb_build_object('flujo','MARKETING_CAPTURA_V1','captura',p_valores,'hecho_clave',hecho,'fecha_medicion',clock_timestamp(),'fuente_operacion',op);
  IF r.id IS NULL THEN
   INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,id_sucursal_origen,fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,criterios_validacion_snapshot,estado_evento,id_usuario_registra)
   VALUES(tipo,col,responsable,sede,fecha,date_trunc('month',fecha AT TIME ZONE 'America/Lima')::date,'MANUAL',clave,btrim(p_valores->>'titulo'),btrim(p_valores->>'descripcion'),payload,CASE WHEN url IS NULL THEN '[]'::jsonb ELSE jsonb_build_array(jsonb_build_object('url',url)) END,snapshot,'BORRADOR',actor) RETURNING * INTO r;
  ELSE
   payload:=payload||jsonb_build_object('historial',coalesce(r.datos->'historial','[]')||jsonb_build_array(jsonb_build_object('captura',r.datos->'captura','fecha',r.fecha_actualizacion)));
   UPDATE public.tb_compensacion_evento SET fecha_evento=fecha,periodo_imputacion=date_trunc('month',fecha AT TIME ZONE 'America/Lima')::date,id_colaborador_responsable=responsable,id_sucursal_origen=sede,titulo=btrim(p_valores->>'titulo'),descripcion=btrim(p_valores->>'descripcion'),datos=payload,evidencia=CASE WHEN url IS NULL THEN '[]'::jsonb ELSE jsonb_build_array(jsonb_build_object('url',url)) END,criterios_validacion_snapshot=snapshot,clave_origen=clave,fecha_actualizacion=clock_timestamp() WHERE id=r.id RETURNING * INTO r;
   DELETE FROM public.tb_compensacion_evento_referencia WHERE id_evento=r.id;
  END IF;
  IF cliente IS NOT NULL THEN INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_cliente,id_usuario) VALUES(r.id,'CLIENTE',cliente,actor);
   INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,id_usuario) VALUES(r.id,'OPERACION',(op->>'id')::bigint,actor); END IF;
 END IF;
 IF p_enviar AND r.estado_evento='BORRADOR' THEN
  UPDATE public.tb_compensacion_evento SET estado_evento='PENDIENTE',fecha_actualizacion=clock_timestamp() WHERE id=r.id;
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
   SELECT r.id,coalesce(max(numero_paso),0)+1,'REGISTRO','ENVIADO','Captura Marketing para revision',actor,'{}' FROM public.tb_compensacion_evento_revision WHERE id_evento=r.id;
 END IF;
 RETURN jsonb_build_object('id',r.id,'estado',CASE WHEN p_enviar AND r.estado_evento='BORRADOR' THEN 'PENDIENTE' ELSE r.estado_evento END);
END; $function$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_captura_base(text,jsonb,uuid,boolean,bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_marketing_captura(p_tipo text,p_valores jsonb,p_clave uuid,p_enviar boolean DEFAULT true,p_id bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$ DECLARE r jsonb; BEGIN
 r:=public.f_private_compensacion_marketing_captura_base(p_tipo,p_valores,p_clave,p_enviar,p_id);
 IF p_tipo='ALERTA_TEMPRANA' AND p_enviar THEN PERFORM public.f_private_compensacion_marketing_avisar((r->>'id')::bigint); END IF;
 RETURN r; END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_marketing_captura(text,jsonb,uuid,boolean,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_marketing_captura(text,jsonb,uuid,boolean,bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_marketing(p_tipo text, p_mes date, p_buscar text DEFAULT ''::text, p_estado text DEFAULT ''::text, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; admin boolean; actor bigint; col bigint; resultado jsonb;
BEGIN
 IF p_tipo IS NULL OR p_tipo NOT IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') OR p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
 OR coalesce(p_estado,'') NOT IN('','BORRADOR','PENDIENTE','APROBADO','RECHAZADO','ANULADO','LIQUIDADO') THEN RAISE EXCEPTION 'Consulta invalida'; END IF;
 ctx:=public.f_private_compensacion_contexto('BONO:'||p_tipo,'CONSULTAR');admin:=coalesce((ctx->>'es_super_admin')::boolean,false);actor:=(ctx->>'id_usuario')::bigint;col:=(ctx->>'id_colaborador')::bigint;
 WITH casos AS MATERIALIZED(SELECT e.* FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo=p_tipo
 WHERE public.f_private_compensacion_marketing_visible(e.id,ctx) AND e.datos->>'flujo'='MARKETING_CAPTURA_V1' AND e.periodo_imputacion=date_trunc('month',p_mes)::date),
 filtrados AS(SELECT e.* FROM casos e WHERE (coalesce(p_estado,'')='' OR e.estado_evento=p_estado) AND (coalesce(btrim(p_buscar),'')='' OR strpos(lower(e.titulo||' '||coalesce(e.descripcion,'')||' '||coalesce(e.datos#>>'{captura,dni}','')),lower(btrim(p_buscar)))>0)),
 pagina AS(SELECT * FROM filtrados ORDER BY fecha_evento DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('es_admin',admin,'es_revisor',admin OR ctx->>'alcance'='SEDE','puede_registrar',NOT admin AND ctx->>'alcance'='PROPIO','id_colaborador',col,'total',(SELECT count(*) FROM filtrados),'total_paginas',(SELECT greatest(1,ceil(count(*)::numeric/p_tamano)) FROM filtrados),
 'items',coalesce((SELECT jsonb_agg(jsonb_build_object('id',e.id,'fecha',e.fecha_evento,'titulo',e.titulo,'descripcion',e.descripcion,'estado',e.estado_evento,'importe',e.importe_aprobado,
 'captura',e.datos->'captura','evidencia',e.evidencia->0->>'url','usuario',c.nombre_completo,'responsable',r.nombre_completo,
 'puede_editar',NOT admin AND e.id_usuario_registra=actor AND e.estado_evento='BORRADOR','puede_revisar',(admin OR ctx->>'alcance'='SEDE') AND e.id_usuario_registra<>actor AND e.estado_evento='PENDIENTE' AND col IS DISTINCT FROM e.id_colaborador_responsable AND col IS DISTINCT FROM e.id_colaborador_beneficiario,
 'puede_anular',admin AND e.id_usuario_registra<>actor AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_marketing_consolidado(e.id),
 'estado_calculo',CASE WHEN public.f_private_compensacion_marketing_consolidado(e.id) THEN 'CONSOLIDADO' WHEN e.estado_evento IN('APROBADO','LIQUIDADO') THEN CASE WHEN public.f_private_compensacion_marketing_evento_vigente(e.id) THEN 'HABILITADO' ELSE 'EN_REVISION' END ELSE 'PENDIENTE' END,
 'motivo_calculo',CASE WHEN public.f_private_compensacion_marketing_consolidado(e.id) THEN 'Importe historico conservado; correcciones mediante ajuste autorizado' WHEN e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_marketing_evento_vigente(e.id) THEN 'La fuente cambio o no cumple las reglas; se requiere revision antes de consolidar' ELSE 'Sujeto a la revision y al estado de Sueldos' END,
 'aviso_fecha',(SELECT min((rv.datos_decision->>'fecha')::timestamptz) FROM public.tb_compensacion_evento_revision rv WHERE rv.id_evento=e.id AND rv.etapa='AVISO_JEFATURA'),
 'resultado',(SELECT comentario FROM public.tb_compensacion_evento_revision WHERE id_evento=e.id AND decision IN('APROBADO','RECHAZADO') ORDER BY numero_paso DESC LIMIT 1)) ORDER BY e.fecha_evento DESC,e.id DESC)
 FROM pagina e LEFT JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario LEFT JOIN public.tb_compensacion_colaborador r ON r.id=e.id_colaborador_responsable),'[]'),
 'campanas',coalesce((SELECT jsonb_agg(jsonb_build_object('id',id,'nombre',nombre,'fecha_inicio',fecha_inicio,'fecha_registro',fecha_registro) ORDER BY id DESC) FROM public.tb_compensacion_marketing_campana WHERE admin OR (ctx->>'alcance'='PROPIO' AND id_colaborador=col)),'[]'),
 'responsables',CASE WHEN p_tipo='ALERTA_TEMPRANA' AND NOT admin AND ctx->>'alcance'='PROPIO' THEN coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo,'sede',s.nombre) ORDER BY c.nombre_completo)
 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_sucursal s ON s.id=u.id_sucursal WHERE c.id<>col),'[]') ELSE '[]'::jsonb END,
 'kpis',jsonb_build_object('pendientes',(SELECT count(*) FROM casos WHERE estado_evento='PENDIENTE'),'aprobados',(SELECT count(*) FROM casos WHERE estado_evento IN('APROBADO','LIQUIDADO')),'rechazados',(SELECT count(*) FROM casos WHERE estado_evento='RECHAZADO')))
 INTO resultado;
 RETURN resultado;
END; $function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_simular(p_id_periodo bigint, p_id_colaborador bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
WITH periodo AS (
  SELECT *
  FROM public.tb_compensacion_periodo
  WHERE id = p_id_periodo
), colaborador AS (
  SELECT *
  FROM public.tb_compensacion_colaborador
  WHERE id = p_id_colaborador
), tramos_base AS (
  SELECT
    a.id AS id_asignacion,
    a.id_cargo,
    a.id_sucursal,
    a.id_jornada,
    a.id_plan,
    pv.id AS id_plan_version,
    GREATEST(a.fecha_inicio, pv.fecha_inicio, hv.fecha_inicio, ip.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso) AS fecha_inicio,
    LEAST(
      COALESCE(a.fecha_fin, pe.fecha_fin),
      COALESCE(pv.fecha_fin, pe.fecha_fin),
      COALESCE(hv.fecha_fin, pe.fecha_fin),
      ip.fecha_fin,
      pe.fecha_fin,
      COALESCE(c.fecha_cese, pe.fecha_fin)
    ) AS fecha_fin,
    ca.codigo AS cargo_codigo,
    ca.nombre AS cargo_nombre,
    s.nombre AS sucursal_nombre,
    j.codigo AS jornada_codigo,
    j.nombre AS jornada_nombre,
    j.dias_semana AS jornada_dias_semana,
    public.f_private_compensacion_calendario_asignacion(
      a.id, GREATEST(a.fecha_inicio, pv.fecha_inicio, hv.fecha_inicio, pe.fecha_inicio, c.fecha_ingreso)
    ) AS fechas_no_laborables,
    GREATEST(FLOOR(EXTRACT(EPOCH FROM (
      (DATE '2000-01-01' + CASE WHEN j.cruza_medianoche THEN 1 ELSE 0 END + j.hora_salida)
      - (DATE '2000-01-01' + j.hora_entrada)
    )) / 60)::integer - j.minutos_descanso, 0) AS minutos_ordinarios,
    pl.codigo AS plan_codigo,
    pl.nombre AS plan_nombre,
    pv.numero_version
  FROM periodo pe
  JOIN colaborador c ON true
  JOIN public.tb_compensacion_asignacion a
    ON a.id_colaborador = c.id
   AND a.fecha_inicio <= pe.fecha_fin
   AND (a.fecha_fin IS NULL OR a.fecha_fin >= pe.fecha_inicio)
  JOIN LATERAL public.f_private_compensacion_configuracion_tramos(a.id_plan) pv
    ON true
   AND pv.fecha_inicio <= pe.fecha_fin
   AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= pe.fecha_inicio)
  JOIN public.tb_compensacion_cargo ca ON ca.id = a.id_cargo
  JOIN public.tb_sucursal s ON s.id = a.id_sucursal
  JOIN LATERAL public.f_private_compensacion_jornada_tramos(a.id_jornada) hv
    ON hv.fecha_inicio <= pe.fecha_fin AND (hv.fecha_fin IS NULL OR hv.fecha_fin >= pe.fecha_inicio)
  CROSS JOIN LATERAL public.f_private_compensacion_jornada_fecha(a.id_jornada,
    GREATEST(a.fecha_inicio,pv.fecha_inicio,hv.fecha_inicio,pe.fecha_inicio,c.fecha_ingreso)) j
  JOIN public.tb_compensacion_plan pl ON pl.id = a.id_plan
  CROSS JOIN LATERAL public.f_private_compensacion_importes_tramos(p_id_colaborador,pe.fecha_inicio,pe.fecha_fin) ip
), tramos AS (
  SELECT
    tb.*,
    (tb.fecha_fin - tb.fecha_inicio + 1)::integer AS dias_calendario,
    public.f_private_compensacion_dias_programados(
      pe.fecha_inicio, pe.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
    ) AS dias_laborables_periodo,
    public.f_private_compensacion_dias_programados(
      tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
    ) AS dias_laborables_tramo,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_programados(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
      )::numeric
    ELSE (
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(tb.jornada_dias_semana)
        AND NOT (aj.fecha = ANY(tb.fechas_no_laborables))
        AND aj.estado_dia IN ('COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA')
    ) END AS dias_pagables_laborables,
    CASE WHEN tb.cargo_codigo = 'ASISTENTE_VIRTUAL_PAGOS' THEN
      public.f_private_compensacion_dias_programados(
        tb.fecha_inicio, tb.fecha_fin, tb.jornada_dias_semana, tb.fechas_no_laborables
      )::numeric
    ELSE COALESCE((
      SELECT COUNT(*)::numeric
      FROM public.tb_asistencia_jornada aj
      WHERE aj.id_colaborador = p_id_colaborador
        AND aj.id_asignacion = tb.id_asignacion
        AND aj.fecha BETWEEN tb.fecha_inicio AND tb.fecha_fin
        AND aj.estado_dia IN (
          'COMPLETO', 'JUSTIFICADO', 'VACACIONES', 'LICENCIA'
        )
    ), 0) END AS dias_pagables
  FROM tramos_base tb
  CROSS JOIN periodo pe
  WHERE tb.fecha_fin >= tb.fecha_inicio
), reglas_sueldo AS (
  SELECT
    t.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.configuracion AS regla_configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM tramos t
  LEFT JOIN LATERAL (
    SELECT regla.*
    FROM public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, t.fecha_inicio, p_id_colaborador) regla
    JOIN public.tb_compensacion_concepto concepto
      ON concepto.id = regla.id_concepto
    JOIN public.tb_estado es ON es.id = regla.id_estado
    WHERE concepto.categoria = 'SUELDO'
      AND (regla.id_cargo IS NULL OR regla.id_cargo = t.id_cargo)
      AND (regla.id_sucursal IS NULL OR regla.id_sucursal = t.id_sucursal)
      AND UPPER(es.nombre) = 'ACTIVO'
    ORDER BY
      ((regla.id_cargo IS NOT NULL)::integer +
       (regla.id_sucursal IS NOT NULL)::integer) DESC,
      regla.prioridad DESC,
      regla.id DESC
    LIMIT 1
  ) r ON true
  LEFT JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
), detalle_sueldo AS (
  SELECT jsonb_build_object(
    'id_asignacion', rs.id_asignacion,
    'id_plan_version', rs.id_plan_version,
    'fecha_inicio_tramo', rs.fecha_inicio,
    'fecha_fin_tramo', rs.fecha_fin,
    'id_concepto', rs.id_concepto,
    'id_regla', rs.id_regla,
    'tipo_origen', 'ASIGNACION',
    'clave_origen', 'SUELDO:' || rs.id_asignacion || ':' || rs.id_plan_version || ':' || rs.fecha_inicio,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', rs.concepto_codigo,
    'concepto_nombre', rs.concepto_nombre,
    'categoria', rs.categoria,
    'naturaleza', rs.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', rs.tipo_calculo,
      'monto', rs.monto,
      'configuracion', rs.regla_configuracion,
      'id_plan_version', rs.id_plan_version
    ),
    'formula_snapshot', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN 'monto * dias_pagables'
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN 'monto / dias_laborables_periodo * dias_pagables_laborables'
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN 'monto / divisor_dias * dias_pagables'
      ELSE 'monto * dias_calendario_tramo / dias_calendario_periodo'
    END,
    'base_calculo', rs.monto,
    'cantidad', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.dias_pagables
      ELSE rs.dias_calendario
    END,
    'tarifa', CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0)
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0)
      ELSE rs.monto / EXTRACT(day FROM pe.fecha_fin)::numeric
    END,
    'importe', ROUND(CASE
      WHEN rs.tipo_calculo = 'POR_DIA' THEN rs.monto * rs.dias_pagables
      WHEN rs.regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
        THEN rs.monto / NULLIF(rs.dias_laborables_periodo, 0) * rs.dias_pagables_laborables
      WHEN COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO') = 'DIAS_PAGABLES'
        THEN rs.monto / NULLIF(COALESCE(
          CASE
            WHEN rs.regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
              THEN (rs.regla_configuracion ->> 'divisor_dias')::numeric
            ELSE NULL
          END,
          EXTRACT(day FROM pe.fecha_fin)::numeric
        ), 0) * rs.dias_pagables
      ELSE rs.monto * rs.dias_calendario / EXTRACT(day FROM pe.fecha_fin)::numeric
    END, 2),
    'datos_origen', jsonb_build_object(
      'dias_calendario', rs.dias_calendario,
      'dias_pagables', rs.dias_pagables,
      'dias_laborables_periodo', rs.dias_laborables_periodo,
      'dias_laborables_tramo', rs.dias_laborables_tramo,
      'dias_pagables_laborables', rs.dias_pagables_laborables,
      'requiere_huellero', rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS',
      'fechas_no_laborables', rs.fechas_no_laborables,
      'cargo', rs.cargo_nombre,
      'sucursal', rs.sucursal_nombre,
      'plan', rs.plan_nombre
    )
  ) AS linea
  FROM reglas_sueldo rs
  CROSS JOIN periodo pe
  WHERE rs.id_regla IS NOT NULL
    AND rs.tipo_calculo IN ('FIJO', 'POR_DIA')
    AND COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
), reglas_asistencia AS (
  SELECT DISTINCT ON (aj.id, co.id, fuente.codigo)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    aj.id AS id_jornada_asistencia,
    aj.fecha,
    aj.minutos_tardanza,
    aj.minutos_extra,
    aj.estado_dia,
    fuente.codigo AS fuente_asistencia,
    rs.monto AS sueldo_mensual,
    rs.tipo_calculo AS sueldo_tipo_calculo,
    t.dias_laborables_periodo,
    CASE WHEN aj.horario_snapshot IS NOT NULL THEN
      GREATEST(COALESCE(FLOOR(EXTRACT(EPOCH FROM (aj.salida_programada-aj.entrada_programada))/60)::integer
        - (aj.horario_snapshot->>'minutos_descanso')::integer,t.minutos_ordinarios),0)
      ELSE t.minutos_ordinarios END AS minutos_ordinarios,
    r.id,
    r.id_concepto,
    r.id_cargo,
    r.id_sucursal,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.valor_minimo,
    r.valor_maximo,
    r.tope_importe,
    r.prioridad,
    r.configuracion,
    r.id_estado,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza,
    fuente.cantidad AS cantidad_origen
  FROM tramos t
  JOIN reglas_sueldo rs ON rs.id_asignacion = t.id_asignacion
    AND rs.id_plan_version = t.id_plan_version AND rs.fecha_inicio = t.fecha_inicio
  JOIN public.tb_asistencia_jornada aj
    ON aj.id_asignacion = t.id_asignacion
   AND aj.id_colaborador = p_id_colaborador
   AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  CROSS JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, aj.fecha, p_id_colaborador) r
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  CROSS JOIN LATERAL (
    SELECT 'MINUTOS_TARDANZA'::text codigo,
      public.f_private_asistencia_minutos_tardanza(aj.entrada_programada,aj.entrada_real,5)::numeric cantidad
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_TARDANZA'
    UNION ALL
    SELECT 'MINUTOS_SALIDA_ANTICIPADA',
      GREATEST(FLOOR(EXTRACT(EPOCH FROM (aj.salida_programada-aj.salida_real))/60),0)
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_TARDANZA'
      AND r.tipo_calculo='POR_MINUTO' AND aj.salida_programada IS NOT NULL AND aj.salida_real IS NOT NULL
    UNION ALL
    SELECT 'MINUTOS_EXTRA',CASE WHEN aj.estado_dia='COMPLETO' THEN aj.minutos_extra::numeric ELSE 0 END
    WHERE r.configuracion->>'fuente_asistencia'='MINUTOS_EXTRA'
  ) fuente
  WHERE r.configuracion ->> 'fuente_asistencia' IN (
      'MINUTOS_TARDANZA', 'MINUTOS_EXTRA'
    )
    AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
    AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
    AND UPPER(es.nombre) = 'ACTIVO'
    AND t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(t.jornada_dias_semana)
    AND NOT (aj.fecha = ANY(t.fechas_no_laborables))
  ORDER BY aj.id, co.id, fuente.codigo,
    ((r.id_cargo IS NOT NULL)::integer + (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC, r.id DESC
), detalle_asistencia AS (
  SELECT jsonb_build_object(
    'id_asignacion', ra.id_asignacion,
    'id_plan_version', ra.id_plan_version,
    'fecha_inicio_tramo', ra.fecha_inicio,
    'fecha_fin_tramo', ra.fecha_fin,
    'id_concepto', ra.id_concepto,
    'id_regla', ra.id,
    'tipo_origen', 'ASISTENCIA',
    'clave_origen', 'ASISTENCIA:' || ra.id_jornada_asistencia || ':' || ra.id_concepto ||
      CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA' THEN ':SALIDA_ANTICIPADA' ELSE '' END,
    'id_evento', NULL,
    'id_jornada', ra.id_jornada_asistencia,
    'id_operacion', NULL,
    'id_excepcion', NULL,
    'concepto_codigo', ra.concepto_codigo,
    'concepto_nombre', CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA'
      THEN 'Descuento por salida anticipada' ELSE ra.concepto_nombre END,
    'categoria', ra.categoria,
    'naturaleza', ra.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ra.tipo_calculo,
      'monto', ra.monto,
      'configuracion', ra.configuracion
    ),
    'formula_snapshot', CASE WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
      THEN 'valor_minuto_ordinario * (minutos_primer_tramo * (1+recargo_primero/100) + minutos_siguientes * (1+recargo_siguiente/100))'
      ELSE 'monto * cantidad_asistencia' END,
    'base_calculo', ra.cantidad_origen,
    'cantidad', ra.cantidad_origen,
    'tarifa', CASE WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
      THEN ra.sueldo_mensual / NULLIF(ra.dias_laborables_periodo * ra.minutos_ordinarios, 0)
      ELSE ra.monto END,
    'importe', ROUND(CASE
      WHEN ra.configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS' THEN
        public.f_private_compensacion_importe_extra(ra.cantidad_origen::integer,
          ra.sueldo_mensual / NULLIF(ra.dias_laborables_periodo * ra.minutos_ordinarios, 0), ra.configuracion)
      WHEN ra.tipo_calculo = 'FIJO' THEN ra.monto
      ELSE ra.monto * ra.cantidad_origen
    END, 2),
    'datos_origen', jsonb_build_object(
      'fecha', ra.fecha,
      'estado_dia', ra.estado_dia,
      'minutos_tardanza', ra.minutos_tardanza,
      'minutos_extra', ra.minutos_extra,
      'fuente_asistencia', ra.fuente_asistencia,
      'minutos_salida_anticipada', CASE WHEN ra.fuente_asistencia='MINUTOS_SALIDA_ANTICIPADA' THEN ra.cantidad_origen ELSE 0 END,
      'sueldo_mensual', ra.sueldo_mensual,
      'dias_laborables_periodo', ra.dias_laborables_periodo,
      'minutos_ordinarios', ra.minutos_ordinarios
    )
  ) AS linea
  FROM reglas_asistencia ra
  WHERE ra.cantidad_origen > 0
    AND ra.tipo_calculo IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')
    AND (ra.configuracion ->> 'metodo_extra' IS DISTINCT FROM 'RECARGO_TRAMOS'
      OR (ra.sueldo_tipo_calculo = 'FIJO' AND ra.sueldo_mensual > 0
        AND ra.dias_laborables_periodo > 0 AND ra.minutos_ordinarios > 0))
), operaciones_pagadas AS (
  SELECT
    op.*,
    COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
      AS fecha_atribucion,
    GREATEST(COALESCE(op.monto_deposito_cliente, 0), 0)::numeric
      AS base_operacion
  FROM periodo pe
  JOIN public.tb_operacion_proceso op
    ON UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
   AND (
     COALESCE(op.fecha_pagado, op.fecha_deposito_cliente, op.fecha_registro)
     AT TIME ZONE pe.zona_horaria
   )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
  WHERE NOT EXISTS (
    SELECT 1
    FROM public.tb_operacion_proceso_eliminada oe
    WHERE oe.id_operacion_proceso = op.id
  )
), fuentes_operacion AS (
  SELECT
    op.id AS id_operacion,
    op.fecha_atribucion,
    op.base_operacion,
    op.codigo_operacion_deposito_cliente,
    op.id_cliente,
    op.dni_cliente,
    op.nombre_cliente,
    op.tipo_servicio,
    'OPERACION_PAGADA_GESTOR'::text AS fuente_operacion
  FROM operaciones_pagadas op
  JOIN colaborador c
    ON COALESCE(op.id_usuario_gestor, op.id_usuario) = c.id_usuario

  UNION ALL

  SELECT
    primera.id AS id_operacion,
    primera.fecha_atribucion,
    GREATEST(COALESCE(primera.monto_deposito_cliente, 0), 0)::numeric,
    primera.codigo_operacion_deposito_cliente,
    primera.id_cliente,
    primera.dni_cliente,
    primera.nombre_cliente,
    primera.tipo_servicio,
    'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'::text
  FROM periodo pe
  JOIN colaborador c ON c.id_usuario IS NOT NULL
  JOIN public.tb_cliente cli ON cli.id_usuario = c.id_usuario
  JOIN LATERAL (
    SELECT
      op.*,
      (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        AS fecha_atribucion
    FROM public.tb_operacion_proceso op
    WHERE op.id_cliente = cli.id
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_proceso_eliminada oe
        WHERE oe.id_operacion_proceso = op.id
      )
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        >= cli.fecha_registro
      AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz
        <= cli.fecha_registro + INTERVAL '7 days'
    ORDER BY
      (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz,
      op.id
    LIMIT 1
  ) primera ON true
  WHERE (
    primera.fecha_atribucion AT TIME ZONE pe.zona_horaria
  )::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
), reglas_operacion AS (
  SELECT DISTINCT ON (fo.id_operacion, r.id_concepto)
    t.id_asignacion,
    t.id_plan_version,
    t.fecha_inicio,
    t.fecha_fin,
    fo.*,
    r.id AS id_regla,
    r.id_concepto,
    r.tipo_calculo,
    r.monto,
    r.porcentaje,
    r.tope_importe,
    r.configuracion,
    co.codigo AS concepto_codigo,
    co.nombre AS concepto_nombre,
    co.categoria,
    co.naturaleza
  FROM fuentes_operacion fo
  JOIN tramos t
    ON (fo.fecha_atribucion AT TIME ZONE (
      SELECT zona_horaria FROM periodo LIMIT 1
    ))::date BETWEEN t.fecha_inicio AND t.fecha_fin
  JOIN LATERAL public.f_private_compensacion_reglas_colaborador_fecha(t.id_plan, t.fecha_inicio, p_id_colaborador) r
    ON r.configuracion ->> 'fuente_operacion' = fo.fuente_operacion
   AND (r.id_cargo IS NULL OR r.id_cargo = t.id_cargo)
   AND (r.id_sucursal IS NULL OR r.id_sucursal = t.id_sucursal)
  JOIN public.tb_compensacion_concepto co ON co.id = r.id_concepto
  JOIN public.tb_estado es ON es.id = r.id_estado
  WHERE UPPER(BTRIM(es.nombre)) = 'ACTIVO'
    AND co.naturaleza = 'INGRESO'
    AND (co.codigo NOT IN('COMISION_REGISTRO_EFECTIVIZACION','COMISION_AUDITAR_NUEVOS') OR t.cargo_codigo NOT IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS') OR EXISTS(
      SELECT 1 FROM public.tb_cliente cn WHERE cn.id=fo.id_cliente
      AND fo.fecha_atribucion BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
      AND fo.id_operacion=(SELECT first_op.id FROM public.tb_operacion_proceso first_op
        CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(first_op.id) st
        WHERE first_op.id_cliente=cn.id AND st->>'pagada'='true'
          AND (st->>'fecha_pago')::timestamptz BETWEEN cn.fecha_registro AND cn.fecha_registro+interval '168 hours'
        ORDER BY (st->>'fecha_pago')::timestamptz,first_op.id LIMIT 1)))
    AND co.categoria IN ('BONO', 'COMISION')
    AND r.tipo_calculo IN ('FIJO', 'POR_UNIDAD', 'PORCENTAJE')
    AND (r.valor_minimo IS NULL OR fo.base_operacion >= r.valor_minimo)
    AND (r.valor_maximo IS NULL OR fo.base_operacion <= r.valor_maximo)
  ORDER BY
    fo.id_operacion,
    r.id_concepto,
    ((r.id_cargo IS NOT NULL)::integer +
     (r.id_sucursal IS NOT NULL)::integer) DESC,
    r.prioridad DESC,
    r.id DESC
), detalle_operaciones AS (
  SELECT jsonb_build_object(
    'id_asignacion', ro.id_asignacion,
    'id_plan_version', ro.id_plan_version,
    'fecha_inicio_tramo', ro.fecha_inicio,
    'fecha_fin_tramo', ro.fecha_fin,
    'id_concepto', ro.id_concepto,
    'id_regla', ro.id_regla,
    'tipo_origen', 'OPERACION',
    'clave_origen', 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla,
    'id_evento', NULL,
    'id_jornada', NULL,
    'id_operacion', ro.id_operacion,
    'id_excepcion', NULL,
    'concepto_codigo', ro.concepto_codigo,
    'concepto_nombre', ro.concepto_nombre,
    'categoria', ro.categoria,
    'naturaleza', ro.naturaleza,
    'regla_snapshot', jsonb_build_object(
      'tipo_calculo', ro.tipo_calculo,
      'monto', ro.monto,
      'porcentaje', ro.porcentaje,
      'tope_importe', ro.tope_importe,
      'configuracion', ro.configuracion
    ),
    'formula_snapshot', CASE ro.tipo_calculo
      WHEN 'PORCENTAJE' THEN 'monto_deposito_cliente * porcentaje / 100'
      ELSE 'monto fijo por operacion elegible'
    END,
    'base_calculo', ro.base_operacion,
    'cantidad', 1,
    'tarifa', CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE' THEN ro.porcentaje
      ELSE ro.monto
    END,
    'importe', ROUND(LEAST(
      calculo.importe_calculado,
      COALESCE(ro.tope_importe, calculo.importe_calculado)
    ), 2),
    'datos_origen', jsonb_build_object(
      'fuente_operacion', ro.fuente_operacion,
      'fecha_atribucion', ro.fecha_atribucion,
      'codigo_operacion', ro.codigo_operacion_deposito_cliente,
      'id_cliente', ro.id_cliente,
      'dni_cliente', ro.dni_cliente,
      'nombre_cliente', ro.nombre_cliente,
      'tipo_servicio', ro.tipo_servicio,
      'monto_deposito_cliente', ro.base_operacion
    )
  ) AS linea
  FROM reglas_operacion ro
  CROSS JOIN LATERAL (
    SELECT CASE
      WHEN ro.tipo_calculo = 'PORCENTAJE'
        THEN ro.base_operacion * COALESCE(ro.porcentaje, 0) / 100
      ELSE COALESCE(ro.monto, 0)
    END AS importe_calculado
  ) calculo
  WHERE calculo.importe_calculado > 0
), detalle_eventos AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL,
    'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL,
    'fecha_fin_tramo', NULL,
    'id_concepto', co.id,
    'id_regla', ev.id_regla_aplicada,
    'tipo_origen', 'EVENTO',
    'clave_origen', 'EVENTO:' || ev.id,
    'id_evento', ev.id,
    'id_jornada', NULL,
    'id_operacion', CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' OR EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion ma JOIN public.tb_compensacion_cargo mc ON mc.id=ma.id_cargo AND mc.codigo='DISENO_MARKETING'
      WHERE ma.id_colaborador=ev.id_colaborador_beneficiario AND (ev.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN ma.fecha_inicio AND coalesce(ma.fecha_fin,'infinity'::date))
      THEN (SELECT min(mr.id_operacion) FROM public.tb_compensacion_evento_referencia mr WHERE mr.id_evento=ev.id AND mr.id_operacion IS NOT NULL) END,
    'id_excepcion', NULL,
    'concepto_codigo', co.codigo,
    'concepto_nombre', co.nombre,
    'categoria', co.categoria,
    'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'importe aprobado del evento',
    'base_calculo', COALESCE(ev.base_calculo, 0),
    'cantidad', COALESCE(ev.cantidad, 1),
    'tarifa', COALESCE(ev.tarifa_aplicada, ev.importe_aprobado, 0),
    'importe', ev.importe_aprobado,
    'datos_origen', jsonb_build_object(
      'tipo_evento', te.codigo,
      'categoria_evento', te.categoria,
      'fecha_evento', ev.fecha_evento,
      'evidencia', ev.evidencia,
      'referencias_marketing',CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' THEN ev.datos->'fuente_operacion' ELSE NULL END
    )
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co ON co.id = te.id_concepto
  WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND public.f_private_compensacion_marketing_evento_vigente(ev.id)
    AND (NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador cp JOIN public.tb_usuario up ON up.id=cp.id_usuario WHERE cp.id=p_id_colaborador AND up.id_rol=2)
      OR public.f_private_compensacion_pagos_evento_vigente(ev.id))
    AND ev.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS'
    AND co.codigo NOT IN ('BONO_PUNTUALIDAD','BONO_LIDERAZGO')
    -- Una incidencia posterior a la revision afecta el bono todavia no liquidado.
    -- Pendiente: retener para revisar; confirmado: no aplica. Sin alterar pagos historicos.
    AND (te.codigo<>'META_SEDE_SAFETYPAY' OR NOT EXISTS(
      SELECT 1 FROM public.tb_compensacion_asignacion a
      CROSS JOIN LATERAL public.f_private_compensacion_meta_sede_chats(a.id_sucursal,ev.periodo_imputacion) ch
      WHERE a.id=(ev.criterios_validacion_snapshot->>'id_asignacion')::bigint
        AND ((ch->>'pendientes')::bigint>0 OR (ch->>'confirmados')::bigint>0)))
), detalle_incidencia_descuento AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_DESCUENTO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', CASE WHEN efectivo.cronologico THEN 'Incidencia confirmada posterior a perdida de puntualidad; orden cronologico del hecho' ELSE 'descuento aprobado de incidencia' END,
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', efectivo.importe, 'importe', efectivo.importe,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo,
      'importe_snapshot_original',ev.importe_aprobado,'evaluacion_cronologica',efectivo.cronologico)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_responsable = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_descuento')::bigint
  CROSS JOIN LATERAL (
    SELECT coalesce(ev.criterios_validacion_snapshot->>'codigo_penalidad',
      (SELECT pt.codigo FROM public.tb_compensacion_penalidad_tipo pt WHERE pt.id=ev.id_penalidad_tipo),'') AS codigo
  ) penalidad
  CROSS JOIN LATERAL (
    SELECT CASE WHEN penalidad.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA')
      THEN public.f_private_compensacion_jefatura_descuento_incidente(ev.id)
      WHEN penalidad.codigo ~ '^PAG_[A-Z_]+_(UNIFORME|INDISCIPLINA)$' THEN public.f_private_compensacion_pagos_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN public.f_private_compensacion_marketing_descuento_incidente(ev.id)
      WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')
      THEN public.f_private_compensacion_facturacion_descuento_incidente(ev.id)
      ELSE ev.importe_aprobado END AS importe,
      penalidad.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA','FAC_UNIFORME','FAC_INDISCIPLINA','MKT_UNIFORME','MKT_INDISCIPLINA') AS cronologico
  ) efectivo
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND penalidad.codigo <> 'JEFE_ERROR_CUADRO' AND penalidad.codigo !~ '^PAG_[A-Z_]+_ERROR_CUADRO$'
), detalle_incidencia_bono AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint,
    'id_regla', NULL, 'tipo_origen', 'EVENTO',
    'clave_origen', 'INCIDENCIA_BONO:' || ev.id,
    'id_evento', ev.id, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', co.naturaleza,
    'regla_snapshot', ev.criterios_validacion_snapshot,
    'formula_snapshot', 'bono aprobado al reportante',
    'base_calculo', 1, 'cantidad', 1,
    'tarifa', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'importe', (ev.criterios_validacion_snapshot ->> 'importe_bono_reportante')::numeric,
    'datos_origen', jsonb_build_object('id_penalidad_tipo', ev.id_penalidad_tipo)
  ) AS linea
  FROM periodo pe
  JOIN public.tb_compensacion_evento ev
    ON ev.periodo_imputacion = pe.periodo
   AND ev.id_colaborador_beneficiario = p_id_colaborador
   AND ev.estado_evento = 'APROBADO'
  JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
  JOIN public.tb_compensacion_concepto co
    ON co.id = (ev.criterios_validacion_snapshot ->> 'id_concepto_bono_reportante')::bigint
  WHERE te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND COALESCE(
      NULLIF(ev.criterios_validacion_snapshot ->> 'importe_bono_reportante', '')::numeric,
      0
    ) > 0
    AND ev.datos->>'rol_reportante_registro' IS DISTINCT FROM '5'
), detalle_ajustes AS (
  SELECT jsonb_build_object(
    'id_asignacion', NULL, 'id_plan_version', NULL,
    'fecha_inicio_tramo', NULL, 'fecha_fin_tramo', NULL,
    'id_concepto', aj.id_concepto, 'id_regla', NULL,
    'tipo_origen', 'AJUSTE', 'clave_origen', 'AJUSTE:' || aj.id,
    'id_evento', NULL, 'id_jornada', NULL, 'id_operacion', NULL, 'id_excepcion', NULL,
    'concepto_codigo', co.codigo, 'concepto_nombre', co.nombre,
    'categoria', co.categoria, 'naturaleza', aj.naturaleza,
    'regla_snapshot', '{}'::jsonb, 'formula_snapshot', 'ajuste aprobado',
    'base_calculo', aj.monto, 'cantidad', 1, 'tarifa', aj.monto, 'importe', aj.monto,
    'datos_origen', jsonb_build_object('motivo', aj.motivo, 'evidencia', aj.evidencia)
  ) AS linea
  FROM public.tb_compensacion_ajuste aj
  JOIN public.tb_compensacion_concepto co ON co.id = aj.id_concepto
  WHERE aj.id_periodo_destino = p_id_periodo
    AND aj.id_colaborador = p_id_colaborador
    AND aj.estado_ajuste = 'APROBADO'
), metas_auto AS (
  SELECT public.f_private_compensacion_meta_area_calcular(p_id_periodo,p_id_colaborador) AS datos
), puntualidad_auto AS (
  SELECT public.f_private_compensacion_puntualidad_mes(pe.periodo,p_id_colaborador) AS datos FROM periodo pe
), liderazgo_auto AS (
  SELECT public.f_private_compensacion_liderazgo_mes(pe.periodo,p_id_colaborador) AS datos FROM periodo pe
  ), detalles_base AS (
  SELECT linea FROM detalle_sueldo
  UNION ALL SELECT linea FROM detalle_asistencia
  UNION ALL SELECT linea FROM detalle_operaciones
  UNION ALL SELECT linea FROM detalle_eventos
  UNION ALL SELECT j FROM public.f_private_compensacion_marketing_descuentos(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_pagos_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_jefatura_registro_presencial(p_id_periodo,p_id_colaborador) j
    UNION ALL SELECT j FROM public.f_private_compensacion_facturacion_auditoria_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT j FROM public.f_private_compensacion_tiktok_detalles(p_id_periodo,p_id_colaborador) j
  UNION ALL SELECT linea FROM detalle_incidencia_descuento
  UNION ALL SELECT linea FROM detalle_incidencia_bono
  UNION ALL SELECT linea FROM detalle_ajustes
  UNION ALL SELECT x FROM metas_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'detalles') x
  UNION ALL SELECT x || jsonb_build_object('id_asignacion',t.id_asignacion,'id_plan_version',t.id_plan_version,
    'fecha_inicio_tramo',t.fecha_inicio,'fecha_fin_tramo',t.fecha_fin)
    FROM liderazgo_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'detalles') x
    CROSS JOIN LATERAL (SELECT tx.* FROM tramos tx WHERE tx.id_asignacion=(x->>'id_asignacion')::bigint
      ORDER BY tx.fecha_fin DESC,tx.fecha_inicio DESC LIMIT 1) t
  UNION ALL SELECT jsonb_build_object(
    'id_asignacion',t.id_asignacion,'id_plan_version',t.id_plan_version,
    'fecha_inicio_tramo',t.fecha_inicio,'fecha_fin_tramo',t.fecha_fin,
    'id_concepto',(b.datos->>'id_concepto')::bigint,'id_regla',(b.datos->>'id_regla')::bigint,
    'tipo_origen','ASISTENCIA','clave_origen','PUNTUALIDAD:'||(b.datos->>'periodo')||':'||p_id_colaborador,
    'id_evento',NULL,'id_jornada',(b.datos->>'id_jornada')::bigint,'id_operacion',NULL,'id_excepcion',NULL,
    'concepto_codigo','BONO_PUNTUALIDAD','concepto_nombre','Bono puntualidad y disciplina',
    'categoria','BONO','naturaleza','INGRESO','regla_snapshot',b.datos->'regla_snapshot',
    'formula_snapshot','Bono mensual automático: sin tardanzas mayores a 5 minutos',
    'base_calculo',1,'cantidad',1,'tarifa',(b.datos->>'importe')::numeric,
    'importe',(b.datos->>'importe')::numeric,'datos_origen',b.datos)
    FROM puntualidad_auto b
    JOIN public.tb_asistencia_jornada j ON j.id=(b.datos->>'id_jornada')::bigint
    JOIN tramos t ON t.id_asignacion=(b.datos->>'id_asignacion')::bigint
      AND j.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
    WHERE b.datos->>'estado'='CONSERVA' AND (b.datos->>'importe')::numeric>0
  ), detalles AS (
    SELECT linea FROM detalles_base
    UNION ALL SELECT x FROM public.f_private_compensacion_pagos_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
    UNION ALL
    SELECT x FROM public.f_private_compensacion_jefatura_cuadro(p_id_periodo,p_id_colaborador,
      coalesce((SELECT sum((linea->>'importe')::numeric) FROM detalles_base
        WHERE linea->>'categoria'='COMISION' AND linea->>'naturaleza'='INGRESO'),0)) x
  ), bloqueos AS (
  SELECT jsonb_build_object('codigo','MARKETING_FUENTE_EN_REVISION','mensaje','Fuente de Marketing aprobada requiere revision o ajuste autorizado','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE (e.id_colaborador_beneficiario=p_id_colaborador OR e.id_colaborador_responsable=p_id_colaborador) AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_marketing_evento_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','PAGOS_FUENTE_EN_REVISION','mensaje','Una fuente aprobada de Pagos requiere nueva revision','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND e.id_penalidad_tipo IS NULL AND NOT public.f_private_compensacion_pagos_evento_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','FACTURACION_AUDITORIA_EN_REVISION','mensaje','Una fuente de auditoria aprobada requiere nueva revision antes de consolidar','id_evento',e.id) AS bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE e.id_colaborador_beneficiario=p_id_colaborador AND e.estado_evento='APROBADO' AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
    AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(e.id)
  UNION ALL
  SELECT jsonb_build_object('codigo','FACTURACION_INNOVACION_EN_IMPLEMENTACION','mensaje','La propuesta requiere implementacion comprobada antes de consolidar','id_evento',e.id)
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo='PROPUESTA_INNOVACION'
  JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario
  JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=5
  WHERE c.id=p_id_colaborador AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_innovacion_comprobada(e.id)
  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'SIN_ASIGNACION',
    'mensaje', 'El colaborador no tiene tramos de asignacion con matriz publicada'
  ) AS bloqueo
  WHERE NOT EXISTS (SELECT 1 FROM tramos)

  UNION ALL
  SELECT jsonb_build_object('codigo', 'CALENDARIO_ANIO_PENDIENTE',
    'mensaje', 'El calendario de feriados de la regla no cubre el anio del periodo', 'id_regla', rs.id_regla)
  FROM reglas_sueldo rs CROSS JOIN periodo pe
  WHERE rs.regla_configuracion ? 'calendario_anio'
    AND rs.regla_configuracion ->> 'calendario_anio' IS DISTINCT FROM EXTRACT(year FROM pe.periodo)::integer::text

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'SIN_REGLA_SUELDO',
    'mensaje', 'Un tramo no tiene regla de sueldo FIJO o POR_DIA',
    'id_asignacion', id_asignacion,
    'id_plan_version', id_plan_version
  )
  FROM reglas_sueldo
  WHERE id_regla IS NULL
     OR tipo_calculo NOT IN ('FIJO', 'POR_DIA')
     OR COALESCE(
       regla_configuracion ->> 'metodo_prorrateo',
       'DIAS_CALENDARIO'
     ) NOT IN ('DIAS_CALENDARIO', 'DIAS_PAGABLES', 'DIAS_LABORABLES')
     OR (
       regla_configuracion ->> 'metodo_prorrateo' = 'DIAS_LABORABLES'
       AND (tipo_calculo <> 'FIJO' OR dias_laborables_periodo <= 0)
     )
     OR (
       COALESCE(
         regla_configuracion ->> 'metodo_prorrateo',
         'DIAS_CALENDARIO'
       ) = 'DIAS_PAGABLES'
       AND regla_configuracion ? 'divisor_dias'
       AND (
         regla_configuracion ->> 'divisor_dias' !~ '^[0-9]+([.][0-9]+)?$'
         OR CASE
           WHEN regla_configuracion ->> 'divisor_dias' ~ '^[0-9]+([.][0-9]+)?$'
             THEN (regla_configuracion ->> 'divisor_dias')::numeric <= 0
           ELSE true
         END
       )
     )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_INCOMPLETA',
    'mensaje', 'Faltan jornadas consolidadas para un tramo con prorrateo por asistencia',
    'id_asignacion', rs.id_asignacion,
    'jornadas_esperadas', esperado.jornadas_esperadas,
    'jornadas_registradas', esperado.jornadas_registradas
  )
  FROM reglas_sueldo rs
  JOIN LATERAL (
    SELECT
      (
        SELECT COUNT(*)
        FROM generate_series(rs.fecha_inicio, rs.fecha_fin, INTERVAL '1 day') gs
        JOIN public.tb_compensacion_jornada jo ON jo.id = rs.id_jornada
        WHERE EXTRACT(isodow FROM gs)::smallint = ANY(jo.dias_semana)
          AND NOT (gs::date = ANY(rs.fechas_no_laborables))
      ) AS jornadas_esperadas,
      (
        SELECT COUNT(*)
        FROM public.tb_asistencia_jornada aj
        WHERE aj.id_asignacion = rs.id_asignacion
          AND aj.id_colaborador = p_id_colaborador
          AND aj.fecha BETWEEN rs.fecha_inicio AND rs.fecha_fin
          AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(rs.jornada_dias_semana)
          AND NOT (aj.fecha = ANY(rs.fechas_no_laborables))
      ) AS jornadas_registradas
  ) esperado ON true
  WHERE COALESCE(
      rs.regla_configuracion ->> 'metodo_prorrateo',
      'DIAS_CALENDARIO'
    ) IN ('DIAS_PAGABLES', 'DIAS_LABORABLES')
    AND rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND esperado.jornadas_registradas < esperado.jornadas_esperadas

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_MARCACION_INCOMPLETA',
    'mensaje', 'Una marcacion incompleta requiere resolucion antes de liquidar',
    'id_asignacion', rs.id_asignacion,
    'id_jornada', aj.id,
    'fecha', aj.fecha,
    'estado_dia', aj.estado_dia
  )
  FROM reglas_sueldo rs
  JOIN public.tb_asistencia_jornada aj ON aj.id_asignacion = rs.id_asignacion
    AND aj.id_colaborador = p_id_colaborador
    AND aj.fecha BETWEEN rs.fecha_inicio AND rs.fecha_fin
  WHERE rs.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS'
    AND (rs.tipo_calculo = 'POR_DIA'
      OR COALESCE(rs.regla_configuracion ->> 'metodo_prorrateo', 'DIAS_CALENDARIO')
        IN ('DIAS_PAGABLES', 'DIAS_LABORABLES'))
    AND EXTRACT(isodow FROM aj.fecha)::smallint = ANY(rs.jornada_dias_semana)
    AND NOT (aj.fecha = ANY(rs.fechas_no_laborables))
    AND aj.estado_dia IN ('FALTA_ENTRADA', 'FALTA_SALIDA', 'PENDIENTE')

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'REGLA_ASISTENCIA_NO_SOPORTADA',
    'mensaje', 'Una regla automatica de asistencia usa un tipo de calculo no soportado',
    'id_regla', id,
    'tipo_calculo', tipo_calculo
  )
  FROM reglas_asistencia
  WHERE tipo_calculo NOT IN ('FIJO', 'POR_MINUTO', 'POR_UNIDAD')
     OR (configuracion ->> 'metodo_extra' = 'RECARGO_TRAMOS'
       AND (sueldo_tipo_calculo IS DISTINCT FROM 'FIJO' OR sueldo_mensual IS NULL
         OR sueldo_mensual <= 0 OR dias_laborables_periodo <= 0 OR minutos_ordinarios <= 0))

  UNION ALL
  SELECT jsonb_build_object('codigo', 'TRABAJO_NO_LABORABLE_PENDIENTE',
    'mensaje', 'Hay trabajo registrado fuera del calendario; requiere evaluar compensacion o descanso',
    'id_jornada', aj.id, 'fecha', aj.fecha)
  FROM tramos t JOIN public.tb_asistencia_jornada aj ON aj.id_asignacion = t.id_asignacion
    AND aj.id_colaborador = p_id_colaborador AND aj.fecha BETWEEN t.fecha_inicio AND t.fecha_fin
  WHERE t.cargo_codigo <> 'ASISTENTE_VIRTUAL_PAGOS' AND aj.estado_dia = 'COMPLETO'
    AND (aj.fecha = ANY(t.fechas_no_laborables)
      OR EXTRACT(isodow FROM aj.fecha)::smallint <> ALL(t.jornada_dias_semana))

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'ASISTENCIA_PENDIENTE',
    'mensaje', 'Existen solicitudes de asistencia pendientes'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_asistencia_solicitud so
    JOIN public.tb_asistencia_jornada aj ON aj.id = so.id_jornada
    JOIN periodo pe ON true
    WHERE so.id_colaborador = p_id_colaborador
      AND so.estado_solicitud = 'PENDIENTE'
      AND aj.fecha BETWEEN pe.fecha_inicio AND pe.fecha_fin
  )

  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EVENTO_PENDIENTE',
    'mensaje', 'Existen eventos monetarios pendientes de decision'
  )
  WHERE EXISTS (
    SELECT 1
    FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id = ev.id_tipo_evento
    JOIN periodo pe ON true
    WHERE ev.periodo_imputacion = pe.periodo
      AND te.codigo <> 'BONO_PUNTUALIDAD'
      -- El evento de captura TikTok sigue pendiente: la conversion se calcula
      -- desde operaciones finales y la cuota de jefatura tiene revision propia.
      AND NOT (te.codigo='TIKTOK_LIVE' AND ev.fuente='CLIENTE'
        AND ev.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS')
      AND ev.estado_evento IN ('BORRADOR', 'PENDIENTE')
      AND p_id_colaborador IN (
        ev.id_colaborador_beneficiario,
        ev.id_colaborador_responsable
      )
      AND (
        te.id_concepto IS NOT NULL
        OR te.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
      )
  )

  UNION ALL
  SELECT jsonb_build_object('codigo','META_SEDE_CHATS_EN_REVISION',
    'mensaje','El bono de meta de sede requiere revisar reportes de chats; un pendiente no lo anula')
  WHERE EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento ev
    JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento AND te.codigo='META_SEDE_SAFETYPAY'
    JOIN periodo pe ON pe.periodo=ev.periodo_imputacion
    JOIN public.tb_compensacion_asignacion a ON a.id=(ev.criterios_validacion_snapshot->>'id_asignacion')::bigint
    CROSS JOIN LATERAL public.f_private_compensacion_meta_sede_chats(a.id_sucursal,ev.periodo_imputacion) ch
    WHERE ev.id_colaborador_beneficiario=p_id_colaborador AND ev.estado_evento='APROBADO'
      AND (ch->>'pendientes')::bigint>0)

  UNION ALL
  SELECT jsonb_build_object('codigo','CUOTA_TIKTOK_PENDIENTE',
    'mensaje','Hay conversiones TikTok de Jefatura pagadas cuya cuota de sede aun no tiene revision administrativa')
  WHERE EXISTS (
    SELECT 1 FROM public.f_private_compensacion_tiktok_clientes(p_id_colaborador) j
    JOIN periodo pe ON ((j->>'fecha_efectiva')::timestamptz AT TIME ZONE pe.zona_horaria)::date BETWEEN pe.fecha_inicio AND pe.fecha_fin
    WHERE j->'requiere_cuota'='true'::jsonb AND j->>'estado_operacion'='Pagado'
      AND j#>'{revision_cuota,cuota_cumplida}' IS NULL
  )
  UNION ALL
  SELECT jsonb_build_object(
    'codigo', 'EXCEPCION_NO_IMPLEMENTADA',
    'mensaje', 'Existe una excepcion aprobada que requiere definir modo ADICION o REEMPLAZO',
    'id_excepcion', ex.id
  )
  FROM public.tb_compensacion_excepcion ex
  JOIN periodo pe ON true
  WHERE ex.id_colaborador = p_id_colaborador
    AND ex.estado_aprobacion = 'APROBADA'
    AND ex.fecha_inicio <= pe.fecha_fin
    AND (ex.fecha_fin IS NULL OR ex.fecha_fin >= pe.fecha_inicio)
  UNION ALL
  SELECT x FROM metas_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'bloqueos') x
  UNION ALL
  SELECT x FROM liderazgo_auto m CROSS JOIN LATERAL jsonb_array_elements(m.datos->'bloqueos') x
), totales AS (
  SELECT
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'SUELDO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_sueldo,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'BONO' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_bonos,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'categoria' = 'COMISION' AND linea ->> 'naturaleza' = 'INGRESO'
    ), 0) AS total_comisiones,
    COALESCE(SUM((linea ->> 'importe')::numeric) FILTER (
      WHERE linea ->> 'naturaleza' = 'DESCUENTO'
    ), 0) AS total_descuentos
  FROM detalles
)
SELECT jsonb_build_object(
  'periodo', (SELECT to_jsonb(pe) FROM periodo pe),
  'colaborador', (SELECT jsonb_build_object(
    'id', c.id,
    'tipo_documento', c.tipo_documento,
    'numero_documento', c.numero_documento,
    'nombre_completo', c.nombre_completo
  ) FROM colaborador c),
  'tramos', COALESCE((SELECT jsonb_agg(jsonb_build_object(
    'id_asignacion', t.id_asignacion,
    'id_plan_version', t.id_plan_version,
    'fecha_inicio', t.fecha_inicio,
    'fecha_fin', t.fecha_fin,
    'dias_calendario', t.dias_calendario,
    'dias_pagables', t.dias_pagables,
    'dias_laborables_periodo', t.dias_laborables_periodo,
    'dias_laborables_tramo', t.dias_laborables_tramo,
    'dias_pagables_laborables', t.dias_pagables_laborables,
    'asignacion_snapshot', jsonb_build_object(
      'id_cargo', t.id_cargo, 'cargo_codigo', t.cargo_codigo, 'cargo_nombre', t.cargo_nombre,
      'id_sucursal', t.id_sucursal, 'sucursal_nombre', t.sucursal_nombre,
      'id_jornada', t.id_jornada, 'jornada_codigo', t.jornada_codigo,
      'jornada_nombre', t.jornada_nombre, 'id_plan', t.id_plan,
      'plan_codigo', t.plan_codigo, 'plan_nombre', t.plan_nombre,
      'numero_version', t.numero_version
    )
  ) ORDER BY t.fecha_inicio, t.id_asignacion) FROM tramos t), '[]'::jsonb),
  'detalles', COALESCE((SELECT jsonb_agg(linea ORDER BY linea ->> 'clave_origen') FROM detalles), '[]'::jsonb),
  'bloqueos', COALESCE((SELECT jsonb_agg(bloqueo) FROM bloqueos), '[]'::jsonb),
  'puede_calcular', NOT EXISTS (SELECT 1 FROM bloqueos),
  'total_sueldo', ROUND(t.total_sueldo, 2),
  'total_bonos', ROUND(t.total_bonos, 2),
  'total_comisiones', ROUND(t.total_comisiones, 2),
  'total_descuentos', ROUND(t.total_descuentos, 2),
  'total_pagar', ROUND(
    t.total_sueldo + t.total_bonos + t.total_comisiones - t.total_descuentos,
    2
  )
)
FROM totales t;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_mis_bonos_datos(p_mes date, p_vista text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; col bigint; usuario bigint; rol bigint; mes date; periodo bigint; liquidacion bigint;
 lineas jsonb:='[]'; registros jsonb; simulacion jsonb:='{}';
BEGIN
 ctx:=public.f_private_compensacion_contexto('MIS_BONOS','CONSULTAR');
 col:=nullif(ctx->>'id_colaborador','')::bigint;usuario:=nullif(ctx->>'id_usuario','')::bigint;
 SELECT u.id_rol INTO rol FROM public.tb_usuario u
   JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
   JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
   JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
   WHERE u.id=usuario AND u.auth_user_id=auth.uid() AND c.id=col AND NOT coalesce(u.flag_super_admin,false);
 IF ctx->>'alcance' IS DISTINCT FROM 'PROPIO' OR col IS NULL OR rol IS NULL OR rol NOT IN(2,3,4,5,6)
 THEN RAISE EXCEPTION 'Consulta exclusiva de un perfil personal de Compensaciones'; END IF;
 -- El rol de Facturacion no habilita administracion ni sustituye el cargo vigente.
 IF rol=5 AND (coalesce((ctx->>'es_admin')::boolean,false)
   OR coalesce((ctx->>'es_super_admin')::boolean,false) OR NOT EXISTS(
   SELECT 1 FROM public.tb_compensacion_asignacion a
   JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
   JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='FACTURACION'
   JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
   WHERE a.id_colaborador=col AND (now() AT TIME ZONE 'America/Lima')::date
     BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)))
 THEN RAISE EXCEPTION 'Facturacion requiere cargo activo y vigente sin administracion'; END IF;
 IF rol=2 THEN PERFORM public.f_private_compensacion_pagos_perfil(col); END IF;
 IF rol=6 THEN PERFORM public.f_private_compensacion_marketing_perfil(col); END IF;
 IF p_mes IS NULL OR p_vista IS NULL OR p_vista NOT IN('SEGUIMIENTO','LIQUIDADO') THEN RAISE EXCEPTION 'Periodo o vista invalida'; END IF;
 mes:=date_trunc('month',p_mes)::date;
 SELECT id INTO periodo FROM public.tb_compensacion_periodo WHERE tb_compensacion_periodo.periodo=mes;
 SELECT id INTO liquidacion FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=periodo AND l.id_colaborador=col
   AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA');
 IF p_vista='SEGUIMIENTO' AND periodo IS NOT NULL AND NOT (rol IN(2,5,6) AND liquidacion IS NOT NULL) THEN
   -- 73/74 y 75 son dependencias opcionales del cache privado mensual.
   -- Detectar 75 conserva instalaciones legacy; los filtros NO integran su clave.
   IF rol NOT IN(2,5,6) AND to_regprocedure('public.f_private_compensacion_seguimiento_consultar(bigint,bigint)') IS NOT NULL THEN
     EXECUTE 'SELECT public.f_private_compensacion_seguimiento_consultar($1,$2)' INTO simulacion USING periodo,col;
   ELSE
     simulacion:=public.f_private_compensacion_liquidacion_simular(periodo,col);
   END IF;
   lineas:=coalesce(simulacion->'detalles','[]');
 ELSIF (p_vista='LIQUIDADO' OR rol IN(2,5,6)) AND liquidacion IS NOT NULL THEN
   SELECT coalesce(jsonb_agg(jsonb_build_object('concepto_codigo',d.concepto_codigo_snapshot,
     'concepto_nombre',d.concepto_nombre_snapshot,'categoria',d.categoria_snapshot,'naturaleza',d.naturaleza_snapshot,
     'clave_origen',d.clave_origen,'id_evento',d.id_evento,'id_operacion',d.id_operacion,
     'tipo_origen',d.tipo_origen,'cantidad',d.cantidad,'importe',d.importe,
     'datos_origen',d.datos_origen_snapshot,'fecha',l.fecha_aprobacion,'estado',l.estado_liquidacion)),'[]')
   INTO lineas FROM public.tb_compensacion_liquidacion_detalle d
   JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion WHERE d.id_liquidacion=liquidacion;
 END IF;
 WITH confirmadas AS (
   SELECT ca.codigo, j->>'concepto_codigo' concepto_origen,
     coalesce(j->'datos_origen'->>'fecha_atribucion',j->'datos_origen'->>'fecha_efectiva',j->'datos_origen'->>'fecha_evento',
       CASE WHEN p_vista='SEGUIMIENTO' THEN ev.fecha_evento::text END) fecha_filtro,
     j->>'clave_origen' clave,
     coalesce(j->'datos_origen'->>'fecha_atribucion',j->'datos_origen'->>'fecha_efectiva',j->'datos_origen'->>'fecha_evento',ev.fecha_evento::text,j->>'fecha',mes::text) fecha,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN ca.concepto
       ELSE coalesce(nullif(ev.titulo,''),j->>'concepto_nombre',ca.concepto) END descripcion,
     coalesce(j->>'estado','PROVISIONAL') estado,coalesce((j->>'cantidad')::numeric,1) cantidad,
     (j->>'importe')::numeric importe,false pendiente,j->>'tipo_origen' origen,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'dni_cliente',j->'datos_origen'->>'documento') END documento,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'nombre_cliente',j->'datos_origen'->>'nombre') END cliente,
     CASE WHEN rol IN(2,5,6) OR (rol=3 AND (ca.tipo='DESCUENTO' OR ca.codigo IN('BONO_LIDERAZGO','COMISION_AUDITORIA_ACTIVA'))) THEN NULL
       ELSE coalesce(j->'datos_origen'->>'codigo_operacion',j->'datos_origen'->>'codigo',j->>'id_operacion') END operacion
   FROM jsonb_array_elements(lineas) j
   LEFT JOIN public.tb_compensacion_evento ev ON ev.id=nullif(j->>'id_evento','')::bigint
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=coalesce(nullif(j->'datos_origen'->>'id_penalidad_tipo','')::bigint,ev.id_penalidad_tipo)
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON
     CASE WHEN j->>'naturaleza'='DESCUENTO' AND pt.codigo IS NOT NULL THEN pt.codigo ELSE j->>'concepto_codigo' END=ANY(ca.fuentes)
   WHERE j->>'categoria'<>'SUELDO'
     AND NOT(rol=5 AND liquidacion IS NULL AND coalesce(ev.estado_evento='APROBADO',false) AND (
       (coalesce(ev.datos->>'flujo','')='FACTURACION_AUDITORIA_V1' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(ev.id))
       OR (EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo tipo WHERE tipo.id=ev.id_tipo_evento AND tipo.codigo='PROPUESTA_INNOVACION')
         AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id))))
 ), pendientes_evento AS (
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'EVENTO_PENDIENTE:'||ev.id clave,ev.fecha_evento::text fecha,
     CASE WHEN rol IN(2,3,5,6) THEN ca.concepto ELSE coalesce(nullif(ev.titulo,''),ca.concepto) END descripcion,ev.estado_evento::text estado,
     0::numeric cantidad,NULL::numeric importe,true pendiente,'EVENTO'::text origen,
     NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
   LEFT JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
   LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON
     (CASE WHEN pt.codigo IS NOT NULL AND ev.id_colaborador_responsable=col THEN pt.codigo ELSE co.codigo END)=ANY(ca.fuentes)
   WHERE p_vista='SEGUIMIENTO' AND ev.estado_evento='PENDIENTE'
     AND CASE WHEN pt.codigo IS NOT NULL THEN ev.id_colaborador_responsable=col ELSE ev.id_colaborador_beneficiario=col END
     AND coalesce(ev.periodo_imputacion,date_trunc('month',ev.fecha_evento AT TIME ZONE 'America/Lima')::date)=mes
     AND ev.datos->>'flujo' IS DISTINCT FROM 'TIKTOK_CLIENTE_NUEVO_7_DIAS'
 ), pendientes_facturacion AS (
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'FACTURACION_REVISION:'||ev.id clave,ev.fecha_evento::text fecha,
     ca.concepto descripcion,CASE WHEN te.codigo='PROPUESTA_INNOVACION' THEN 'EN_IMPLEMENTACION' ELSE 'EN_REVISION' END estado,
     0::numeric cantidad,NULL::numeric importe,true pendiente,'EVENTO'::text origen,NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
   JOIN public.tb_compensacion_concepto co ON co.id=te.id_concepto
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON co.codigo=ANY(ca.fuentes)
   WHERE rol IN(2,5,6) AND liquidacion IS NULL AND p_vista='SEGUIMIENTO' AND ev.estado_evento='APROBADO'
     AND ev.id_colaborador_beneficiario=col AND ev.periodo_imputacion=mes
     AND ((coalesce(ev.datos->>'flujo','')='FACTURACION_AUDITORIA_V1' AND NOT public.f_private_compensacion_facturacion_auditoria_vigente(ev.id))
       OR (te.codigo='PROPUESTA_INNOVACION' AND NOT public.f_private_compensacion_innovacion_comprobada(ev.id)) OR (rol=2 AND NOT public.f_private_compensacion_pagos_evento_vigente(ev.id)) OR (rol=6 AND NOT public.f_private_compensacion_marketing_evento_vigente(ev.id)))
 ), pendientes_auditoria AS (
   -- Un reporte puede descontar al responsable y premiar al reportante. Aqui
   -- solo se cuenta la expectativa propia del jefe, sin importe ni datos ajenos.
   SELECT ca.codigo,co.codigo concepto_origen,ev.fecha_evento::text fecha_filtro,'AUDITORIA_PENDIENTE:'||ev.id clave,ev.fecha_evento::text fecha,
     ca.concepto descripcion,ev.estado_evento::text estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'EVENTO'::text origen,NULL::text documento,NULL::text cliente,NULL::text operacion
   FROM public.tb_compensacion_evento ev
   JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento AND te.categoria IN('PENALIDAD','AUDITORIA_PAGO')
   JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=ev.id_penalidad_tipo
   JOIN public.tb_compensacion_concepto co ON co.id=pt.id_concepto_bono_reportante
   JOIN public.f_private_compensacion_mis_bonos_catalogo(rol) ca ON co.codigo=ANY(ca.fuentes)
   WHERE rol=3 AND ca.codigo='COMISION_AUDITORIA_ACTIVA' AND p_vista='SEGUIMIENTO'
     AND ev.estado_evento='PENDIENTE' AND ev.id_colaborador_beneficiario=col
     AND ev.id_colaborador_responsable IS DISTINCT FROM col AND pt.monto_bono_reportante>0
     AND coalesce(ev.periodo_imputacion,date_trunc('month',ev.fecha_evento AT TIME ZONE 'America/Lima')::date)=mes
 ), pendientes_tiktok AS (
   SELECT 'COMISION_TIKTOK_LIVE'::text codigo,'COMISION_TIKTOK_LIVE'::text concepto_origen,t->>'fecha_registro' fecha_filtro,'TIKTOK_PENDIENTE:'||(t->>'id') clave,t->>'fecha_registro' fecha,
     'Registro de cliente TikTok Live'::text descripcion,t->>'estado' estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'CLIENTE'::text origen,t->>'documento' documento,t->>'nombre' cliente,t->>'id_operacion' operacion
   FROM public.f_private_compensacion_tiktok_clientes(col) t WHERE p_vista='SEGUIMIENTO' AND rol IN(2,3,4,6)
     AND t->>'estado' IN('ESPERANDO_OPERACION','OPERACION_PENDIENTE')
     AND date_trunc('month',(t->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date=mes
 ), pendientes_cliente AS (
   SELECT 'COMISION_REGISTRO_EFECTIVIZACION'::text codigo,'COMISION_REGISTRO_EFECTIVIZACION'::text concepto_origen,c.fecha_registro::text fecha_filtro,'CLIENTE_PENDIENTE:'||c.id clave,c.fecha_registro::text fecha,
     'Registro de cliente nuevo'::text descripcion,'ESPERANDO_OPERACION'::text estado,0::numeric cantidad,NULL::numeric importe,
     true pendiente,'CLIENTE'::text origen,c.numero_documento::text documento,c.nombre::text cliente,NULL::text operacion
   FROM public.tb_cliente c WHERE p_vista='SEGUIMIENTO' AND c.id_usuario=usuario AND rol IN(2,3,4)
     AND date_trunc('month',c.fecha_registro AT TIME ZONE 'America/Lima')::date=mes AND now()<=c.fecha_registro+interval '168 hours'
     AND NOT EXISTS(
       -- Acotar por cliente antes de resolver el estado financiero. Sin esta
       -- barrera el plan puede evaluar el helper para operaciones de toda la tabla.
       WITH candidatas AS MATERIALIZED (
         SELECT op.id FROM public.tb_operacion_proceso op WHERE op.id_cliente=c.id
           AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)
       ), estados AS MATERIALIZED (
         SELECT public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id) estado FROM candidatas op
       )
       SELECT 1 FROM estados WHERE (estado->>'pagada')::boolean
         AND (estado->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours')
 ), todas AS(SELECT * FROM confirmadas UNION ALL SELECT * FROM pendientes_evento UNION ALL SELECT * FROM pendientes_facturacion UNION ALL SELECT * FROM pendientes_auditoria UNION ALL SELECT * FROM pendientes_tiktok UNION ALL SELECT * FROM pendientes_cliente)
 SELECT coalesce(jsonb_agg(to_jsonb(t) ORDER BY codigo,clave),'[]') INTO registros FROM todas t;
 -- Proyectar campos operativos, nunca devolver simulacion, datos_origen,
 -- miembros de liderazgo, tramos, sueldos ni snapshots completos al navegador.
 RETURN jsonb_build_object('registros',registros,'perfil_rol',rol,'periodo',mes,'vista',p_vista,'periodo_disponible',periodo IS NOT NULL,
   'liquidacion_disponible',liquidacion IS NOT NULL,
   'estado_liquidacion',(SELECT estado_liquidacion FROM public.tb_compensacion_liquidacion WHERE id=liquidacion),
   'cargo_actual',CASE WHEN rol=2 THEN public.f_private_compensacion_pagos_perfil(col) WHEN rol=6 THEN public.f_private_compensacion_marketing_perfil(col) END,
   'seguimiento_consolidado',rol IN(2,5,6) AND liquidacion IS NOT NULL AND p_vista='SEGUIMIENTO','advertencias',CASE WHEN rol IN(2,3,5,6) THEN
     (SELECT coalesce(jsonb_agg(jsonb_build_object('codigo',b->>'codigo','mensaje',
       CASE WHEN rol=6 AND b->>'codigo'='ASISTENCIA_INCOMPLETA' THEN 'Faltan jornadas de asistencia consolidadas para este periodo.' WHEN rol IN(2,5,6) THEN 'El motor tiene una observacion en el periodo propio.' ELSE b->>'mensaje' END)),'[]')
      FROM jsonb_array_elements(coalesce(simulacion->'bloqueos','[]')) b)
     ELSE coalesce(simulacion->'bloqueos','[]') END);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_incidencia_descargo(p_id bigint, p_comentario text, p_evidencia jsonb DEFAULT '[]'::jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_penalidad public.tb_compensacion_penalidad_tipo%ROWTYPE;
  v_id_actor bigint;
  v_id_colaborador_actor bigint;
  v_paso integer;
BEGIN
  IF NULLIF(TRIM(p_comentario), '') IS NULL THEN
    RAISE EXCEPTION 'El comentario del descargo es obligatorio';
  END IF;

  IF p_evidencia IS NULL OR jsonb_typeof(p_evidencia) <> 'array' THEN
    RAISE EXCEPTION 'La evidencia del descargo debe ser un arreglo JSON';
  END IF;

  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol IN(2,6) AND NOT coalesce(flag_super_admin,false)) THEN
    v_contexto:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
    IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=6) THEN
      PERFORM public.f_private_compensacion_marketing_perfil((v_contexto->>'id_colaborador')::bigint);
    ELSE PERFORM public.f_private_compensacion_pagos_perfil((v_contexto->>'id_colaborador')::bigint); END IF;
  ELSE v_contexto:=public.f_private_compensacion_contexto('INCIDENCIAS','REGISTRAR'); END IF;
  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;
  v_id_colaborador_actor := NULLIF(v_contexto ->> 'id_colaborador', '')::bigint;

  SELECT * INTO v_evento
  FROM public.tb_compensacion_evento
  WHERE id = p_id
  FOR UPDATE;

  IF v_evento.id IS NULL OR NOT EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_tipo t
    WHERE t.id = v_evento.id_tipo_evento
      AND t.categoria IN ('PENALIDAD', 'AUDITORIA_PAGO')
  ) THEN
    RAISE EXCEPTION 'La incidencia no existe';
  END IF;

  IF v_evento.estado_evento <> 'PENDIENTE' THEN
    RAISE EXCEPTION 'Solo se puede responder una incidencia pendiente';
  END IF;

  IF v_id_colaborador_actor IS DISTINCT FROM v_evento.id_colaborador_responsable THEN
    RAISE EXCEPTION 'Solo el colaborador responsable puede presentar su descargo';
  END IF;

  v_penalidad := public.f_private_compensacion_incidencia_penalidad_registrada(p_id);

  IF NOT v_penalidad.requiere_respuesta THEN
    RAISE EXCEPTION 'Este tipo de penalidad no requiere descargo';
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_evento_revision
    WHERE id_evento = p_id
      AND etapa = 'DESCARGO'
      AND numero_paso > COALESCE((
        SELECT MAX(enviado.numero_paso)
        FROM public.tb_compensacion_evento_revision enviado
        WHERE enviado.id_evento = p_id
          AND enviado.decision = 'ENVIADO'
      ), 0)
  ) THEN
    RAISE EXCEPTION 'La incidencia ya tiene un descargo para el envio vigente';
  END IF;

  SELECT COALESCE(MAX(numero_paso), 0) + 1 INTO v_paso
  FROM public.tb_compensacion_evento_revision WHERE id_evento = p_id;

  INSERT INTO public.tb_compensacion_evento_revision (
    id_evento, numero_paso, etapa, decision, comentario,
    id_usuario_revisor, datos_decision
  ) VALUES (
    p_id, v_paso, 'DESCARGO', 'OBSERVADO', TRIM(p_comentario),
    v_id_actor, jsonb_build_object(
      'tipo', 'DESCARGO_RESPONSABLE',
      'evidencia', p_evidencia,
      'id_colaborador_responsable', v_evento.id_colaborador_responsable
    )
  );

  RETURN jsonb_build_object(
    'id', p_id,
    'estado_evento', 'PENDIENTE',
    'mensaje', 'Descargo registrado para revision de la sede'
  );
END;
$function$;
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE p.proname IN('f_private_compensacion_marketing_publicacion','f_private_compensacion_marketing_revisor','f_private_compensacion_marketing_visible','f_private_compensacion_marketing_evento_vigente','f_private_compensacion_marketing_alerta_cubierta','f_private_compensacion_marketing_confirmar','f_private_compensacion_marketing_descuentos','f_private_compensacion_marketing_consolidado','f_post_compensacion_marketing_revision','f_private_compensacion_marketing_avisar','f_private_compensacion_marketing_validar','f_private_compensacion_marketing_descuento_incidente','f_post_tb_compensacion_incidencia_resolver','f_private_compensacion_jefatura_ruta_permitida','f_private_compensacion_evento_validar_alcance','f_post_tb_compensacion_evento_resolver','f_private_compensacion_marketing_captura_base','f_post_compensacion_marketing_captura','f_get_compensacion_marketing','f_private_compensacion_liquidacion_simular','f_private_compensacion_mis_bonos_datos','f_post_tb_compensacion_incidencia_descargo') ORDER BY n.nspname,p.proname;
