CREATE OR REPLACE FUNCTION public.f_private_compensacion_tiktok_validar(p_id_evento bigint)
 RETURNS void
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_evento public.tb_compensacion_evento%ROWTYPE;
  v_tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  v_cliente public.tb_cliente%ROWTYPE;
  v_operacion public.tb_operacion_proceso%ROWTYPE;
BEGIN
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id=v_evento.id_tipo_evento;
  IF v_evento.id IS NULL OR v_tipo.codigo<>'TIKTOK_LIVE' THEN RETURN; END IF;
  IF v_evento.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS' THEN
    RAISE EXCEPTION 'TikTok Live se evalúa automáticamente por cliente nuevo; no admite aprobación manual';
  END IF;

  IF (SELECT count(*) FROM public.tb_compensacion_evento_referencia
      WHERE id_evento=p_id_evento AND tipo_referencia='CLIENTE' AND id_cliente IS NOT NULL)<>1
     OR (SELECT count(*) FROM public.tb_compensacion_evento_referencia
      WHERE id_evento=p_id_evento AND tipo_referencia='OPERACION' AND id_operacion IS NOT NULL)<>1 THEN
    RAISE EXCEPTION 'TikTok Live requiere vincular exactamente un cliente y una operación';
  END IF;

  SELECT c.* INTO v_cliente
  FROM public.tb_cliente c
  JOIN public.tb_compensacion_evento_referencia r ON r.id_cliente=c.id
  WHERE r.id_evento=p_id_evento AND r.tipo_referencia='CLIENTE';
  SELECT op.* INTO v_operacion
  FROM public.tb_operacion_proceso op
  JOIN public.tb_compensacion_evento_referencia r ON r.id_operacion=op.id
  WHERE r.id_evento=p_id_evento AND r.tipo_referencia='OPERACION';
  IF v_cliente.id IS NULL OR v_operacion.id IS NULL OR v_operacion.id_cliente IS DISTINCT FROM v_cliente.id THEN
    RAISE EXCEPTION 'La operación debe pertenecer al cliente vinculado';
  END IF;
  IF upper(btrim(coalesce(v_operacion.nombre_estado,'')))<>'PAGADO' THEN
    RAISE EXCEPTION 'La operación de TikTok Live debe estar pagada';
  END IF;
  IF v_operacion.fecha_deposito_cliente IS NULL THEN
    RAISE EXCEPTION 'La operación no tiene fecha de depósito';
  END IF;
  IF NOT coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(v_operacion.id)->>'pagada')::boolean,false)
    OR (public.f_private_compensacion_cliente_nuevo_operacion_estado(v_operacion.id)->>'fecha_pago')::timestamptz
      NOT BETWEEN v_cliente.fecha_registro AND v_cliente.fecha_registro+interval '168 hours' THEN
    RAISE EXCEPTION 'TikTok Live requiere una operación final pagada dentro de siete días del registro del cliente';
  END IF;
  IF EXISTS (SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=v_operacion.id) THEN
    RAISE EXCEPTION 'La operación de TikTok Live fue eliminada';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM jsonb_array_elements(v_evento.evidencia) AS evidencia(item)
    JOIN storage.objects objeto
      ON objeto.bucket_id=evidencia.item->>'bucket'
     AND objeto.name=evidencia.item->>'path'
    WHERE evidencia.item->>'tipo'='IMAGEN_TIKTOK'
      AND objeto.bucket_id='compensaciones-tiktok-live'
  ) THEN
    RAISE EXCEPTION 'Adjunta una imagen de evidencia de TikTok Live antes de enviar';
  END IF;

END;
$function$
