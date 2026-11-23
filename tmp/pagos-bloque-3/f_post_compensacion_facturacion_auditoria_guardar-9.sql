CREATE OR REPLACE FUNCTION public.f_post_compensacion_facturacion_auditoria_guardar(p_tipo character varying, p_dni character varying, p_codigo_externo character varying, p_evidencia character varying, p_descripcion text, p_error character varying DEFAULT NULL::character varying, p_id_operacion bigint DEFAULT NULL::bigint, p_id bigint DEFAULT NULL::bigint, p_clave uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE ctx jsonb; ev public.tb_compensacion_evento%ROWTYPE; tipo public.tb_compensacion_evento_tipo%ROWTYPE;
  op jsonb; snap jsonb; asig public.tb_compensacion_asignacion%ROWTYPE;
  actor bigint; col bigint; mes date; instante timestamptz:=statement_timestamp(); clave text; datos_reporte jsonb;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto(CASE WHEN p_id IS NULL THEN 'REGISTRAR' ELSE 'EDITAR' END);
  actor:=(ctx->>'id_usuario')::bigint; col:=(ctx->>'id_colaborador')::bigint;
  IF p_tipo IS NULL OR p_tipo NOT IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA') OR p_dni IS NULL OR p_dni !~ '^[0-9]{8}$'
    OR nullif(btrim(p_descripcion),'') IS NULL OR length(p_descripcion)>4000
    OR nullif(btrim(p_evidencia),'') IS NULL OR length(p_evidencia)>2000 THEN
    RAISE EXCEPTION 'Tipo, DNI, descripcion y evidencia son obligatorios';
  END IF;
  IF p_tipo='DETECCION_ERROR_PAGO' AND (p_error IS NULL OR p_error NOT IN('MONTO','CUENTA') OR p_id_operacion IS NULL) THEN
    RAISE EXCEPTION 'Selecciona error de monto/cuenta y una operacion real';
  END IF;
  IF p_tipo='OPERACION_EXTRA' AND (public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo_externo) IS NULL OR length(p_codigo_externo)>200) THEN
    RAISE EXCEPTION 'Operacion extra requiere codigo del comprobante externo';
  END IF;
  SELECT t.* INTO tipo FROM public.tb_compensacion_evento_tipo t JOIN public.tb_estado e ON e.id=t.id_estado
  WHERE t.codigo=p_tipo AND t.categoria='AUDITORIA_PAGO' AND upper(btrim(e.nombre))='ACTIVO';
  IF tipo.id_concepto IS NULL THEN RAISE EXCEPTION 'Tipo o concepto no configurado'; END IF;
  IF p_id IS NULL THEN
    IF (ctx->>'es_admin')::boolean THEN RAISE EXCEPTION 'El reporte debe registrarlo Facturacion en su propio nombre'; END IF;
    IF p_clave IS NULL THEN RAISE EXCEPTION 'Falta clave de registro'; END IF;
    clave:='FACTURACION_AUDITORIA:'||actor||':'||p_clave;
    PERFORM pg_advisory_xact_lock(hashtextextended(clave,0));
    SELECT * INTO ev FROM public.tb_compensacion_evento WHERE fuente='MANUAL' AND clave_origen=clave;
    IF ev.id IS NOT NULL THEN
      IF ev.datos->'solicitud' IS DISTINCT FROM jsonb_build_object('tipo',p_tipo,'dni',p_dni,'codigo',btrim(p_codigo_externo),
        'evidencia',btrim(p_evidencia),'descripcion',btrim(p_descripcion),'error',p_error,'operacion',p_id_operacion) THEN
        RAISE EXCEPTION 'La clave ya corresponde a otro reporte';
      END IF;
      RETURN to_jsonb(ev);
    END IF;
    mes:=date_trunc('month',instante AT TIME ZONE 'America/Lima')::date;
    PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=mes ORDER BY id FOR UPDATE;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=mes AND estado_periodo='CERRADO') THEN RAISE EXCEPTION 'Periodo cerrado'; END IF;
    SELECT * INTO asig FROM public.tb_compensacion_asignacion WHERE id=(ctx->>'id_asignacion')::bigint;
    snap:=public.f_private_compensacion_evento_tarifa_registro(tipo.id,col,instante);
    IF (snap->>'id_asignacion_registro')::bigint IS DISTINCT FROM asig.id THEN RAISE EXCEPTION 'La tarifa requiere la asignacion vigente de Facturacion'; END IF;
    IF snap#>>'{regla_registro,tipo_calculo}' NOT IN('FIJO','POR_UNIDAD') THEN RAISE EXCEPTION 'Tarifa de auditoria incompatible'; END IF;
    datos_reporte:=jsonb_build_object('flujo','FACTURACION_AUDITORIA_V1','cliente_documento',p_dni,'codigo_externo',btrim(p_codigo_externo),
      'error',p_error,'solicitud',jsonb_build_object('tipo',p_tipo,'dni',p_dni,'codigo',btrim(p_codigo_externo),
        'evidencia',btrim(p_evidencia),'descripcion',btrim(p_descripcion),'error',p_error,'operacion',p_id_operacion));
    IF p_tipo='OPERACION_EXTRA' THEN
      PERFORM pg_advisory_xact_lock(hashtextextended('facturacion:externo:'||p_dni||':'||public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo_externo),0));
      IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
        AND e.datos->>'cliente_documento'=p_dni
        AND public.f_private_compensacion_facturacion_auditoria_codigo(e.datos->>'codigo_externo')=public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo_externo)
        AND e.estado_evento NOT IN('RECHAZADO','ANULADO')) THEN RAISE EXCEPTION 'Comprobante ya reportado'; END IF;
      IF p_id_operacion IS NOT NULL THEN RAISE EXCEPTION 'Reporta la operacion extra antes de ingresarla al sistema'; END IF;
      IF EXISTS(SELECT 1 FROM public.tb_operacion_proceso o
        WHERE btrim(o.dni_cliente)=p_dni
          AND public.f_private_compensacion_facturacion_auditoria_codigo(o.codigo_operacion_deposito_cliente)=public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo_externo)
          AND coalesce((public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id)->>'es_final')::boolean,false)
          AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
          AND upper(btrim(coalesce(o.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
          AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=o.id)) THEN
        RAISE EXCEPTION 'El comprobante ya tiene una operacion real registrada; no es operacion extra';
      END IF;
    END IF;
    INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,
      fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,criterios_validacion_snapshot,
      estado_evento,id_usuario_registra,fecha_registro)
    VALUES(tipo.id,col,asig.id_sucursal,instante,mes,'MANUAL',clave,tipo.nombre,btrim(p_descripcion),datos_reporte,
      jsonb_build_array(jsonb_build_object('evidencia',btrim(p_evidencia),'codigo_externo',btrim(p_codigo_externo),'fecha',instante)),
      snap,'PENDIENTE',actor,instante) RETURNING * INTO ev;
    INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,id_usuario_revisor)
      VALUES(ev.id,1,'FACTURACION_REGISTRO','ENVIADO',actor);
  ELSE
    ev:=public.f_private_compensacion_facturacion_auditoria_bloquear(p_id);
    IF NOT (ctx->>'es_admin')::boolean AND (ev.id_usuario_registra<>actor OR ev.id_colaborador_beneficiario IS DISTINCT FROM col) THEN
      RAISE EXCEPTION 'Solo puedes editar tus reportes';
    END IF;
    IF ev.id_tipo_evento<>tipo.id OR ev.datos->>'cliente_documento' IS DISTINCT FROM p_dni
      OR ev.datos->>'codigo_externo' IS DISTINCT FROM btrim(p_codigo_externo)
      OR ev.evidencia->0->>'evidencia' IS DISTINCT FROM btrim(p_evidencia)
      OR ev.datos->>'error' IS DISTINCT FROM p_error THEN RAISE EXCEPTION 'La identidad y evidencia inicial son inmutables'; END IF;
    IF (ctx->>'es_admin')::boolean AND ev.descripcion IS DISTINCT FROM btrim(p_descripcion) THEN
      RAISE EXCEPTION 'Administracion vincula y revisa; no reescribe la declaracion';
    END IF;
    UPDATE public.tb_compensacion_evento SET descripcion=btrim(p_descripcion),fecha_actualizacion=now() WHERE id=ev.id;
  END IF;
  IF p_id_operacion IS NOT NULL THEN
    -- Bloquear operacion y raiz antes de releer su estado real.
    PERFORM id FROM public.tb_operacion_proceso WHERE id=p_id_operacion OR id=(SELECT id_operacion_padre FROM public.tb_operacion_proceso WHERE id=p_id_operacion) ORDER BY id FOR UPDATE;
    op:=public.f_private_compensacion_facturacion_auditoria_operacion(p_id_operacion,p_dni);
    IF op IS NULL THEN RAISE EXCEPTION 'Operacion inexistente, intermedia o de otro cliente'; END IF;
    IF p_tipo='OPERACION_EXTRA' AND (op->>'fecha_registro')::timestamptz<ev.fecha_registro THEN
      RAISE EXCEPTION 'La operacion extra debe registrarse despues del reporte';
    END IF;
    IF p_tipo='OPERACION_EXTRA' AND public.f_private_compensacion_facturacion_auditoria_codigo(op->>'codigo')
      IS DISTINCT FROM public.f_private_compensacion_facturacion_auditoria_codigo(ev.datos->>'codigo_externo') THEN
      RAISE EXCEPTION 'El codigo de la operacion debe coincidir con el comprobante externo';
    END IF;
    PERFORM pg_advisory_xact_lock(hashtextextended('facturacion:operacion:'||p_tipo||':'||p_id_operacion,0));
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia r JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
      WHERE r.id_operacion=p_id_operacion AND e.id_tipo_evento=tipo.id AND e.id<>ev.id
      AND e.estado_evento NOT IN('RECHAZADO','ANULADO')) THEN RAISE EXCEPTION 'Operacion ya reportada para este concepto'; END IF;
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia WHERE id_evento=ev.id AND id_operacion IS NOT NULL AND id_operacion<>p_id_operacion) THEN
      RAISE EXCEPTION 'La operacion vinculada no se puede sustituir';
    END IF;
    INSERT INTO public.tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_cliente,id_operacion,datos_snapshot,id_usuario)
      VALUES(ev.id,'OPERACION',(op->>'id_cliente')::bigint,p_id_operacion,op,actor) ON CONFLICT DO NOTHING;
    UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('operacion',op,
      'momento_reporte',CASE WHEN p_tipo='OPERACION_EXTRA' THEN 'ANTES_REGISTRO' WHEN (op->>'pagada')::boolean THEN 'DESPUES_PAGO' ELSE 'ANTES_PAGO' END),
      fecha_actualizacion=now() WHERE id=ev.id AND NOT (datos ? 'operacion');
  END IF;
  RETURN (SELECT to_jsonb(e) FROM public.tb_compensacion_evento e WHERE e.id=ev.id);
END;
$function$
