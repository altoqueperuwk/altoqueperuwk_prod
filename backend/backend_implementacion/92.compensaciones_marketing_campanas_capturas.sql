-- Marketing bloque 2. Requiere SQL91; tarifas y permisos asignados se conservan.
-- Campana es el antecedente de atribucion; sus resultados usan el evento existente.
CREATE TABLE IF NOT EXISTS public.tb_compensacion_marketing_campana (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
 id_usuario bigint NOT NULL REFERENCES public.tb_usuario(id),
 clave uuid NOT NULL UNIQUE,
 nombre varchar(200) NOT NULL CHECK(length(btrim(nombre))>=3),
 descripcion text NOT NULL CHECK(length(btrim(descripcion)) BETWEEN 3 AND 2000),
 canal varchar(30) NOT NULL CHECK(canal IN('TIKTOK','INSTAGRAM','FACEBOOK','YOUTUBE','WHATSAPP','OTRO')),
 fecha_inicio date NOT NULL,
 evidencia text CHECK(evidencia IS NULL OR (length(evidencia)<=2000 AND evidencia ~ '^https://[^[:space:]]+$')),
 fecha_registro timestamptz NOT NULL DEFAULT clock_timestamp()
);
ALTER TABLE public.tb_compensacion_marketing_campana ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.tb_compensacion_marketing_campana FROM PUBLIC,anon,authenticated;
DO $$ BEGIN EXECUTE format('REVOKE ALL ON SEQUENCE %s FROM PUBLIC,anon,authenticated',pg_get_serial_sequence('public.tb_compensacion_marketing_campana','id')); END $$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_operacion(p_id bigint,p_dni text)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
 SELECT jsonb_build_object('id',o.id,'dni',o.dni_cliente,'cliente',c.nombre,'id_cliente',c.id,'codigo',o.codigo_operacion_deposito_cliente,
  'servicio',o.tipo_servicio,'monto',o.monto_deposito_cliente,'estado',d->>'estado','pagada',d->>'pagada','fecha_pago',d->>'fecha_pago')
 FROM public.tb_operacion_proceso o JOIN public.tb_cliente c ON c.id=o.id_cliente
 CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) d
 WHERE o.id=p_id AND c.numero_documento=p_dni AND o.dni_cliente=p_dni AND d->>'es_final'='true'
 AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=o.id);
$$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_operacion(bigint,text) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_marketing_operaciones(p_dni text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN
 PERFORM public.f_private_compensacion_contexto('BONO:RECUPERACION_CLIENTE','CONSULTAR');
 IF p_dni IS NULL OR p_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de ocho digitos'; END IF;
 RETURN jsonb_build_object('items',coalesce((SELECT jsonb_agg(d ORDER BY (d->>'fecha_pago')::timestamptz DESC,(d->>'id')::bigint DESC)
 FROM (SELECT d FROM public.tb_operacion_proceso o JOIN public.tb_cliente c ON c.id=o.id_cliente AND c.numero_documento=p_dni
 CROSS JOIN LATERAL public.f_private_compensacion_marketing_operacion(o.id,p_dni) d WHERE d->>'pagada'='true'
 ORDER BY (d->>'fecha_pago')::timestamptz DESC,o.id DESC LIMIT 50) s),'[]'));
END; $$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_marketing_operaciones(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_marketing_operaciones(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_marketing_campana(p_valores jsonb,p_clave uuid)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; r public.tb_compensacion_marketing_campana%ROWTYPE; datos jsonb;
BEGIN
 BEGIN ctx:=public.f_private_compensacion_contexto('BONO:VIDEO_VIRAL','REGISTRAR');
 EXCEPTION WHEN raise_exception THEN ctx:=public.f_private_compensacion_contexto('BONO:RECUPERACION_CLIENTE','REGISTRAR'); END;
 IF coalesce((ctx->>'es_super_admin')::boolean,false) OR (ctx->>'id_colaborador') IS NULL THEN RAISE EXCEPTION 'Registra desde tu perfil de Marketing'; END IF;
 IF p_clave IS NULL OR jsonb_typeof(p_valores) IS DISTINCT FROM 'object' OR length(p_valores::text)>8000
 OR coalesce(length(btrim(p_valores->>'nombre')),0) NOT BETWEEN 3 AND 200
 OR coalesce(length(btrim(p_valores->>'descripcion')),0) NOT BETWEEN 3 AND 2000
 OR coalesce(p_valores->>'canal','') NOT IN('TIKTOK','INSTAGRAM','FACEBOOK','YOUTUBE','WHATSAPP','OTRO')
 OR coalesce(p_valores->>'fecha_inicio','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN RAISE EXCEPTION 'Completa nombre, descripcion, canal y fecha de inicio'; END IF;
 IF nullif(btrim(p_valores->>'evidencia'),'') IS NOT NULL AND (length(p_valores->>'evidencia')>2000 OR p_valores->>'evidencia' !~ '^https://[^[:space:]]+$') THEN RAISE EXCEPTION 'Evidencia HTTPS invalida'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('MKT_CAMPANA:'||p_clave,0));
 SELECT * INTO r FROM public.tb_compensacion_marketing_campana WHERE clave=p_clave;
 datos:=jsonb_build_object('nombre',btrim(p_valores->>'nombre'),'descripcion',btrim(p_valores->>'descripcion'),'canal',p_valores->>'canal',
 'fecha_inicio',(p_valores->>'fecha_inicio')::date,'evidencia',nullif(btrim(p_valores->>'evidencia'),''));
 IF r.id IS NOT NULL THEN
  IF r.id_usuario<>(ctx->>'id_usuario')::bigint OR (to_jsonb(r)-ARRAY['id','id_usuario','id_colaborador','clave','fecha_registro']) IS DISTINCT FROM datos THEN RAISE EXCEPTION 'La clave pertenece a otra campana'; END IF;
 ELSE
  INSERT INTO public.tb_compensacion_marketing_campana(id_colaborador,id_usuario,clave,nombre,descripcion,canal,fecha_inicio,evidencia)
  VALUES((ctx->>'id_colaborador')::bigint,(ctx->>'id_usuario')::bigint,p_clave,datos->>'nombre',datos->>'descripcion',datos->>'canal',(datos->>'fecha_inicio')::date,datos->>'evidencia') RETURNING * INTO r;
 END IF;
 RETURN jsonb_build_object('id',r.id,'nombre',r.nombre,'fecha_inicio',r.fecha_inicio,'fecha_registro',r.fecha_registro);
END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_marketing_campana(jsonb,uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_marketing_campana(jsonb,uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_validar(p_evento bigint)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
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
END; $$;
REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_validar(bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_marketing_captura(p_tipo text,p_valores jsonb,p_clave uuid,p_enviar boolean DEFAULT true,p_id bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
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
  hecho:='VIDEO:'||regexp_replace(split_part(p_valores->>'publicacion','#',1),'([?&])(utm_[^=]+|fbclid)=[^&]*','','g');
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
  hecho:='ALERTA:'||responsable||':'||(p_valores->>'motivo_tipo')||':'||lower(btrim(p_valores->>'conversacion'))||':'||(p_valores->>'fecha');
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
END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_marketing_captura(text,jsonb,uuid,boolean,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_marketing_captura(text,jsonb,uuid,boolean,bigint) TO authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_marketing(p_tipo text,p_mes date,p_buscar text DEFAULT '',p_estado text DEFAULT '',p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; admin boolean; actor bigint; col bigint; resultado jsonb;
BEGIN
 IF p_tipo IS NULL OR p_tipo NOT IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') OR p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
 OR coalesce(p_estado,'') NOT IN('','BORRADOR','PENDIENTE','APROBADO','RECHAZADO','ANULADO','LIQUIDADO') THEN RAISE EXCEPTION 'Consulta invalida'; END IF;
 ctx:=public.f_private_compensacion_contexto('BONO:'||p_tipo,'CONSULTAR');admin:=coalesce((ctx->>'es_super_admin')::boolean,false);actor:=(ctx->>'id_usuario')::bigint;col:=(ctx->>'id_colaborador')::bigint;
 WITH casos AS MATERIALIZED(SELECT e.* FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo=p_tipo
 WHERE (admin OR e.id_colaborador_beneficiario=col) AND e.datos->>'flujo'='MARKETING_CAPTURA_V1' AND e.periodo_imputacion=date_trunc('month',p_mes)::date),
 filtrados AS(SELECT e.* FROM casos e WHERE (coalesce(p_estado,'')='' OR e.estado_evento=p_estado) AND (coalesce(btrim(p_buscar),'')='' OR strpos(lower(e.titulo||' '||coalesce(e.descripcion,'')||' '||coalesce(e.datos#>>'{captura,dni}','')),lower(btrim(p_buscar)))>0)),
 pagina AS(SELECT * FROM filtrados ORDER BY fecha_evento DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('es_admin',admin,'id_colaborador',col,'total',(SELECT count(*) FROM filtrados),'total_paginas',(SELECT greatest(1,ceil(count(*)::numeric/p_tamano)) FROM filtrados),
 'items',coalesce((SELECT jsonb_agg(jsonb_build_object('id',e.id,'fecha',e.fecha_evento,'titulo',e.titulo,'descripcion',e.descripcion,'estado',e.estado_evento,'importe',e.importe_aprobado,
 'captura',e.datos->'captura','evidencia',e.evidencia->0->>'url','usuario',c.nombre_completo,'responsable',r.nombre_completo,
 'puede_editar',NOT admin AND e.id_usuario_registra=actor AND e.estado_evento='BORRADOR','puede_revisar',admin AND e.id_usuario_registra<>actor AND e.estado_evento='PENDIENTE',
 'resultado',(SELECT comentario FROM public.tb_compensacion_evento_revision WHERE id_evento=e.id AND decision IN('APROBADO','RECHAZADO') ORDER BY numero_paso DESC LIMIT 1)) ORDER BY e.fecha_evento DESC,e.id DESC)
 FROM pagina e LEFT JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario LEFT JOIN public.tb_compensacion_colaborador r ON r.id=e.id_colaborador_responsable),'[]'),
 'campanas',coalesce((SELECT jsonb_agg(jsonb_build_object('id',id,'nombre',nombre,'fecha_inicio',fecha_inicio,'fecha_registro',fecha_registro) ORDER BY id DESC) FROM public.tb_compensacion_marketing_campana WHERE admin OR id_colaborador=col),'[]'),
 'responsables',CASE WHEN p_tipo='ALERTA_TEMPRANA' THEN coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo,'sede',s.nombre) ORDER BY c.nombre_completo)
 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_sucursal s ON s.id=u.id_sucursal WHERE c.id<>col),'[]') ELSE '[]'::jsonb END,
 'kpis',jsonb_build_object('pendientes',(SELECT count(*) FROM casos WHERE estado_evento='PENDIENTE'),'aprobados',(SELECT count(*) FROM casos WHERE estado_evento IN('APROBADO','LIQUIDADO')),'rechazados',(SELECT count(*) FROM casos WHERE estado_evento='RECHAZADO')))
 INTO resultado;
 RETURN resultado;
END; $$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_marketing(text,date,text,text,integer,integer) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_marketing(text,date,text,text,integer,integer) TO authenticated;


CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_ruta_permitida(p_ruta text)
 RETURNS boolean
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO 'pg_catalog'
AS $function$
 SELECT CASE WHEN p_ruta IS NULL THEN false
 WHEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1) IN('/sistema','/reportes','/dashboard')
   OR p_ruta LIKE '/sistema/%' OR p_ruta LIKE '/reportes/%' THEN false
 WHEN p_ruta='/compensaciones' OR p_ruta LIKE '/compensaciones/%' THEN split_part(split_part(rtrim(p_ruta,'/'),'?',1),'#',1)
   IN('/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos','/compensaciones/referidos','/compensaciones/otros-bonos/tiktok_live','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/video_viral','/compensaciones/otros-bonos/recuperacion_cliente','/compensaciones/otros-bonos/alerta_temprana')
 ELSE true END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_contexto(p_recurso character varying, p_accion character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_actor public.tb_usuario%ROWTYPE;
  v_id_colaborador bigint;
  v_es_super_admin boolean := false;
  v_permitido boolean := false;
  v_ruta text;
  v_jefe boolean;
  v_alias_atc boolean := false;
  v_capacidades jsonb;
  v_es_evidencia boolean;
  v_recurso character varying := UPPER(TRIM(COALESCE(p_recurso, '')));
  v_accion character varying := UPPER(TRIM(COALESCE(p_accion, '')));
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Se requiere una sesion autenticada';
  END IF;

  SELECT u.*
  INTO v_actor
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id = u.id_estado
  WHERE u.auth_user_id = auth.uid()
    AND UPPER(e.nombre) = 'ACTIVO'
  LIMIT 1;

  IF v_actor.id IS NULL THEN
    RAISE EXCEPTION 'El usuario autenticado no tiene un perfil operativo activo';
  END IF;

  SELECT c.id
  INTO v_id_colaborador
  FROM public.tb_compensacion_colaborador c
  JOIN public.tb_estado e ON e.id = c.id_estado
  WHERE c.id_usuario = v_actor.id
    AND UPPER(e.nombre) = 'ACTIVO'
  LIMIT 1;

  -- Mantener la misma semantica administrativa del sistema actual:
  -- el rol Administrador (id_rol = 1) tambien tiene alcance global aunque
  -- su flag_super_admin no haya sido marcado de forma individual.
  v_es_super_admin := COALESCE(v_actor.flag_super_admin, false)
    OR v_actor.id_rol = 1;
  v_es_evidencia := v_recurso IN ('EVIDENCIAS','CATALOGO_EVIDENCIAS','LLAMADAS','REFERIDOS','CALIFICACIONES','TARJETAS','AUDITORIA')
    OR (v_recurso LIKE 'BONO:%' AND EXISTS (
      SELECT 1 FROM public.tb_compensacion_evento_tipo t
      JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE t.categoria='OTRO' AND t.codigo=substring(v_recurso FROM 6) AND t.codigo<>'META_AREA'));
  IF (v_recurso NOT IN('RESUMEN','MIS_BONOS','COLABORADORES','ASISTENCIA','INCIDENCIAS','LIQUIDACIONES','CIERRES','CONFIGURACION','REPORTES') AND NOT v_es_evidencia)
    OR v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR','REVISAR','APROBAR','PAGAR','CERRAR','CONFIGURAR') THEN
    RAISE EXCEPTION 'Recurso o acción de compensaciones inválido';
  END IF;
  IF NOT v_es_super_admin AND v_actor.id_rol=3 AND v_actor.id_sucursal IS NULL THEN
    RAISE EXCEPTION 'El jefe de sede debe tener una sede asignada';
  END IF;

  IF v_es_super_admin THEN
    RETURN jsonb_build_object(
      'id_usuario', v_actor.id,
      'id_sucursal_usuario', v_actor.id_sucursal,
      'id_colaborador', v_id_colaborador,
      'es_super_admin', true,
      'recurso', v_recurso,
      'accion', v_accion,
      'alcance', 'GLOBAL',
      'id_sucursal_alcance', NULL,
      'puede_consultar',true,'puede_registrar',true,'puede_editar',true,
      'puede_revisar',true,'puede_aprobar',true,'puede_pagar',true,'puede_cerrar',true,'puede_configurar',true
    );
  END IF;

  IF v_actor.id_rol=6 THEN
    PERFORM public.f_private_compensacion_marketing_perfil(v_id_colaborador);
    IF v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA','CATALOGO_EVIDENCIAS','REFERIDOS','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:VIDEO_VIRAL','BONO:RECUPERACION_CLIENTE','BONO:ALERTA_TEMPRANA') OR v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR') THEN
      RAISE EXCEPTION 'Marketing: capturas propias con revision independiente';
    END IF;
  END IF;
  IF v_actor.id_rol=2 THEN
    PERFORM public.f_private_compensacion_pagos_perfil(v_id_colaborador);
    IF v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA','CATALOGO_EVIDENCIAS','REFERIDOS','CALIFICACIONES','AUDITORIA',
      'BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:REPORTE_ABANDONO') OR
      v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR') THEN
      RAISE EXCEPTION 'Pagos: captura y consulta propias, sin gestion administrativa';
    END IF;
  END IF;
  IF v_recurso='LIQUIDACIONES' THEN RAISE EXCEPTION 'Liquidaciones es exclusiva de administracion'; END IF;
  IF v_actor.id_rol=3 AND v_recurso IN('CIERRES','CONFIGURACION','REPORTES') THEN
    RAISE EXCEPTION 'La administracion de planillas, cierres y configuracion no corresponde a Jefatura';
  END IF;
  v_ruta := CASE v_recurso
    WHEN 'RESUMEN' THEN '/compensaciones/resumen'
    WHEN 'MIS_BONOS' THEN '/compensaciones/mis-bonos-descuentos'
    WHEN 'COLABORADORES' THEN '/compensaciones/colaboradores'
    WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia'
    WHEN 'EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'CATALOGO_EVIDENCIAS' THEN '/compensaciones/evidencias'
    WHEN 'LLAMADAS' THEN '/compensaciones/llamadas'
    WHEN 'REFERIDOS' THEN '/compensaciones/referidos'
    WHEN 'CALIFICACIONES' THEN '/compensaciones/calificaciones'
    WHEN 'TARJETAS' THEN '/compensaciones/tarjetas-erroneas'
    WHEN 'INCIDENCIAS' THEN '/compensaciones/incidencias'
    WHEN 'AUDITORIA' THEN '/compensaciones/auditoria-activa'
    WHEN 'LIQUIDACIONES' THEN '/compensaciones/liquidaciones'
    WHEN 'CIERRES' THEN '/compensaciones/cierres'
    WHEN 'CONFIGURACION' THEN '/compensaciones/configuracion'
    WHEN 'REPORTES' THEN '/compensaciones/reportes'
    ELSE CASE WHEN v_recurso LIKE 'BONO:%' THEN '/compensaciones/otros-bonos/'||lower(substring(v_recurso FROM 6)) END END;
  IF v_actor.id_rol IN(2,6) AND v_recurso='MIS_BONOS' THEN v_ruta:='/compensaciones/resumen'; END IF;
  IF v_ruta IS NULL THEN RAISE EXCEPTION 'Recurso de compensaciones inválido: %',v_recurso; END IF;
  -- Alias internos de lectura: la antigua asignacion nunca es autoridad.
  -- Colaboradores y EVIDENCIAS NO son aliases: siguen denegados a ATC.
  IF v_actor.id_rol=4 THEN
    IF v_id_colaborador IS NULL OR NOT EXISTS (
      SELECT 1 FROM public.tb_compensacion_colaborador c
      JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
      JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
      JOIN public.tb_estado ec ON ec.id=ca.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      WHERE c.id=v_id_colaborador AND c.fecha_ingreso<=(now() AT TIME ZONE 'America/Lima')::date
        AND (c.fecha_cese IS NULL OR c.fecha_cese>=(now() AT TIME ZONE 'America/Lima')::date)
        AND a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=(now() AT TIME ZONE 'America/Lima')::date)
    ) THEN RAISE EXCEPTION 'ATC requiere colaborador y asignacion vigentes'; END IF;
    v_alias_atc := v_recurso IN ('MIS_BONOS','BONO:BONO_PUNTUALIDAD',
      'BONO:LIDERAZGO_SUBORDINADO','BONO:COLABORADOR_MES_ATENCIONES');
    IF v_alias_atc THEN
      IF v_accion<>'CONSULTAR' THEN RAISE EXCEPTION 'Alias ATC exclusivo de lectura propia'; END IF;
      v_ruta := '/compensaciones/resumen';
    END IF;
    -- La URL legacy LIVE es alias; el recurso conserva captura/edicion propias
    -- con evidencia en Todos los Registros y permiso canonico para toda accion.
    -- ATC_LIVE_OPCION_80: conserva la ruta exacta BONO:TIKTOK_LIVE.
  END IF;
  IF v_actor.id_rol=3 AND NOT public.f_private_compensacion_jefatura_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Jefatura';
  END IF;
  IF v_actor.id_rol=5 AND NOT public.f_private_compensacion_facturacion_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La opcion no corresponde a las responsabilidades de Facturacion';
  END IF;
  -- El catálogo es una dependencia de las capturas específicas, no una entrada
  -- a Todos los Registros. Resolverlo desde una ruta vigente realmente asignada.
  IF v_actor.id_rol IN(2,4,6) AND v_recurso='CATALOGO_EVIDENCIAS' AND v_accion='CONSULTAR' THEN
    SELECT pm.ruta INTO v_ruta FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND CASE WHEN v_actor.id_rol=6 THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text) WHEN v_actor.id_rol=2 THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)
        ELSE public.f_private_compensacion_atc_ruta_permitida(pm.ruta::text) END
      AND (pm.ruta IN('/compensaciones/auditoria-activa','/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/tarjetas-erroneas')
        OR pm.ruta LIKE '/compensaciones/otros-bonos/%')
    ORDER BY pm.id LIMIT 1;
    IF v_ruta IS NULL THEN RAISE EXCEPTION 'No tiene acceso a los catalogos de capturas ATC'; END IF;
  END IF;
  IF v_actor.id_rol=4 AND NOT public.f_private_compensacion_atc_ruta_permitida(v_ruta) THEN
    RAISE EXCEPTION 'La ruta de Compensaciones no corresponde al perfil Atencion al Cliente';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.tb_permiso_usuario pu
    JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
    JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
    JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
    WHERE pu.id_usuario=v_actor.id AND (pm.ruta=v_ruta OR (
      v_recurso='CATALOGO_EVIDENCIAS' AND (
        pm.ruta IN('/compensaciones/llamadas','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/tarjetas-erroneas')
        OR pm.ruta LIKE '/compensaciones/otros-bonos/%')))
  ) THEN RAISE EXCEPTION 'No tiene acceso a la opción de Sistema: %',v_ruta; END IF;

  -- Sistema controla la entrada al módulo; el perfil controla acciones y alcance.
  -- No se requiere una segunda fila en tb_compensacion_acceso.
  v_jefe := coalesce(v_actor.id_rol=3,false);
  v_capacidades := jsonb_build_object(
    'puede_consultar',true,
    'puede_registrar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS'),
    'puede_editar',v_es_evidencia OR v_recurso IN('ASISTENCIA','INCIDENCIAS'),
    'puede_revisar',v_jefe AND (v_es_evidencia OR v_recurso='INCIDENCIAS'),
    'puede_aprobar',v_jefe AND (v_es_evidencia OR v_recurso IN('INCIDENCIAS','ASISTENCIA')),
    'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  IF v_actor.id_rol=4 THEN
    -- Consulta no equivale a registro: premios automaticos, calificaciones y bandeja conjunta son solo lectura.
    v_capacidades := v_capacidades || jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','LLAMADAS','REFERIDOS','TARJETAS','BONO:PROPUESTA_INNOVACION','BONO:TIKTOK_LIVE'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false
    );
  END IF;
  IF v_alias_atc THEN
    v_capacidades := jsonb_build_object('puede_consultar',true,'puede_registrar',false,
      'puede_editar',false,'puede_revisar',false,'puede_aprobar',false,
      'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  IF v_actor.id_rol=5 THEN
    v_capacidades:=v_capacidades||jsonb_build_object(
      'puede_registrar',v_recurso IN('ASISTENCIA','INCIDENCIAS','REFERIDOS','AUDITORIA','BONO:PROPUESTA_INNOVACION'),
      'puede_editar',v_recurso IN('ASISTENCIA','INCIDENCIAS','REFERIDOS','AUDITORIA','BONO:PROPUESTA_INNOVACION'),
      'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  IF v_actor.id_rol=2 THEN
    v_capacidades:=jsonb_build_object('puede_consultar',true,
      'puede_registrar',v_recurso IN('ASISTENCIA','REFERIDOS','AUDITORIA','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:REPORTE_ABANDONO'),
      'puede_editar',v_recurso IN('REFERIDOS','BONO:PROPUESTA_INNOVACION'),'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  IF v_actor.id_rol=6 THEN
    v_capacidades:=jsonb_build_object('puede_consultar',true,'puede_registrar',v_recurso IN('ASISTENCIA','REFERIDOS','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:VIDEO_VIRAL','BONO:RECUPERACION_CLIENTE','BONO:ALERTA_TEMPRANA'),
      'puede_editar',v_recurso IN('REFERIDOS','BONO:PROPUESTA_INNOVACION','BONO:VIDEO_VIRAL','BONO:RECUPERACION_CLIENTE','BONO:ALERTA_TEMPRANA'),'puede_revisar',false,'puede_aprobar',false,'puede_pagar',false,'puede_cerrar',false,'puede_configurar',false);
  END IF;
  v_permitido := coalesce((v_capacidades->>('puede_'||lower(v_accion)))::boolean,false);

  IF NOT COALESCE(v_permitido, false) THEN
    RAISE EXCEPTION
      'No tiene permiso para la accion % en el recurso %',
      v_accion,
      v_recurso;
  END IF;

  RETURN jsonb_build_object(
    'id_usuario', v_actor.id,
    'id_sucursal_usuario', v_actor.id_sucursal,
    'id_colaborador', v_id_colaborador,
    'es_super_admin', false,
    'recurso', v_recurso,
    'accion', v_accion,
    'alcance', CASE WHEN v_jefe AND v_recurso<>'MIS_BONOS' THEN 'SEDE' ELSE 'PROPIO' END,
    'id_sucursal_alcance', CASE WHEN v_jefe AND v_recurso<>'MIS_BONOS' THEN v_actor.id_sucursal END
  ) || v_capacidades;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_evento_contexto(p_id_tipo bigint, p_accion character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_tipo public.tb_compensacion_evento_tipo%ROWTYPE; v_recurso varchar;
BEGIN
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id=p_id_tipo;
  IF v_tipo.id IS NULL THEN RAISE EXCEPTION 'El tipo de evento no existe'; END IF;
  IF v_tipo.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA') AND p_accion<>'CONSULTAR' THEN
    RAISE EXCEPTION 'Los reportes de Facturacion se gestionan exclusivamente en su auditoria especializada';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false))
    AND v_tipo.codigo NOT IN('BONO_PUNTUALIDAD','PROPUESTA_INNOVACION','SEGURIDAD_TARJETA','META_SEDE_SAFETYPAY',
      'REGISTRO_PRESENCIAL','LIDERAZGO_SUBORDINADO','CALIFICACION_PRESENCIAL','REFERIDO','LLAMADA_CONTACTO','TIKTOK_LIVE','AUDITORIA_ACTIVA') THEN
    RAISE EXCEPTION 'El concepto no corresponde a las responsabilidades de Jefatura';
  END IF;
  IF v_tipo.codigo='LIDERAZGO_SUBORDINADO' AND p_accion<>'CONSULTAR' THEN
    RAISE EXCEPTION 'El bono de liderazgo es automatico; configura el equipo y consulta el mes anterior';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=5 AND NOT coalesce(u.flag_super_admin,false))
    AND v_tipo.codigo NOT IN('BONO_PUNTUALIDAD','PROPUESTA_INNOVACION','REFERIDO','DETECCION_ERROR_PAGO','OPERACION_EXTRA') THEN
    RAISE EXCEPTION 'El concepto no corresponde al perfil de Facturacion';
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario u WHERE u.auth_user_id=auth.uid() AND u.id_rol=2 AND NOT coalesce(u.flag_super_admin,false)) THEN
    IF v_tipo.codigo NOT IN('PROPUESTA_INNOVACION','REFERIDO','REGISTRO_PRESENCIAL','CALIFICACION_PRESENCIAL','TIKTOK_LIVE','REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') THEN
      RAISE EXCEPTION 'El concepto no corresponde al perfil de Pagos'; END IF;
    IF v_tipo.codigo IN('REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') AND p_accion<>'CONSULTAR' THEN
      RAISE EXCEPTION 'Las detecciones requieren la captura operativa especializada'; END IF;
  END IF;
  IF v_tipo.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') AND upper(p_accion) IN('REGISTRAR','EDITAR') THEN
    RAISE EXCEPTION 'Utiliza la captura especializada de Marketing'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=6 AND NOT coalesce(flag_super_admin,false)) AND v_tipo.codigo NOT IN('PROPUESTA_INNOVACION','TIKTOK_LIVE','REFERIDO','VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') THEN
    RAISE EXCEPTION 'El concepto no corresponde a Marketing'; END IF;
  -- La bandeja conjunta permite abrir el detalle; sus permisos no habilitan escritura.
  IF p_accion='CONSULTAR' THEN
    BEGIN
      RETURN public.f_private_compensacion_contexto('EVIDENCIAS','CONSULTAR');
    EXCEPTION WHEN raise_exception THEN
      NULL;
    END;
  END IF;
  IF v_tipo.categoria='LLAMADA' THEN
    RETURN public.f_private_compensacion_llamada_contexto(p_accion::text);
  END IF;
  v_recurso:=CASE v_tipo.categoria
    WHEN 'LLAMADA' THEN 'LLAMADAS' WHEN 'REFERIDO' THEN 'REFERIDOS'
    WHEN 'CALIFICACION' THEN 'CALIFICACIONES' WHEN 'TARJETA_TERCERO' THEN 'TARJETAS'
    WHEN 'AUDITORIA_PAGO' THEN CASE WHEN v_tipo.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL') THEN 'AUDITORIA' ELSE 'INCIDENCIAS' END
    WHEN 'OTRO' THEN 'BONO:'||v_tipo.codigo ELSE 'EVIDENCIAS' END;
  RETURN public.f_private_compensacion_contexto(v_recurso,p_accion);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_evento_tipo(p_id bigint DEFAULT NULL::bigint, p_categoria character varying DEFAULT NULL::character varying, p_busqueda character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
BEGIN
  BEGIN
    v_contexto := public.f_private_compensacion_contexto(
      'CATALOGO_EVIDENCIAS',
      'CONSULTAR'
    );
  EXCEPTION
    WHEN raise_exception THEN
      v_contexto := public.f_private_compensacion_contexto(
        'CONFIGURACION',
        'CONSULTAR'
      );
  END;

  RETURN QUERY
  SELECT jsonb_build_object(
    'id', t.id,
    'codigo', t.codigo,
    'nombre', t.nombre,
    'categoria', t.categoria,
    'id_concepto', t.id_concepto,
    'concepto_codigo', c.codigo,
    'concepto_nombre', c.nombre,
    'requiere_beneficiario', t.requiere_beneficiario,
    'requiere_responsable', t.requiere_responsable,
    'requiere_cliente', t.requiere_cliente,
    'requiere_operacion', t.requiere_operacion,
    'configuracion', t.configuracion,
    'id_estado', t.id_estado,
    'estado_nombre', es.nombre,
    'fecha_registro', t.fecha_registro,
    'fecha_actualizacion', t.fecha_actualizacion
  )
  FROM public.tb_compensacion_evento_tipo t
  LEFT JOIN public.tb_compensacion_concepto c ON c.id = t.id_concepto
  JOIN public.tb_estado es ON es.id = t.id_estado
  WHERE (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=2)
    OR t.codigo IN('PROPUESTA_INNOVACION','REFERIDO','REGISTRO_PRESENCIAL','CALIFICACION_PRESENCIAL','TIKTOK_LIVE','REPORTE_ABANDONO','DETECCION_ERROR_MANUAL'))
    AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=6)
      OR t.codigo IN('PROPUESTA_INNOVACION','TIKTOK_LIVE','REFERIDO','VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA'))
    AND (p_id IS NULL OR t.id = p_id)
    AND (p_id_estado IS NULL OR t.id_estado = p_id_estado)
    AND (p_categoria IS NULL OR t.categoria = UPPER(TRIM(p_categoria)))
    AND (
      p_busqueda IS NULL
      OR t.codigo ILIKE '%' || TRIM(p_busqueda) || '%'
      OR t.nombre ILIKE '%' || TRIM(p_busqueda) || '%'
    )
  ORDER BY t.categoria, t.nombre, t.id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_atc_innovacion_registrar(p_fecha date, p_titulo text, p_descripcion text, p_clave uuid, p_enviar boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; actor bigint; colaborador bigint; tipo bigint; clave text;
  evento public.tb_compensacion_evento%ROWTYPE; resultado jsonb; fecha timestamptz;
BEGIN
  ctx:=public.f_private_compensacion_contexto('BONO:PROPUESTA_INNOVACION','REGISTRAR');
  actor:=(ctx->>'id_usuario')::bigint; colaborador:=(ctx->>'id_colaborador')::bigint;
  IF colaborador IS NULL OR coalesce((ctx->>'es_super_admin')::boolean,false)
    OR NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol IN(2,3,4,5,6) AND auth_user_id=auth.uid()) THEN
    RAISE EXCEPTION 'Esta captura corresponde al colaborador ATC, Jefatura o Facturacion autenticado';
  END IF;
  IF p_clave IS NULL OR p_enviar IS NULL THEN RAISE EXCEPTION 'Falta la clave de registro o la acción'; END IF;
  IF p_fecha IS NULL OR p_fecha>(now() AT TIME ZONE 'America/Lima')::date THEN
    RAISE EXCEPTION 'Ingresa una fecha válida, no futura'; END IF;
  IF coalesce(length(btrim(p_titulo)),0) NOT BETWEEN 1 AND 250
    OR coalesce(length(btrim(p_descripcion)),0) NOT BETWEEN 1 AND 2000 THEN
    RAISE EXCEPTION 'Título (hasta 250) y descripción (hasta 2000) son obligatorios'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=3)
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE a.id_colaborador=colaborador AND a.fecha_inicio<=p_fecha AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_fecha)) THEN
    RAISE EXCEPTION 'No tienes asignación de Jefatura para la fecha de la propuesta'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=5) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='FACTURACION'
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    WHERE a.id_colaborador=colaborador AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
      AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
    RAISE EXCEPTION 'Requiere cargo FACTURACION vigente en la fecha de la propuesta y al registrar'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=2) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    WHERE a.id_colaborador=colaborador AND ca.codigo IN('JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS')
    AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
    RAISE EXCEPTION 'Requiere cargo de Pagos vigente en la fecha de la propuesta'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=6) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='DISENO_MARKETING'
    JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO' WHERE a.id_colaborador=colaborador AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
    RAISE EXCEPTION 'Requiere cargo de Marketing para la fecha'; END IF;
  SELECT t.id INTO STRICT tipo FROM public.tb_compensacion_evento_tipo t
    JOIN public.tb_estado e ON e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO'
    WHERE t.codigo='PROPUESTA_INNOVACION';
  clave:='INNOVACION_ATC:'||actor||':'||p_clave;
  PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
  SELECT * INTO evento FROM public.tb_compensacion_evento
    WHERE fuente='MANUAL' AND clave_origen=clave FOR UPDATE;
  IF FOUND THEN
    IF evento.id_usuario_registra IS DISTINCT FROM actor OR evento.id_colaborador_beneficiario IS DISTINCT FROM colaborador
      OR evento.id_tipo_evento IS DISTINCT FROM tipo OR evento.titulo IS DISTINCT FROM btrim(p_titulo)
      OR evento.descripcion IS DISTINCT FROM btrim(p_descripcion)
      OR (evento.fecha_evento AT TIME ZONE 'America/Lima')::date IS DISTINCT FROM p_fecha THEN
      RAISE EXCEPTION 'La clave de registro corresponde a otra propuesta'; END IF;
    IF evento.estado_evento NOT IN('BORRADOR','PENDIENTE') THEN
      RAISE EXCEPTION 'La propuesta ya fue resuelta; actualiza el listado'; END IF;
  ELSE
    fecha:=(p_fecha+(clock_timestamp() AT TIME ZONE 'America/Lima')::time) AT TIME ZONE 'America/Lima';
    resultado:=public.f_post_tb_compensacion_evento(
      p_id_tipo_evento=>tipo,p_fecha_evento=>fecha,p_id_colaborador_beneficiario=>colaborador,
      p_clave_origen=>clave::varchar,p_titulo=>btrim(p_titulo)::varchar,p_descripcion=>btrim(p_descripcion));
    SELECT * INTO STRICT evento FROM public.tb_compensacion_evento WHERE id=(resultado->>'id')::bigint;
  END IF;
  IF p_enviar AND evento.estado_evento='BORRADOR' THEN
    PERFORM public.f_post_tb_compensacion_evento_enviar(evento.id);
    SELECT * INTO STRICT evento FROM public.tb_compensacion_evento WHERE id=evento.id;
  END IF;
  RETURN jsonb_build_object('id',evento.id,'estado_evento',evento.estado_evento);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_cliente_nuevo_usuario()
 RETURNS bigint
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb;
BEGIN
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=6 AND NOT coalesce(flag_super_admin,false)) THEN
    ctx:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','REGISTRAR');
    RETURN (ctx->>'id_usuario')::bigint;
  END IF;
  ctx:=public.f_private_compensacion_atencion_contexto();
  -- 44 valida sesion y permiso de Atenciones; aqui se limita el perfil de
  -- captura y se exige colaborador activo tambien para los consumidores 56/58.
  IF NOT coalesce((ctx->>'puede_registrar')::boolean,false) OR coalesce((ctx->>'es_admin')::boolean,false)
    OR NOT EXISTS (
      SELECT 1 FROM public.tb_usuario u
      JOIN public.tb_estado eu ON eu.id=u.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
      JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
      WHERE u.id=(ctx->>'id_usuario')::bigint AND u.auth_user_id=auth.uid()
        AND NOT coalesce(u.flag_super_admin,false)
        AND (u.id_rol IN(2,4) OR (u.id_rol=3 AND EXISTS (
          SELECT 1 FROM public.tb_compensacion_asignacion a
          JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
          JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='JEFE_TIENDA'
          JOIN public.tb_estado ect ON ect.id=ca.id_estado AND upper(btrim(ect.nombre))='ACTIVO'
          WHERE a.id_colaborador=c.id
            AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)
        )))
    ) THEN
    RAISE EXCEPTION 'Registro exclusivo de ATC o Jefe de Tienda con colaborador activo'; END IF;
  RETURN (ctx->>'id_usuario')::bigint;
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_cliente_crear(p_documento text, p_nombre text, p_tipo_documento bigint DEFAULT 1, p_celular text DEFAULT NULL::text, p_id_comunidad bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint; activo bigint; nuevo public.tb_cliente%ROWTYPE;
BEGIN
  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  PERFORM public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento);
  IF coalesce(length(btrim(p_nombre)),0)<3 OR length(btrim(p_nombre))>200 THEN RAISE EXCEPTION 'Ingresa el nombre completo (3 a 200 caracteres)'; END IF;
  IF coalesce(p_celular,'')<>'' AND p_celular !~ '^[0-9]{9}$' THEN RAISE EXCEPTION 'El celular requiere 9 digitos'; END IF;
  IF p_id_comunidad IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_comunidad co JOIN public.tb_estado e ON e.id=co.id_estado WHERE co.id=p_id_comunidad AND upper(e.nombre)='ACTIVO') THEN RAISE EXCEPTION 'Comunidad no disponible'; END IF;
  -- Mismo orden que 56. Serializa tambien escritores legacy sin advisory lock.
  SET LOCAL lock_timeout='3s';
  LOCK TABLE public.tb_operacion_proceso IN SHARE MODE;
  LOCK TABLE public.tb_cliente IN SHARE ROW EXCLUSIVE MODE;
  PERFORM pg_advisory_xact_lock(hashtextextended('cliente-nuevo:'||p_tipo_documento||':'||p_documento,0));
  IF (public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento)->>'existe')::boolean THEN
    RAISE EXCEPTION 'El cliente ya existe. No corresponde un nuevo registro ni cambiar su creador'; END IF;
  SELECT id INTO activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
  IF activo IS NULL THEN RAISE EXCEPTION 'Falta configurar el estado Activo'; END IF;
  INSERT INTO public.tb_cliente(tipo_documento,numero_documento,nombre,celular,id_comunidad,id_estado,id_usuario)
    VALUES(p_tipo_documento,p_documento,btrim(p_nombre),nullif(p_celular,'')::bigint,p_id_comunidad,activo,usuario) RETURNING * INTO nuevo;
  RETURN jsonb_build_object('id',nuevo.id,'fecha_registro',nuevo.fecha_registro,'vence',nuevo.fecha_registro+interval '168 hours','estado','ESPERANDO_OPERACION');
EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'El cliente ya existe. No corresponde un nuevo registro';
END;
$function$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_cliente_crear(text,text,bigint,text,bigint) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_cliente_nuevo(p_documento text, p_nombre text, p_tipo_documento bigint DEFAULT 1, p_celular text DEFAULT NULL::text, p_id_comunidad bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint; activo bigint; nuevo public.tb_cliente%ROWTYPE;
BEGIN
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=6 AND NOT coalesce(flag_super_admin,false)) THEN RAISE EXCEPTION 'Marketing registra clientes mediante TikTok Live con evidencia'; END IF;
  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  PERFORM public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento);
  IF coalesce(length(btrim(p_nombre)),0)<3 OR length(btrim(p_nombre))>200 THEN RAISE EXCEPTION 'Ingresa el nombre completo (3 a 200 caracteres)'; END IF;
  IF coalesce(p_celular,'')<>'' AND p_celular !~ '^[0-9]{9}$' THEN RAISE EXCEPTION 'El celular requiere 9 digitos'; END IF;
  IF p_id_comunidad IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_comunidad co JOIN public.tb_estado e ON e.id=co.id_estado WHERE co.id=p_id_comunidad AND upper(e.nombre)='ACTIVO') THEN RAISE EXCEPTION 'Comunidad no disponible'; END IF;
  -- Mismo orden que 56. Serializa tambien escritores legacy sin advisory lock.
  SET LOCAL lock_timeout='3s';
  LOCK TABLE public.tb_operacion_proceso IN SHARE MODE;
  LOCK TABLE public.tb_cliente IN SHARE ROW EXCLUSIVE MODE;
  PERFORM pg_advisory_xact_lock(hashtextextended('cliente-nuevo:'||p_tipo_documento||':'||p_documento,0));
  IF (public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento)->>'existe')::boolean THEN
    RAISE EXCEPTION 'El cliente ya existe. No corresponde un nuevo registro ni cambiar su creador'; END IF;
  SELECT id INTO activo FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1;
  IF activo IS NULL THEN RAISE EXCEPTION 'Falta configurar el estado Activo'; END IF;
  INSERT INTO public.tb_cliente(tipo_documento,numero_documento,nombre,celular,id_comunidad,id_estado,id_usuario)
    VALUES(p_tipo_documento,p_documento,btrim(p_nombre),nullif(p_celular,'')::bigint,p_id_comunidad,activo,usuario) RETURNING * INTO nuevo;
  RETURN jsonb_build_object('id',nuevo.id,'fecha_registro',nuevo.fecha_registro,'vence',nuevo.fecha_registro+interval '168 hours','estado','ESPERANDO_OPERACION');
EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'El cliente ya existe. No corresponde un nuevo registro';
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_tiktok_cliente(p_documento text, p_nombre text, p_tipo_documento bigint, p_celular text, p_id_comunidad bigint, p_evidencia jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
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
 IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=usuario AND id_rol=6) THEN
  cliente:=public.f_private_compensacion_marketing_cliente_crear(p_documento,p_nombre,p_tipo_documento,p_celular,p_id_comunidad);
 ELSE cliente:=public.f_post_compensacion_cliente_nuevo(p_documento,p_nombre,p_tipo_documento,p_celular,p_id_comunidad); END IF;
 INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,datos,evidencia,estado_evento,id_usuario_registra)
 VALUES(tipo,col,sede,(cliente->>'fecha_registro')::timestamptz,date_trunc('month',(cliente->>'fecha_registro')::timestamptz AT TIME ZONE 'America/Lima')::date,
   'CLIENTE','TIKTOK_REGISTRO:'||(cliente->>'id'),'Registro TikTok Live',jsonb_build_object('flujo','TIKTOK_CLIENTE_NUEVO_7_DIAS'),jsonb_build_array(p_evidencia),'PENDIENTE',usuario) RETURNING id INTO evento;
 INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_cliente,id_usuario)
   VALUES(evento,'CLIENTE',(cliente->>'id')::bigint,usuario);
 RETURN cliente||jsonb_build_object('id_evento',evento);
END;
$function$;

CREATE OR REPLACE FUNCTION public.f_patch_compensacion_cliente_nuevo(p_id bigint, p_documento text, p_nombre text, p_tipo_documento bigint DEFAULT 1, p_celular text DEFAULT NULL::text, p_id_comunidad bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE usuario bigint; cliente public.tb_cliente%ROWTYPE;
BEGIN
  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=usuario AND id_rol=6) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_referencia r ON r.id_evento=e.id AND r.id_cliente=p_id
    WHERE e.id_usuario_registra=usuario AND e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS') THEN RAISE EXCEPTION 'Solo puedes editar tu cliente TikTok elegible'; END IF;
  -- Operaciones no tiene FK que serialice el alta con cambios de documento.
  -- Tomar el bloqueo antes del cliente evita inversion con el flujo bancario.
  SET LOCAL lock_timeout='3s';
  LOCK TABLE public.tb_operacion_proceso IN SHARE MODE;
  LOCK TABLE public.tb_cliente IN SHARE ROW EXCLUSIVE MODE;
  SELECT * INTO cliente FROM public.tb_cliente WHERE id=p_id FOR UPDATE;
  IF cliente.id IS NULL OR cliente.id_usuario IS DISTINCT FROM usuario THEN RAISE EXCEPTION 'Solo puedes editar tus propios clientes'; END IF;
  IF clock_timestamp()>cliente.fecha_registro+interval '168 hours' THEN RAISE EXCEPTION 'El plazo de siete dias para editar ha vencido'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_operacion_proceso o WHERE o.id_cliente=p_id OR regexp_replace(coalesce(o.dni_cliente,''),'[^0-9]','','g') IN(cliente.numero_documento,p_documento)) THEN
    RAISE EXCEPTION 'El cliente ya tiene una operacion vinculada y no puede editarse'; END IF;
  IF coalesce(length(btrim(p_nombre)),0)<3 OR length(btrim(p_nombre))>200 THEN RAISE EXCEPTION 'Ingresa el nombre completo (3 a 200 caracteres)'; END IF;
  IF coalesce(p_celular,'')<>'' AND p_celular !~ '^[0-9]{9}$' THEN RAISE EXCEPTION 'El celular requiere 9 digitos'; END IF;
  IF p_id_comunidad IS NOT NULL AND NOT EXISTS(SELECT 1 FROM public.tb_comunidad co JOIN public.tb_estado e ON e.id=co.id_estado WHERE co.id=p_id_comunidad AND upper(e.nombre)='ACTIVO') THEN RAISE EXCEPTION 'Comunidad no disponible'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended('cliente-nuevo:'||p_tipo_documento||':'||p_documento,0));
  -- Revalidar DESPUES del bloqueo: una alta/edicion puede haber ganado la carrera.
  IF (public.f_get_compensacion_cliente_nuevo_validar(p_documento,p_tipo_documento,p_id)->>'existe')::boolean THEN RAISE EXCEPTION 'El documento ya pertenece a otro cliente'; END IF;
  IF clock_timestamp()>cliente.fecha_registro+interval '168 hours' THEN RAISE EXCEPTION 'El plazo de siete dias para editar ha vencido'; END IF;
  UPDATE public.tb_cliente SET tipo_documento=p_tipo_documento,numero_documento=p_documento,nombre=btrim(p_nombre),celular=nullif(p_celular,'')::bigint,id_comunidad=p_id_comunidad WHERE id=p_id;
  RETURN jsonb_build_object('id',p_id,'fecha_registro',cliente.fecha_registro);
EXCEPTION WHEN unique_violation THEN RAISE EXCEPTION 'El documento ya pertenece a otro cliente';
  WHEN lock_not_available THEN RAISE EXCEPTION 'Hay operaciones en curso. Intenta editar nuevamente';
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
    IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Requiere revision administrativa independiente con motivo'; END IF;
    IF coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN RAISE EXCEPTION 'El caso reconoce una sola unidad'; END IF;
    PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_beneficiario,v_evento.periodo_imputacion);
    IF v_decision='APROBADO' THEN
      PERFORM public.f_private_compensacion_marketing_validar(p_id);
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
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE p.proname IN('f_private_compensacion_marketing_operacion','f_get_compensacion_marketing_operaciones','f_post_compensacion_marketing_campana','f_private_compensacion_marketing_validar','f_post_compensacion_marketing_captura','f_get_compensacion_marketing','f_private_compensacion_marketing_ruta_permitida','f_private_compensacion_contexto','f_private_compensacion_evento_contexto','f_get_tb_compensacion_evento_tipo','f_post_compensacion_atc_innovacion_registrar','f_private_compensacion_cliente_nuevo_usuario','f_private_compensacion_marketing_cliente_crear','f_post_compensacion_cliente_nuevo','f_post_compensacion_tiktok_cliente','f_patch_compensacion_cliente_nuevo','f_post_tb_compensacion_evento_resolver') ORDER BY n.nspname,p.proname;
