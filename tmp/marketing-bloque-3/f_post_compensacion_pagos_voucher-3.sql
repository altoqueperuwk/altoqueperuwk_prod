CREATE OR REPLACE FUNCTION public.f_post_compensacion_pagos_voucher(p_operacion bigint, p_evidencia text, p_clave uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; op jsonb; col bigint; actor bigint; r public.tb_compensacion_pagos_entrega%ROWTYPE;
BEGIN
 ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');col:=(ctx->>'id_colaborador')::bigint;actor:=(ctx->>'id_usuario')::bigint;
 PERFORM public.f_private_compensacion_pagos_perfil(col);
 IF p_clave IS NULL OR p_evidencia IS NULL OR length(p_evidencia)>2000 OR p_evidencia !~ '^https://[^[:space:]]+$' THEN RAISE EXCEPTION 'Adjunta evidencia HTTPS y clave de entrega'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('pagos:voucher:'||p_operacion,0));
 PERFORM public.f_private_compensacion_pagos_periodo_editable(col,(SELECT (fecha_pagado AT TIME ZONE 'America/Lima')::date FROM public.tb_operacion_proceso WHERE id=p_operacion));
 PERFORM 1 FROM public.tb_operacion_proceso WHERE id=p_operacion FOR UPDATE;
 op:=public.f_private_compensacion_pagos_operacion(p_operacion,actor);
 IF op IS NULL OR NOT coalesce((op->>'pagada')::boolean,false) OR coalesce((op->>'id_usuario_gestor')::bigint,(op->>'id_usuario_registro')::bigint) IS DISTINCT FROM actor THEN
  RAISE EXCEPTION 'Solo puedes entregar el voucher de tu operacion final pagada'; END IF;
 PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=date_trunc('month',(op->>'fecha_pago')::timestamptz AT TIME ZONE 'America/Lima')::date ORDER BY pe.id FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=date_trunc('month',(op->>'fecha_pago')::timestamptz AT TIME ZONE 'America/Lima')::date AND estado_periodo IN('APROBADO','CERRADO')) THEN RAISE EXCEPTION 'El periodo esta consolidado; requiere ajuste autorizado'; END IF;
 SELECT * INTO r FROM public.tb_compensacion_pagos_entrega WHERE id_operacion=p_operacion;
 IF FOUND THEN
  IF r.id_usuario<>actor THEN RAISE EXCEPTION 'La operacion ya tiene otra entrega'; END IF;
  IF r.evidencia<>p_evidencia THEN
    IF r.estado<>'OBSERVADO' OR r.clave=p_clave THEN RAISE EXCEPTION 'La entrega esta en revision o validada; no puedes reemplazarla'; END IF;
    UPDATE public.tb_compensacion_pagos_entrega SET historial=historial||jsonb_build_array(to_jsonb(r)-'historial'),
     evidencia=p_evidencia,clave=p_clave,fecha_entrega=clock_timestamp(),operacion_snapshot=op,estado='PENDIENTE',id_usuario_revisa=NULL,fecha_revision=NULL,motivo_revision=NULL WHERE id=r.id RETURNING * INTO r;
  END IF;
  RETURN jsonb_build_object('id',r.id,'estado',r.estado,'fecha_entrega',r.fecha_entrega);
 END IF;
 INSERT INTO public.tb_compensacion_pagos_entrega(id_operacion,id_colaborador,id_usuario,clave,evidencia,operacion_snapshot)
 VALUES(p_operacion,col,actor,p_clave,p_evidencia,op) RETURNING * INTO r;
 RETURN jsonb_build_object('id',r.id,'estado',r.estado,'fecha_entrega',r.fecha_entrega);
END; $function$
