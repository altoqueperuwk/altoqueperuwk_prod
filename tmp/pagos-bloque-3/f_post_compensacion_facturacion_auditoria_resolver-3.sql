CREATE OR REPLACE FUNCTION public.f_post_compensacion_facturacion_auditoria_resolver(p_id bigint, p_decision character varying, p_comentario text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  regla public.tb_compensacion_regla%ROWTYPE; op jsonb; idop bigint; importe numeric; paso integer;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto(CASE WHEN p_decision='APROBADO' THEN 'APROBAR' ELSE 'REVISAR' END);
  IF NOT (ctx->>'es_admin')::boolean THEN RAISE EXCEPTION 'Solo administracion revisa estos reportes'; END IF;
  IF p_decision IS NULL OR p_decision NOT IN('APROBADO','RECHAZADO') OR nullif(btrim(p_comentario),'') IS NULL THEN
    RAISE EXCEPTION 'Decision y justificacion son obligatorias';
  END IF;
  ev:=public.f_private_compensacion_facturacion_auditoria_bloquear(p_id);
  IF ev.id_usuario_registra=(ctx->>'id_usuario')::bigint OR ev.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint THEN
    RAISE EXCEPTION 'La revision debe ser independiente del reportante y beneficiario';
  END IF;
  SELECT * INTO tipo FROM public.tb_compensacion_evento_tipo WHERE id=ev.id_tipo_evento;
  IF p_decision='APROBADO' THEN
    SELECT id_operacion INTO idop FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND tipo_referencia='OPERACION';
    IF idop IS NULL THEN RAISE EXCEPTION 'Vincula una operacion real antes de aprobar'; END IF;
    PERFORM id FROM public.tb_operacion_proceso WHERE id=idop OR id=(SELECT id_operacion_padre FROM public.tb_operacion_proceso WHERE id=idop) ORDER BY id FOR UPDATE;
    op:=public.f_private_compensacion_facturacion_auditoria_operacion(idop,ev.datos->>'cliente_documento');
    IF op IS NULL OR (tipo.codigo='OPERACION_EXTRA' AND (op->>'fecha_registro')::timestamptz<ev.fecha_registro) THEN
      RAISE EXCEPTION 'La operacion ya no acredita el reporte';
    END IF;
    IF tipo.codigo='OPERACION_EXTRA' AND public.f_private_compensacion_facturacion_auditoria_codigo(op->>'codigo')
      IS DISTINCT FROM public.f_private_compensacion_facturacion_auditoria_codigo(ev.datos->>'codigo_externo') THEN
      RAISE EXCEPTION 'El codigo de la operacion debe coincidir con el comprobante externo';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('facturacion:operacion:'||tipo.codigo||':'||idop,0));
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
      WHERE r.id_operacion=idop AND e.id_tipo_evento=tipo.id AND e.id<>ev.id AND e.estado_evento IN('APROBADO','LIQUIDADO')) THEN
      RAISE EXCEPTION 'Operacion ya remunerada por este concepto';
    END IF;
    IF tipo.codigo='OPERACION_EXTRA' AND EXISTS(SELECT 1 FROM public.tb_operacion_proceso previa
      WHERE btrim(previa.dni_cliente)=ev.datos->>'cliente_documento' AND previa.id<>idop
        AND previa.fecha_registro<ev.fecha_registro
        AND public.f_private_compensacion_facturacion_auditoria_codigo(previa.codigo_operacion_deposito_cliente)
          =public.f_private_compensacion_facturacion_auditoria_codigo(ev.datos->>'codigo_externo')
        AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(previa.id)->>'es_final')::boolean,false)
        AND upper(btrim(previa.nombre_estado)) IN('PENDIENTE','PAGADO')
        AND upper(btrim(coalesce(previa.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=previa.id)) THEN
      RAISE EXCEPTION 'El comprobante ya tenia una operacion antes del reporte; requiere regularizacion'; END IF;
    IF ev.criterios_validacion_snapshot->>'politica_tarifa' IS DISTINCT FROM 'REGISTRO_V1'
      OR (ev.criterios_validacion_snapshot->>'id_tipo_evento_registro')::bigint IS DISTINCT FROM tipo.id
      OR (ev.criterios_validacion_snapshot->>'id_beneficiario_registro')::bigint IS DISTINCT FROM ev.id_colaborador_beneficiario THEN
      RAISE EXCEPTION 'Snapshot de tarifa invalido';
    END IF;
    SELECT * INTO regla FROM jsonb_populate_record(NULL::public.tb_compensacion_regla,ev.criterios_validacion_snapshot->'regla_registro');
    IF regla.id IS NULL OR regla.id_concepto IS DISTINCT FROM tipo.id_concepto OR regla.tipo_calculo NOT IN('FIJO','POR_UNIDAD')
      OR regla.monto IS NULL OR regla.monto<0 OR (regla.valor_minimo IS NOT NULL AND regla.valor_minimo>1)
      OR (regla.valor_maximo IS NOT NULL AND regla.valor_maximo<1) THEN RAISE EXCEPTION 'Regla congelada incompatible'; END IF;
    importe:=round(least(regla.monto,coalesce(regla.tope_importe,regla.monto)),2);
  END IF;
  UPDATE public.tb_compensacion_evento SET estado_evento=p_decision,
    id_regla_aplicada=CASE WHEN p_decision='APROBADO' THEN regla.id END,
    base_calculo=CASE WHEN p_decision='APROBADO' THEN 0 END,cantidad=CASE WHEN p_decision='APROBADO' THEN 1 END,
    tarifa_aplicada=CASE WHEN p_decision='APROBADO' THEN regla.monto END,importe_aprobado=importe,
    fecha_actualizacion=now() WHERE id=ev.id;
  SELECT coalesce(max(numero_paso),0)+1 INTO paso FROM public.tb_compensacion_evento_revision WHERE id_evento=ev.id;
  INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
    VALUES(ev.id,paso,'ADMIN_FACTURACION',p_decision,btrim(p_comentario),(ctx->>'id_usuario')::bigint,
      jsonb_build_object('operacion_verificada',op,'importe_aprobado',importe,'pago_ejecutado',false));
  RETURN (SELECT to_jsonb(e) FROM public.tb_compensacion_evento e WHERE e.id=ev.id);
END;
$function$
