CREATE OR REPLACE FUNCTION public.f_post_compensacion_evento_operacion_vincular(p_id_evento bigint, p_id_operacion bigint, p_pancake text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; d jsonb; dni text;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id_evento,'CONSULTAR',true);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF ev.estado_evento NOT IN('BORRADOR','PENDIENTE') THEN RAISE EXCEPTION 'Solo se vinculan registros pendientes o en borrador'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=ev.periodo_imputacion AND estado_periodo='CERRADO')
    THEN RAISE EXCEPTION 'El periodo esta cerrado'; END IF;
  IF nullif(btrim(p_pancake),'') IS NULL OR length(btrim(p_pancake))>250 OR btrim(p_pancake) !~ '^https://[^[:space:]]+$'
    THEN RAISE EXCEPTION 'Ingresa el enlace HTTPS de la conversacion de Pancake (hasta 250 caracteres)'; END IF;
  dni:=coalesce(nullif(ev.datos->>'cliente_documento',''),nullif(ev.datos->>'numero_documento',''),
    (SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='CLIENTE' ORDER BY id LIMIT 1));
  -- Reutiliza exactamente la misma autorizacion y elegibilidad que el buscador.
  d:=public.f_private_compensacion_atencion_operacion(p_id_operacion);
  PERFORM public.f_get_compensacion_evento_operaciones(ev.id,NULL,dni);
  IF d IS NULL OR NOT coalesce((d->>'pagada')::boolean,false) OR (d->>'id')::bigint IS DISTINCT FROM p_id_operacion OR d->>'dni' IS DISTINCT FROM dni
    THEN RAISE EXCEPTION 'La operacion no esta pagada, disponible o no corresponde al cliente'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='OPERACION' AND id_operacion<>p_id_operacion)
    THEN RAISE EXCEPTION 'El registro ya tiene otra operacion vinculada; requiere revision administrativa'; END IF;
  INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,datos_snapshot,id_usuario)
    SELECT ev.id,'OPERACION',p_id_operacion,d,(ctx->>'id_usuario')::bigint
    WHERE NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='OPERACION' AND id_operacion=p_id_operacion);
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' AND identificador_externo<>btrim(p_pancake))
    THEN RAISE EXCEPTION 'Ya existe una conversacion de Pancake vinculada'; END IF;
  INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,identificador_externo,datos_snapshot,id_usuario)
    SELECT ev.id,'PANCAKE',btrim(p_pancake),'{}',(ctx->>'id_usuario')::bigint
    WHERE NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' AND identificador_externo=btrim(p_pancake));
  UPDATE public.tb_compensacion_evento SET fecha_actualizacion=clock_timestamp(),
    datos=datos||jsonb_build_object('trazabilidad_operacion',d,'trazabilidad_usuario',(ctx->>'id_usuario')::bigint)
    WHERE id=ev.id;
  RETURN jsonb_build_object('id_evento',ev.id,'operacion',d,'pancake',btrim(p_pancake));
END;
$function$
