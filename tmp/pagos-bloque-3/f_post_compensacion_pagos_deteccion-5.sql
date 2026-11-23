CREATE OR REPLACE FUNCTION public.f_post_compensacion_pagos_deteccion(p_tipo text, p_id_operacion bigint, p_datos jsonb, p_evidencia text, p_clave uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; op jsonb; actor bigint; col bigint; tipo bigint; evento bigint; sede bigint;
   clave text; hecho text; previo public.tb_compensacion_evento%ROWTYPE; tarifa jsonb;
   inicio timestamptz; atencion timestamptz;
BEGIN
 IF p_tipo IS NULL OR p_tipo NOT IN('REPORTE_ABANDONO','DETECCION_ERROR_MANUAL') OR p_clave IS NULL
   OR p_datos IS NULL OR jsonb_typeof(p_datos)<>'object' OR pg_column_size(p_datos)>8192 THEN RAISE EXCEPTION 'Captura incompleta o demasiado extensa'; END IF;
 ctx:=public.f_private_compensacion_contexto(CASE WHEN p_tipo='REPORTE_ABANDONO' THEN 'BONO:REPORTE_ABANDONO' ELSE 'AUDITORIA' END,'REGISTRAR');
 actor:=(ctx->>'id_usuario')::bigint; col:=(ctx->>'id_colaborador')::bigint;
 PERFORM public.f_private_compensacion_pagos_perfil(col);
 IF coalesce(length(btrim(p_datos->>'motivo')),0) NOT BETWEEN 10 AND 2000 OR p_evidencia IS NULL
   OR length(p_evidencia)>2000 OR p_evidencia !~ '^https://[^[:space:]]+$' THEN
   RAISE EXCEPTION 'Incluye detalle y evidencia HTTPS'; END IF;
 clave:='PAGOS_DETECCION:'||actor||':'||p_clave;
 PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
 SELECT * INTO previo FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=clave FOR UPDATE;
 IF FOUND THEN
   IF previo.id_usuario_registra IS DISTINCT FROM actor OR previo.datos->'captura' IS DISTINCT FROM p_datos
     OR previo.evidencia->0->>'url' IS DISTINCT FROM p_evidencia OR previo.datos->>'tipo' IS DISTINCT FROM p_tipo
     OR (previo.datos->>'id_operacion')::bigint IS DISTINCT FROM p_id_operacion THEN
     RAISE EXCEPTION 'La clave corresponde a otra captura'; END IF;
   RETURN jsonb_build_object('id',previo.id,'estado_evento',previo.estado_evento,'reintento',true);
 END IF;
 PERFORM 1 FROM public.tb_operacion_proceso WHERE id=p_id_operacion OR id=(SELECT id_operacion_padre FROM public.tb_operacion_proceso WHERE id=p_id_operacion) ORDER BY id FOR UPDATE;
 op:=public.f_private_compensacion_pagos_operacion(p_id_operacion,actor);
 IF op IS NULL THEN RAISE EXCEPTION 'Operacion no disponible en tu cartera autorizada'; END IF;
 IF p_tipo='DETECCION_ERROR_MANUAL' THEN
   IF upper(op->>'estado')<>'PENDIENTE' OR (op->>'pagada')::boolean OR op->>'fecha_pago' IS NOT NULL OR (op->>'transferida')::boolean THEN
     RAISE EXCEPTION 'El error debe corregirse antes del pago o transferencia'; END IF;
   IF coalesce(length(btrim(p_datos->>'original')),0) NOT BETWEEN 1 AND 250
     OR coalesce(length(btrim(p_datos->>'corregido')),0) NOT BETWEEN 1 AND 250
     OR btrim(p_datos->>'original')=btrim(p_datos->>'corregido') THEN
     RAISE EXCEPTION 'Conserva el dato original y el corregido, que deben ser distintos'; END IF;
   hecho:='PAGOS_ERROR_MANUAL:'||p_id_operacion;
 ELSE
   IF coalesce(length(btrim(p_datos->>'chat')),0) NOT BETWEEN 1 AND 250 THEN RAISE EXCEPTION 'Identifica la conversacion'; END IF;
   inicio:=nullif(p_datos->>'sin_respuesta_desde','')::timestamptz;
   atencion:=nullif(p_datos->>'atencion_asumida','')::timestamptz;
   IF inicio IS NULL OR atencion IS NULL OR atencion<=inicio+interval '20 minutes' OR atencion>clock_timestamp() THEN
     RAISE EXCEPTION 'Sustenta mas de veinte minutos sin respuesta y la atencion asumida, sin fechas futuras'; END IF;
   hecho:='PAGOS_ABANDONO:'||lower(btrim(p_datos->>'chat'));
 END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended(hecho,0));
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.datos->>'hecho'=hecho AND e.estado_evento NOT IN('ANULADO','RECHAZADO')) THEN
   RAISE EXCEPTION 'Este hecho ya tiene un expediente; no corresponde duplicar el bono'; END IF;
 SELECT id INTO STRICT tipo FROM public.tb_compensacion_evento_tipo t WHERE t.codigo=p_tipo
   AND EXISTS(SELECT 1 FROM public.tb_estado e WHERE e.id=t.id_estado AND upper(btrim(e.nombre))='ACTIVO');
 SELECT a.id_sucursal INTO sede FROM public.tb_compensacion_asignacion a JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
   WHERE a.id_colaborador=col AND (now() AT TIME ZONE 'America/Lima')::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date);
 PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=date_trunc('month',now() AT TIME ZONE 'America/Lima')::date ORDER BY pe.id FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=date_trunc('month',now() AT TIME ZONE 'America/Lima')::date AND estado_periodo IN('APROBADO','CERRADO')) THEN
   RAISE EXCEPTION 'El periodo esta bloqueado; corresponde un ajuste autorizado'; END IF;
 tarifa:=public.f_private_compensacion_evento_tarifa_registro(tipo,col,now());
 INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,
   fuente,clave_origen,titulo,descripcion,datos,evidencia,estado_evento,id_usuario_registra,criterios_validacion_snapshot)
 VALUES(tipo,col,sede,now(),date_trunc('month',now() AT TIME ZONE 'America/Lima')::date,'MANUAL',clave,
   CASE WHEN p_tipo='REPORTE_ABANDONO' THEN 'Abandono Comercial' ELSE 'Error en Registro Manual o Codigo' END,btrim(p_datos->>'motivo'),
   jsonb_build_object('flujo','PAGOS_DETECCION_V1','tipo',p_tipo,'hecho',hecho,'captura',p_datos,'id_operacion',p_id_operacion,'operacion',op,
     'cliente_documento',op->>'dni','cliente_nombre',op->>'cliente'),
   jsonb_build_array(jsonb_build_object('url',p_evidencia)),'PENDIENTE',actor,tarifa) RETURNING id INTO evento;
 INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,datos_snapshot,id_usuario)
   VALUES(evento,'OPERACION',p_id_operacion,op,actor);
 INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_cliente,id_usuario)
   VALUES(evento,'CLIENTE',(op->>'id_cliente')::bigint,actor);
 INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
   VALUES(evento,1,'REGISTRO','ENVIADO','Sustento sujeto a revision independiente',actor,'{}');
 RETURN jsonb_build_object('id',evento,'estado_evento','PENDIENTE');
END; $function$
