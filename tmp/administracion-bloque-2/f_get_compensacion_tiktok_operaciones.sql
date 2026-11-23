CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_operaciones(p_codigo text, p_dni text)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE
  v_contexto jsonb;
  v_items jsonb;
  v_codigo text:=nullif(btrim(p_codigo),'');
  v_dni text:=nullif(btrim(p_dni),'');
BEGIN
  v_contexto:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','CONSULTAR');
  IF v_codigo IS NULL AND v_dni IS NULL THEN RAISE EXCEPTION 'Ingresa DNI o código de operación'; END IF;
  IF v_codigo IS NOT NULL AND (length(v_codigo)<3 OR length(v_codigo)>100) THEN
    RAISE EXCEPTION 'El código debe tener entre 3 y 100 caracteres';
  END IF;
  IF v_dni IS NOT NULL AND v_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 dígitos'; END IF;
  SELECT COALESCE(jsonb_agg(q.item ORDER BY q.fecha_deposito DESC,q.id DESC),'[]'::jsonb)
  INTO v_items
  FROM (
    SELECT op.id,op.fecha_deposito_cliente AS fecha_deposito,
      jsonb_build_object(
        'id',op.id,'codigo',op.codigo_operacion_deposito_cliente,'id_cliente',c.id,
        'dni',c.numero_documento,'cliente',c.nombre,
        'servicio',op.tipo_servicio,'monto',op.monto_deposito_cliente,
        'fecha_deposito',op.fecha_deposito_cliente,
        'estado',op.nombre_estado,
        'elegible',upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
          AND op.fecha_deposito_cliente IS NOT NULL
          AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean,false)
          AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
          AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada x WHERE x.id_operacion_proceso=op.id)
          AND NOT EXISTS(
            SELECT 1 FROM public.tb_compensacion_evento_referencia er
            JOIN public.tb_compensacion_evento ev ON ev.id=er.id_evento
            JOIN public.tb_compensacion_evento_tipo et ON et.id=ev.id_tipo_evento
            WHERE er.id_operacion=op.id AND et.codigo='TIKTOK_LIVE'
              AND ev.estado_evento NOT IN ('RECHAZADO','ANULADO')
          ),
        'motivo',CASE
          WHEN upper(btrim(coalesce(op.nombre_estado,'')))<>'PAGADO' THEN 'La operación todavía no está pagada'
          WHEN op.fecha_deposito_cliente IS NULL THEN 'La operación no tiene fecha de depósito'
          WHEN NOT coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'pagada')::boolean,false)
            OR (public.f_private_compensacion_cliente_nuevo_operacion_estado(op.id)->>'fecha_pago')::timestamptz NOT BETWEEN c.fecha_registro AND c.fecha_registro+interval '168 hours'
            THEN 'La operación final debe pagarse dentro de siete días del registro del cliente'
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
