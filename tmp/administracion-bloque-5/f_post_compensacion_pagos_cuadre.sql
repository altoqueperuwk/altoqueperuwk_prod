CREATE OR REPLACE FUNCTION public.f_post_compensacion_pagos_cuadre(p_mes date, p_colaborador bigint, p_accion text, p_evidencia text, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; mes date; actor bigint; col bigint; ev public.tb_compensacion_evento%ROWTYPE; usuario bigint; sede bigint; tipo bigint; v_fuente jsonb; tarifa jsonb; clave text;
BEGIN
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF coalesce((ctx->>'es_super_admin')::boolean,false) THEN PERFORM public.f_private_compensacion_contexto('AUDITORIA','CONSULTAR'); END IF;actor:=(ctx->>'id_usuario')::bigint;
 mes:=date_trunc('month',p_mes)::date;col:=p_colaborador;
 IF p_accion IS NULL OR p_accion NOT IN('SOLICITAR','APROBAR','RECHAZAR') OR mes IS NULL OR mes>date_trunc('month',now() AT TIME ZONE 'America/Lima')::date
  OR coalesce(length(btrim(p_motivo)),0) NOT BETWEEN 10 AND 2000 OR p_evidencia IS NULL OR length(p_evidencia)>2000 OR p_evidencia !~ '^https://[^[:space:]]+$' THEN
   RAISE EXCEPTION 'Accion, periodo, motivo y evidencia HTTPS obligatorios'; END IF;
 IF p_accion='SOLICITAR' THEN
  IF col IS DISTINCT FROM (ctx->>'id_colaborador')::bigint THEN RAISE EXCEPTION 'Solicita solamente tu cuadre'; END IF;
  PERFORM public.f_private_compensacion_pagos_perfil(col);
 ELSE
  IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) THEN RAISE EXCEPTION 'La conciliacion requiere Administracion'; END IF;
 END IF;
 SELECT c.id_usuario INTO usuario FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=2 WHERE c.id=col;
 IF usuario IS NULL OR (p_accion<>'SOLICITAR' AND usuario=actor) THEN RAISE EXCEPTION 'Colaborador de Pagos o revisor independiente requerido'; END IF;
 PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=mes ORDER BY pe.id FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=mes AND estado_periodo IN('APROBADO','CERRADO')) THEN RAISE EXCEPTION 'Periodo consolidado; requiere ajuste autorizado'; END IF;
 clave:='PAGOS_CUADRE:'||col||':'||mes;
 PERFORM public.f_private_compensacion_pagos_periodo_editable(col,mes);
 PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
 SELECT * INTO ev FROM public.tb_compensacion_evento WHERE clave_origen=clave FOR UPDATE;
 IF p_accion='SOLICITAR' THEN
  IF ev.id IS NOT NULL THEN RETURN jsonb_build_object('id',ev.id,'estado',ev.estado_evento); END IF;
  SELECT id INTO STRICT tipo FROM public.tb_compensacion_evento_tipo WHERE codigo='CUADRE_PERFECTO';
  tarifa:=public.f_private_compensacion_evento_tarifa_registro(tipo,col,(least((mes+interval '1 month - 1 day')::date,(now() AT TIME ZONE 'America/Lima')::date)::timestamp+interval '12 hours') AT TIME ZONE 'America/Lima');
  SELECT id_sucursal INTO sede FROM public.tb_compensacion_asignacion WHERE id=(tarifa->>'id_asignacion_registro')::bigint;
  INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,estado_evento,id_usuario_registra,criterios_validacion_snapshot)
  VALUES(tipo,col,sede,now(),mes,'MANUAL',clave,'Cuadre Perfecto',btrim(p_motivo),jsonb_build_object('flujo','PAGOS_CUADRE_V1'),jsonb_build_array(jsonb_build_object('url',p_evidencia)),'PENDIENTE',actor,tarifa) RETURNING * INTO ev;
  RETURN jsonb_build_object('id',ev.id,'estado',ev.estado_evento);
 END IF;
 IF ev.id IS NULL OR ev.estado_evento<>'PENDIENTE' THEN RAISE EXCEPTION 'No hay solicitud pendiente para resolver'; END IF;
 IF p_accion='APROBAR' THEN
  v_fuente:=public.f_private_compensacion_pagos_cuadre_fuente(col,mes);
  IF v_fuente->>'mes_cerrado'<>'true' OR v_fuente->>'sin_descuadre'<>'true' OR (v_fuente->>'operaciones')::bigint=0
    OR v_fuente->>'operaciones'<>v_fuente->>'pagadas' OR v_fuente->>'operaciones'<>v_fuente->>'cerradas' OR v_fuente->>'operaciones'<>v_fuente->>'vouchers_validados' THEN
    RAISE EXCEPTION 'Requiere mes completo, operaciones pagadas/cerradas, vouchers validados y ausencia de descuadre pendiente o confirmado'; END IF;
  UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('revision_bancaria',v_fuente||jsonb_build_object('id_usuario',actor,'fecha',clock_timestamp())),
   evidencia=evidencia||jsonb_build_array(jsonb_build_object('url',p_evidencia,'tipo','CONCILIACION_BANCARIA')) WHERE id=ev.id;
 END IF;
 RETURN public.f_post_tb_compensacion_evento_resolver(ev.id,CASE WHEN p_accion='APROBAR' THEN 'APROBADO' ELSE 'RECHAZADO' END,btrim(p_motivo),0,1);
END; $function$
