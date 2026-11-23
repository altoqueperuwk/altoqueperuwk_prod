BEGIN;
CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_operaciones(p_codigo text, p_dni text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_items jsonb;
  v_dias integer;
  v_codigo text:=nullif(btrim(p_codigo),'');
  v_dni text:=nullif(btrim(p_dni),'');
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
  IF v_codigo IS NULL AND v_dni IS NULL THEN RAISE EXCEPTION 'Ingresa DNI o código de operación'; END IF;
  IF v_codigo IS NOT NULL AND (length(v_codigo)<3 OR length(v_codigo)>100) THEN
    RAISE EXCEPTION 'El código debe tener entre 3 y 100 caracteres';
  END IF;
  IF v_dni IS NOT NULL AND v_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  SELECT COALESCE(NULLIF(configuracion->>'dias_maximos_operacion','')::integer,7)
  INTO v_dias FROM public.tb_compensacion_evento_tipo WHERE codigo='TIKTOK_LIVE';
  IF v_dias IS NULL OR v_dias<0 THEN RAISE EXCEPTION 'La configuración del plazo de TikTok Live no es válida'; END IF;

  SELECT COALESCE(jsonb_agg(q.item ORDER BY q.fecha_deposito DESC,q.id DESC),'[]'::jsonb)
  INTO v_items
  FROM (
    SELECT op.id,op.fecha_deposito_cliente AS fecha_deposito,
      jsonb_build_object(
        'id',op.id,'codigo',op.codigo_operacion_deposito_cliente,'id_cliente',c.id,
        'dni',c.numero_documento,'cliente',c.nombre,
        'servicio',op.tipo_servicio,'monto',op.monto_deposito_cliente,
        'fecha_cliente',c.fecha_registro,'fecha_deposito',op.fecha_deposito_cliente,
        'estado',op.nombre_estado,
        'elegible',upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
          AND op.fecha_deposito_cliente IS NOT NULL
          AND op.fecha_deposito_cliente>=c.fecha_registro
          AND op.fecha_deposito_cliente<=c.fecha_registro+make_interval(days=>v_dias)
          AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)
          AND NOT EXISTS(
            SELECT 1 FROM public.tb_compensacion_evento_referencia er
            JOIN public.tb_compensacion_evento ev ON ev.id=er.id_evento
            JOIN public.tb_compensacion_evento_tipo et ON et.id=ev.id_tipo_evento
            WHERE er.id_operacion=op.id AND et.codigo='TIKTOK_LIVE'
              AND ev.estado_evento NOT IN ('RECHAZADO','ANULADO')
          ),
        'dias_maximos',v_dias,
        'motivo',CASE
          WHEN upper(btrim(coalesce(op.nombre_estado,'')))<>'PAGADO' THEN 'La operación todavía no está pagada'
          WHEN op.fecha_deposito_cliente IS NULL THEN 'La operación no tiene fecha de depósito'
          WHEN op.fecha_deposito_cliente<c.fecha_registro OR op.fecha_deposito_cliente>c.fecha_registro+make_interval(days=>v_dias) THEN format('La operación está fuera del plazo de %s días',v_dias)
          WHEN EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id) THEN 'La operación fue eliminada'
          WHEN EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento ev ON ev.id=er.id_evento JOIN public.tb_compensacion_evento_tipo et ON et.id=ev.id_tipo_evento WHERE er.id_operacion=op.id AND et.codigo='TIKTOK_LIVE' AND ev.estado_evento NOT IN ('RECHAZADO','ANULADO')) THEN 'La operación ya está vinculada a otro registro TikTok'
          ELSE NULL END
      ) AS item
    FROM public.tb_operacion_proceso op
    JOIN public.tb_cliente c ON c.id=op.id_cliente
    WHERE (v_dni IS NULL OR c.numero_documento=v_dni)
      AND (v_codigo IS NULL OR strpos(lower(coalesce(op.codigo_operacion_deposito_cliente,'')),lower(v_codigo))>0)
      AND (v_dni IS NULL OR op.dni_cliente IS NULL OR op.dni_cliente=v_dni)
      AND upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
      AND op.fecha_deposito_cliente IS NOT NULL
    ORDER BY op.fecha_deposito_cliente DESC NULLS LAST,op.id DESC
    LIMIT 10
  ) q;
  RETURN jsonb_build_object('items',v_items);
END;
$function$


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
  v_dias integer;
BEGIN
  SELECT * INTO v_evento FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  SELECT * INTO v_tipo FROM public.tb_compensacion_evento_tipo WHERE id=v_evento.id_tipo_evento;
  IF v_evento.id IS NULL OR v_tipo.codigo<>'TIKTOK_LIVE' THEN RETURN; END IF;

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
    RAISE EXCEPTION 'La operación no tiene fecha de depósito para comprobar el plazo';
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

  v_dias:=COALESCE(NULLIF(v_tipo.configuracion->>'dias_maximos_operacion','')::integer,7);
  IF v_dias<0 THEN RAISE EXCEPTION 'La configuración del plazo de TikTok Live no es válida'; END IF;
  IF v_cliente.fecha_registro IS NULL
     OR v_operacion.fecha_deposito_cliente<v_cliente.fecha_registro
     OR v_operacion.fecha_deposito_cliente>v_cliente.fecha_registro+make_interval(days=>v_dias) THEN
    RAISE EXCEPTION 'La operación debe pagarse dentro de los % días posteriores al registro del cliente',v_dias;
  END IF;
END;
$function$

UPDATE public.tb_compensacion_evento_tipo SET configuracion='{"dias_maximos_operacion":7}'::jsonb WHERE id=21;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb WHERE id=1;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb WHERE id=14;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb WHERE id=49;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb WHERE id=77;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb WHERE id=78;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb WHERE id=79;
UPDATE public.tb_compensacion_regla SET configuracion='{"fuente":"EVIDENCIA","dias_maximos_operacion":7}'::jsonb WHERE id=80;
NOTIFY pgrst,'reload schema';
COMMIT;
