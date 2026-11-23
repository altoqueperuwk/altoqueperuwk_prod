CREATE OR REPLACE FUNCTION public.f_post_compensacion_pagos_voucher_revisar(p_id bigint, p_estado text, p_motivo text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; r public.tb_compensacion_pagos_entrega%ROWTYPE; op jsonb;
BEGIN
 ctx:=public.f_private_compensacion_contexto('AUDITORIA','APROBAR');
 IF NOT coalesce((ctx->>'es_super_admin')::boolean,false) OR p_estado IS NULL OR p_estado NOT IN('VALIDADO','OBSERVADO') OR coalesce(length(btrim(p_motivo)),0)<10 THEN RAISE EXCEPTION 'Requiere revision administrativa motivada'; END IF;
 SELECT * INTO r FROM public.tb_compensacion_pagos_entrega WHERE id=p_id;
 PERFORM public.f_private_compensacion_pagos_periodo_editable(r.id_colaborador,((r.operacion_snapshot->>'fecha_pago')::timestamptz AT TIME ZONE 'America/Lima')::date);
 PERFORM 1 FROM public.tb_operacion_proceso WHERE id=r.id_operacion FOR UPDATE;
 SELECT * INTO r FROM public.tb_compensacion_pagos_entrega WHERE id=p_id FOR UPDATE;
 IF r.id IS NULL OR r.id_usuario=(ctx->>'id_usuario')::bigint THEN RAISE EXCEPTION 'Entrega inexistente o revisor implicado'; END IF;
 op:=public.f_private_compensacion_pagos_operacion(r.id_operacion,r.id_usuario);
 IF p_estado='VALIDADO' AND (op IS NULL OR NOT coalesce((op->>'pagada')::boolean,false) OR op->>'dni' IS DISTINCT FROM r.operacion_snapshot->>'dni'
  OR op->>'monto' IS DISTINCT FROM r.operacion_snapshot->>'monto') THEN RAISE EXCEPTION 'La operacion cambio o fue revertida'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=date_trunc('month',(r.operacion_snapshot->>'fecha_pago')::timestamptz AT TIME ZONE 'America/Lima')::date AND estado_periodo IN('APROBADO','CERRADO')) THEN RAISE EXCEPTION 'Periodo consolidado'; END IF;
 IF r.estado=p_estado AND r.id_usuario_revisa=(ctx->>'id_usuario')::bigint AND r.motivo_revision=btrim(p_motivo) THEN RETURN jsonb_build_object('id',r.id,'estado',r.estado); END IF;
 UPDATE public.tb_compensacion_pagos_entrega SET historial=historial||jsonb_build_array(to_jsonb(r)-'historial'),estado=p_estado,id_usuario_revisa=(ctx->>'id_usuario')::bigint,fecha_revision=clock_timestamp(),motivo_revision=btrim(p_motivo) WHERE id=r.id;
 RETURN jsonb_build_object('id',r.id,'estado',p_estado);
END; $function$
