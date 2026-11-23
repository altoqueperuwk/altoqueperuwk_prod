CREATE OR REPLACE FUNCTION public.f_get_compensacion_referido_operaciones(p_id bigint DEFAULT NULL::bigint, p_dni character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE v_ctx jsonb; v_ref public.tb_compensacion_referido%ROWTYPE;
 v_dni varchar; v_candidate jsonb; v_items jsonb;
BEGIN
 v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','CONSULTAR');
 IF NOT COALESCE((v_ctx->>'es_super_admin')::boolean,false) AND (v_ctx->>'alcance'<>'SEDE' OR p_id IS NULL) THEN
   RAISE EXCEPTION 'Abre un referido autorizado; la consulta general requiere Administracion';
 END IF;
 IF p_id IS NOT NULL THEN
   SELECT * INTO v_ref FROM public.tb_compensacion_referido WHERE id=p_id;
   IF NOT FOUND THEN RAISE EXCEPTION 'El referido no existe'; END IF;
   PERFORM public.f_private_compensacion_evento_validar_alcance(v_ref.id_evento,'CONSULTAR',false);
   v_dni:=v_ref.documento_referido_snapshot;
   v_candidate:=public.f_get_compensacion_referido_operacion(p_id);
 ELSE
   v_dni:=btrim(p_dni);
 END IF;
 IF v_dni IS NULL OR v_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;
 SELECT COALESCE(jsonb_agg(to_jsonb(q) ORDER BY q.fecha DESC,q.id DESC),'[]'::jsonb) INTO v_items FROM (
   SELECT op.id,op.tipo_servicio servicio,op.nombre_banco_cliente banco,
     op.monto_deposito_cliente monto,op.nombre_estado estado,op.comision_servicio porcentaje,
     COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) fecha,
     op.codigo_operacion_deposito_cliente codigo,
     COALESCE((v_candidate->>'id')::bigint=op.id,false) seleccionable,
     CASE WHEN (v_candidate->>'id')::bigint=op.id THEN 'Siguiente operacion elegible para validar'
       WHEN upper(btrim(op.nombre_estado)) IS DISTINCT FROM 'PAGADO' THEN 'No esta pagada; no acredita una efectivizacion completada'
       WHEN p_id IS NULL THEN 'Consulta informativa; registra o abre el referido para evaluar el bono'
       ELSE 'No es la siguiente operacion elegible: revisar tipo, tasa del 1% o vinculacion previa'
     END motivo
   FROM public.tb_operacion_proceso op
   WHERE op.dni_cliente=v_dni AND (p_id IS NULL OR op.id_cliente=v_ref.id_cliente)
     AND (p_id IS NOT NULL OR v_ctx->>'alcance'='GLOBAL' OR EXISTS (
       SELECT 1 FROM public.tb_usuario u WHERE u.id IN (op.id_usuario,op.id_usuario_gestor)
         AND ((v_ctx->>'alcance'='SEDE' AND u.id_sucursal=(v_ctx->>'id_sucursal_alcance')::bigint)
           OR (v_ctx->>'alcance'='PROPIO' AND u.id=(v_ctx->>'id_usuario')::bigint))
     ))
   ORDER BY COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) DESC,op.id DESC LIMIT 100
 ) q;
 RETURN jsonb_build_object('dni',v_dni,'items',v_items,'limite',100);
END;
$function$
