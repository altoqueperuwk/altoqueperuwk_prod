CREATE OR REPLACE FUNCTION public.f_post_compensacion_referido_validar(p_id bigint, p_id_operacion bigint, p_conversacion text DEFAULT NULL::text, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE caso public.tb_compensacion_referido%ROWTYPE; ctx jsonb; existente text; enlace text:=nullif(btrim(p_conversacion),'');
  fecha_operacion timestamptz; periodo_original date;
BEGIN
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id;
  IF caso.id IS NULL THEN RAISE EXCEPTION 'El referido no existe'; END IF;
  IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'Selecciona una operacion elegible'; END IF;
  SELECT periodo_imputacion INTO periodo_original FROM public.tb_compensacion_evento WHERE id=caso.id_evento;
  SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) INTO fecha_operacion FROM public.tb_operacion_proceso WHERE id=p_id_operacion;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo IN(periodo_original,date_trunc('month',fecha_operacion AT TIME ZONE 'America/Lima')::date) ORDER BY id FOR UPDATE;
  ctx:=public.f_private_compensacion_evento_validar_alcance(caso.id_evento,'APROBAR',true);
  SELECT * INTO caso FROM public.tb_compensacion_referido WHERE id=p_id FOR UPDATE;
  PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion FOR SHARE;
  IF periodo_original IS DISTINCT FROM (SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=caso.id_evento)
    OR fecha_operacion IS DISTINCT FROM (SELECT coalesce(fecha_pagado,fecha_deposito_cliente,fecha_registro) FROM public.tb_operacion_proceso WHERE id=p_id_operacion) THEN
    RAISE EXCEPTION 'El referido o la operacion cambiaron; actualiza antes de validar';
  END IF;
  IF caso.estado_referido<>'PENDIENTE' THEN RAISE EXCEPTION 'Solo se valida un referido pendiente'; END IF;
  SELECT identificador_externo INTO existente FROM public.tb_compensacion_evento_referencia
    WHERE id_evento=caso.id_evento AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1;
  IF enlace IS NULL THEN enlace:=existente; END IF;
  IF enlace IS NULL OR length(enlace)>250 OR enlace !~ '^https://[^[:space:]]+$' THEN
    RAISE EXCEPTION 'Adjunta el enlace HTTPS de la conversacion que sustenta el referido';
  END IF;
  IF existente IS NOT NULL AND existente IS DISTINCT FROM enlace THEN RAISE EXCEPTION 'El referido ya tiene otra conversacion vinculada'; END IF;
  IF existente IS NULL THEN
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,identificador_externo,id_usuario)
    VALUES(caso.id_evento,'PANCAKE',enlace,(ctx->>'id_usuario')::bigint);
  END IF;
  RETURN public.f_post_tb_compensacion_referido_resolver(p_id,'APROBADO',p_id_operacion,p_comentario);
END;
$function$
