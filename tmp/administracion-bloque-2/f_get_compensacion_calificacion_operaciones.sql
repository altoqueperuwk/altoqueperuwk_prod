CREATE OR REPLACE FUNCTION public.f_get_compensacion_calificacion_operaciones(p_id_evento bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; dni text; items jsonb; vinculadas jsonb;
BEGIN
  ctx:=public.f_private_compensacion_evento_validar_alcance(p_id_evento,'CONSULTAR',false);
  SELECT * INTO ev FROM public.tb_compensacion_evento WHERE id=p_id_evento;
  IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento AND categoria='CALIFICACION')
    THEN RAISE EXCEPTION 'El registro no es una calificacion'; END IF;
  dni:=ev.datos->>'cliente_documento';
  IF dni IS NULL OR dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'La calificacion no tiene un DNI valido'; END IF;
  SELECT coalesce(jsonb_agg(r.datos_snapshot||jsonb_build_object('id',r.id_operacion,'vinculada',true) ORDER BY r.id),'[]')
    INTO vinculadas FROM public.tb_compensacion_evento_referencia r WHERE r.id_evento=ev.id AND r.tipo_referencia='OPERACION';
  IF jsonb_array_length(vinculadas)>0 THEN items:=vinculadas;
  ELSE
    SELECT coalesce(jsonb_agg(d||jsonb_build_object('vinculada',false) ORDER BY (d->>'id')::bigint DESC),'[]') INTO items
    FROM public.tb_operacion_proceso o CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(o.id) d
    WHERE o.id_operacion_padre IS NULL AND btrim(o.dni_cliente)=dni AND d->>'dni'=dni AND d IS NOT NULL;
  END IF;
  RETURN jsonb_build_object('items',items,'dni',dni,'guardadas',jsonb_array_length(vinculadas)>0,
    'puede_guardar',ev.estado_evento IN('BORRADOR','PENDIENTE') AND
      NOT EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=ev.periodo_imputacion AND estado_periodo='CERRADO') AND
      (coalesce((ctx->>'es_super_admin')::boolean,false) OR EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint
        AND (id_rol IN(1,2,4) OR (id_rol=3 AND ev.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint)))),
    'pancake',(SELECT identificador_externo FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='PANCAKE' ORDER BY id LIMIT 1));
END;
$function$
