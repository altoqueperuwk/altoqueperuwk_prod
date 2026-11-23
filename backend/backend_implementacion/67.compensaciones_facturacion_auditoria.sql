-- Facturacion: recompensas independientes por deteccion y operacion extra.
-- Dependencias: 17,18,20 (AUDITORIA PROPIO rol 5 / GLOBAL administracion),27,57.
-- Solo definiciones y ACL. No semillas, DDL de tablas, sanciones ni pagos.
-- Integracion 30: UNION ALL del helper detalles(p_id_periodo,p_id_colaborador).

CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_contexto(p_accion varchar)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE ctx jsonb; rol bigint; asignacion bigint; admin boolean;
BEGIN
  ctx:=public.f_private_compensacion_contexto('AUDITORIA',p_accion);
  SELECT id_rol INTO rol FROM public.tb_usuario WHERE id=(ctx->>'id_usuario')::bigint;
  admin:=rol=1 OR coalesce((ctx->>'es_super_admin')::boolean,false);
  IF admin THEN
    IF ctx->>'alcance'<>'GLOBAL' THEN RAISE EXCEPTION 'Administracion requiere alcance global'; END IF;
  ELSE
    IF rol IS DISTINCT FROM 5 OR ctx->>'alcance' IS DISTINCT FROM 'PROPIO'
      OR p_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR') THEN
      RAISE EXCEPTION 'Solo Facturacion registra sus reportes; solo administracion los revisa';
    END IF;
    SELECT a.id INTO asignacion FROM public.tb_compensacion_asignacion a
    JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='FACTURACION'
    JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
    JOIN public.tb_estado ec ON ec.id=ca.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
    WHERE a.id_colaborador=(ctx->>'id_colaborador')::bigint
      AND a.fecha_inicio<=(statement_timestamp() AT TIME ZONE 'America/Lima')::date
      AND (a.fecha_fin IS NULL OR a.fecha_fin>=(statement_timestamp() AT TIME ZONE 'America/Lima')::date)
    ORDER BY a.fecha_inicio DESC,a.id DESC LIMIT 1;
    IF asignacion IS NULL THEN RAISE EXCEPTION 'Facturacion requiere una asignacion vigente y activa'; END IF;
  END IF;
  RETURN ctx||jsonb_build_object('es_admin',admin,'puede_registrar',rol=5 AND NOT admin,'id_asignacion',asignacion);
END;
$$;

-- El comprobante externo debe portar el codigo que luego ingresara Operaciones
-- en codigo_operacion_deposito_cliente. No se admiten identificadores sustitutos.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_codigo(p_codigo text)
RETURNS text LANGUAGE sql IMMUTABLE SET search_path=pg_catalog AS $$
  SELECT nullif(upper(regexp_replace(btrim(coalesce(p_codigo,'')),'[[:space:]]+','','g')),'');
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_facturacion_auditoria_contexto()
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
  SELECT public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR');
$$;

-- Unicamente hojas reales; excluye solicitudes/retornos y cuotas de planes.
-- No normaliza un id intermedio hacia otra operacion: el id elegido debe ser real.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_operacion(p_id bigint,p_dni varchar)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
  SELECT jsonb_build_object('id',o.id,'id_cliente',o.id_cliente,'dni',btrim(o.dni_cliente),
    'cliente',o.nombre_cliente,'codigo',o.codigo_operacion_deposito_cliente,
    'monto',o.monto_deposito_cliente,'estado',s->>'estado','pagada',(s->>'pagada')::boolean,
    'fecha_registro',o.fecha_registro,'fecha_pago',s->>'fecha_pago','servicio',o.tipo_servicio)
  FROM public.tb_operacion_proceso o
  CROSS JOIN LATERAL public.f_private_compensacion_cliente_nuevo_operacion_estado(o.id) s
  CROSS JOIN LATERAL public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR') ctx
  WHERE o.id=p_id AND btrim(o.dni_cliente)=p_dni AND o.id_cliente IS NOT NULL
    AND (coalesce((ctx->>'es_admin')::boolean,false) OR EXISTS(
      SELECT 1 FROM public.tb_permiso_usuario pu JOIN public.tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
      JOIN public.tb_estado eu ON eu.id=pu.id_estado AND upper(btrim(eu.nombre))='ACTIVO'
      JOIN public.tb_estado em ON em.id=pm.id_estado AND upper(btrim(em.nombre))='ACTIVO'
      WHERE pu.id_usuario=(ctx->>'id_usuario')::bigint
        AND pm.ruta='/operaciones/'||CASE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
          CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda'
            WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
            WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END)))
          WHEN 'safetypay' THEN 'interbank' WHEN 'link_pago' THEN 'linkpago'
          ELSE lower(btrim(coalesce(nullif(o.ruta_destino,''),nullif(o.ruta_origen,''),
            CASE WHEN upper(o.tipo_servicio) LIKE '%DEUDA%' THEN 'pagodeuda'
              WHEN upper(o.tipo_servicio) LIKE '%POS%' THEN 'pos'
              WHEN upper(o.tipo_servicio) LIKE '%LINK%' THEN 'linkpago' END))) END
    ))
    AND coalesce((s->>'es_final')::boolean,false)
    AND upper(btrim(o.nombre_estado)) IN('PENDIENTE','PAGADO')
    AND upper(btrim(coalesce(o.tipo_flujo_pago_deuda,''))) NOT IN('SOLICITUD','RETORNO','RETORNO_DIRECTO')
    AND upper(coalesce(o.tipo_servicio,'')) NOT LIKE '%CUOTA%'
    AND upper(coalesce(o.tipo_servicio,'')) NOT LIKE '%PLAN%'
    AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso h WHERE h.id_operacion_padre=o.id)
    AND EXISTS(SELECT 1 FROM public.tb_cliente c WHERE c.id=o.id_cliente AND btrim(c.numero_documento)=p_dni);
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_facturacion_auditoria_operaciones(p_dni varchar)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE ctx jsonb; items jsonb;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR');
  IF p_dni IS NULL OR p_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;
  SELECT coalesce(jsonb_agg(q.d ORDER BY q.fecha_registro DESC,q.id DESC),'[]'::jsonb) INTO items FROM (
    SELECT o.id,o.fecha_registro,d FROM public.tb_operacion_proceso o
    CROSS JOIN LATERAL public.f_private_compensacion_facturacion_auditoria_operacion(o.id,p_dni) d
    WHERE btrim(o.dni_cliente)=p_dni AND d IS NOT NULL
    ORDER BY o.fecha_registro DESC,o.id DESC LIMIT 100
  ) q;
  RETURN jsonb_build_object('dni',p_dni,'items',items,'limite',100);
END;
$$;

-- Periodo antes de evento: mismo orden de locks que cierres.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_bloquear(p_id bigint)
RETURNS public.tb_compensacion_evento LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE ev public.tb_compensacion_evento%ROWTYPE; mes date;
BEGIN
  SELECT periodo_imputacion INTO mes FROM public.tb_compensacion_evento WHERE id=p_id;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=mes ORDER BY id FOR UPDATE;
  SELECT e.* INTO ev FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
  WHERE e.id=p_id AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
    AND t.categoria='AUDITORIA_PAGO' AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA') FOR UPDATE OF e;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Reporte inexistente'; END IF;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN RAISE EXCEPTION 'El periodo cambio; vuelve a intentar'; END IF;
  IF ev.estado_evento<>'PENDIENTE' THEN RAISE EXCEPTION 'Solo se modifican reportes pendientes'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=mes AND estado_periodo='CERRADO') THEN
    RAISE EXCEPTION 'El periodo esta cerrado';
  END IF;
  RETURN ev;
END;
$$;

-- DNI/tipo/evidencia/codigo son inmutables: acreditan la deteccion inicial.
-- Editar permite precisar descripcion y, en EXTRA, vincular una unica operacion.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_facturacion_auditoria_guardar(
  p_tipo varchar,p_dni varchar,p_codigo_externo varchar,p_evidencia varchar,p_descripcion text,
  p_error varchar DEFAULT NULL,p_id_operacion bigint DEFAULT NULL,p_id bigint DEFAULT NULL,p_clave uuid DEFAULT NULL
)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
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
          AND public.f_private_compensacion_facturacion_auditoria_operacion(o.id,p_dni) IS NOT NULL) THEN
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
$$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_facturacion_auditoria(
  p_desde date,p_hasta date,p_estado varchar DEFAULT NULL,p_dni varchar DEFAULT NULL,p_pagina integer DEFAULT 1,p_tamano integer DEFAULT 20
)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE ctx jsonb; resultado jsonb;
BEGIN
  ctx:=public.f_private_compensacion_facturacion_auditoria_contexto('CONSULTAR');
  IF p_desde IS NULL OR p_hasta IS NULL OR p_hasta<p_desde OR p_hasta-p_desde>366 THEN RAISE EXCEPTION 'Rango de fechas invalido (maximo 366 dias)'; END IF;
  IF p_dni IS NOT NULL AND p_dni !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'DNI invalido'; END IF;
  WITH base AS (
    SELECT e.*,t.codigo tipo,c.nombre_completo beneficiario,
      coalesce(e.datos->'operacion'->>'cliente','Sin operacion vinculada') cliente,
      (SELECT jsonb_agg(to_jsonb(r) ORDER BY r.numero_paso) FROM public.tb_compensacion_evento_revision r WHERE r.id_evento=e.id) revisiones
    FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
    JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario
    WHERE e.datos->>'flujo'='FACTURACION_AUDITORIA_V1' AND t.categoria='AUDITORIA_PAGO'
      AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA')
      AND ((ctx->>'es_admin')::boolean OR (e.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint AND e.id_usuario_registra=(ctx->>'id_usuario')::bigint))
      AND e.fecha_evento>=(p_desde::timestamp AT TIME ZONE 'America/Lima') AND e.fecha_evento<((p_hasta+1)::timestamp AT TIME ZONE 'America/Lima')
      AND (p_estado IS NULL OR e.estado_evento=p_estado) AND (p_dni IS NULL OR e.datos->>'cliente_documento'=p_dni)
  ), pag AS (SELECT * FROM base ORDER BY fecha_evento DESC,id DESC
    LIMIT least(greatest(coalesce(p_tamano,20),1),100) OFFSET (greatest(coalesce(p_pagina,1),1)-1)*least(greatest(coalesce(p_tamano,20),1),100))
  SELECT jsonb_build_object('items',coalesce((SELECT jsonb_agg(to_jsonb(pag) ORDER BY fecha_evento DESC,id DESC) FROM pag),'[]'::jsonb),
    'total',(SELECT count(*) FROM base),'pendientes',(SELECT count(*) FROM base WHERE estado_evento='PENDIENTE'),
    'aprobado',(SELECT coalesce(sum(importe_aprobado),0) FROM base WHERE estado_evento IN('APROBADO','LIQUIDADO'))) INTO resultado;
  RETURN resultado;
END;
$$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_facturacion_auditoria_resolver(p_id bigint,p_decision varchar,p_comentario text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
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
$$;

-- Contrato identico a las lineas de 30: solo APROBADO, no LIQUIDADO.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_detalles(p_id_periodo bigint,p_id_colaborador bigint)
RETURNS SETOF jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=pg_catalog,public AS $$
  SELECT jsonb_build_object('id_asignacion',(e.criterios_validacion_snapshot->>'id_asignacion_registro')::bigint,
    'id_plan_version',(e.criterios_validacion_snapshot#>>'{regla_registro,id_plan_version}')::bigint,
    'fecha_inicio_tramo',NULL,'fecha_fin_tramo',NULL,'id_concepto',c.id,'id_regla',e.id_regla_aplicada,
    'tipo_origen','EVENTO','clave_origen','EVENTO:'||e.id,'id_evento',e.id,'id_jornada',NULL,
    'id_operacion',(e.datos->'operacion'->>'id')::bigint,'id_excepcion',NULL,
    'concepto_codigo',c.codigo,'concepto_nombre',c.nombre,'categoria',c.categoria,'naturaleza',c.naturaleza,
    'regla_snapshot',e.criterios_validacion_snapshot,'formula_snapshot','importe aprobado del evento',
    'base_calculo',e.base_calculo,'cantidad',e.cantidad,'tarifa',e.tarifa_aplicada,'importe',e.importe_aprobado,
    'datos_origen',jsonb_build_object('id_evento',e.id,'tipo_evento',t.codigo,'categoria_evento',t.categoria,
      'fecha_evento',e.fecha_evento,'evidencia',e.evidencia,'flujo','FACTURACION_AUDITORIA_V1'))
  FROM public.tb_compensacion_periodo p JOIN public.tb_compensacion_evento e ON e.periodo_imputacion=p.periodo
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
  JOIN public.tb_compensacion_concepto c ON c.id=t.id_concepto
  WHERE p.id=p_id_periodo AND e.id_colaborador_beneficiario=p_id_colaborador AND e.estado_evento='APROBADO'
    AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1' AND t.categoria='AUDITORIA_PAGO'
    AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA');
$$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_facturacion_auditoria_contexto(varchar),
  public.f_private_compensacion_facturacion_auditoria_codigo(text),
  public.f_private_compensacion_facturacion_auditoria_operacion(bigint,varchar),
  public.f_private_compensacion_facturacion_auditoria_bloquear(bigint),
  public.f_private_compensacion_facturacion_auditoria_detalles(bigint,bigint) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_get_compensacion_facturacion_auditoria_contexto(),
  public.f_get_compensacion_facturacion_auditoria_operaciones(varchar),
  public.f_get_compensacion_facturacion_auditoria(date,date,varchar,varchar,integer,integer),
  public.f_post_compensacion_facturacion_auditoria_guardar(varchar,varchar,varchar,varchar,text,varchar,bigint,bigint,uuid),
  public.f_post_compensacion_facturacion_auditoria_resolver(bigint,varchar,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_facturacion_auditoria_contexto(),
  public.f_get_compensacion_facturacion_auditoria_operaciones(varchar),
  public.f_get_compensacion_facturacion_auditoria(date,date,varchar,varchar,integer,integer),
  public.f_post_compensacion_facturacion_auditoria_guardar(varchar,varchar,varchar,varchar,text,varchar,bigint,bigint,uuid),
  public.f_post_compensacion_facturacion_auditoria_resolver(bigint,varchar,text) TO authenticated;

SELECT 'DROP FUNCTION IF EXISTS ' ||
       n.nspname || '.' ||
       p.proname || '(' ||
       pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE p.proname IN ('f_private_compensacion_facturacion_auditoria_contexto','f_get_compensacion_facturacion_auditoria_contexto',
  'f_private_compensacion_facturacion_auditoria_codigo',
  'f_private_compensacion_facturacion_auditoria_operacion','f_get_compensacion_facturacion_auditoria_operaciones',
  'f_private_compensacion_facturacion_auditoria_bloquear','f_post_compensacion_facturacion_auditoria_guardar',
  'f_get_compensacion_facturacion_auditoria','f_post_compensacion_facturacion_auditoria_resolver',
  'f_private_compensacion_facturacion_auditoria_detalles')
ORDER BY n.nspname, p.proname;
