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
END; $function$
