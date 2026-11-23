CREATE OR REPLACE FUNCTION public.f_post_tb_pago_deuda_solicitud(p_id_usuario bigint, p_dni_cliente character varying, p_nombre_cliente character varying, p_id_banco_cliente bigint, p_nombre_banco_cliente character varying, p_monto_deposito_cliente numeric, p_id_comunidad bigint DEFAULT NULL::bigint, p_celular_cliente character varying DEFAULT NULL::character varying, p_id_operacion bigint DEFAULT NULL::bigint, p_id_usuario_gestor bigint DEFAULT NULL::bigint, p_nombre_usuario_gestor character varying DEFAULT NULL::character varying, p_id_usuario_solicitud bigint DEFAULT NULL::bigint, p_nombre_usuario_solicitud character varying DEFAULT NULL::character varying, p_ruta_origen character varying DEFAULT NULL::character varying, p_ruta_destino character varying DEFAULT NULL::character varying, p_comision_servicio_manual numeric DEFAULT NULL::numeric, p_tipo_documento_cliente bigint DEFAULT NULL::bigint, p_id_empresa_destino bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_regla record;
  v_cliente_id bigint;
  v_cliente_nombre character varying;
  v_dni_parseado character varying;
  v_tipo_doc character varying;
  v_tipo_documento bigint;
  v_celular_cliente bigint;
  v_estado_pendiente_id bigint;
  v_estado_pendiente_nombre character varying;
  v_username character varying;
  v_codigo_servicio_id bigint;
  v_codigo_servicio_nombre character varying;
  v_codigo_operacion character varying;
  v_root_id bigint;
  v_child_id bigint;
  v_calc_serv jsonb;
  v_calc_sal jsonb;
  v_result jsonb;
  v_nombre_usuario_gestor character varying;
  v_nombre_usuario_solicitud character varying;
  v_ruta_banco character varying;
  v_cuenta_salida record;
  v_existing record;
  v_comunidad_id bigint;
  v_comunidad_nombre character varying;
  v_comision_servicio_final numeric;
  v_monto_minimo_deposito_final numeric;
  v_cuenta_comision record;
BEGIN
  p_monto_deposito_cliente := ROUND(COALESCE(p_monto_deposito_cliente, 0)::numeric, 2);

  IF p_tipo_documento_cliente IS NOT NULL THEN
    IF p_tipo_documento_cliente NOT IN (1, 2) THEN
      RETURN jsonb_build_object('error', 'Tipo de documento invalido.');
    END IF;

    v_tipo_documento := p_tipo_documento_cliente;
    v_dni_parseado := REGEXP_REPLACE(COALESCE(p_dni_cliente, ''), '[^0-9]', '', 'g');

    IF v_tipo_documento = 1 AND LENGTH(v_dni_parseado) <> 8 THEN
      RETURN jsonb_build_object('error', 'El DNI debe tener exactamente 8 dígitos.');
    END IF;

    IF v_tipo_documento = 2 AND LENGTH(v_dni_parseado) <> 9 THEN
      RETURN jsonb_build_object('error', 'El CE debe tener exactamente 9 dígitos.');
    END IF;
  ELSE
    SELECT valor, tipo
    INTO v_dni_parseado, v_tipo_doc
    FROM public.f_get_tb_parse_documento(p_dni_cliente);

    v_tipo_documento := public.f_get_tb_documento_tipo_codigo(v_tipo_doc);
  END IF;

  v_celular_cliente := NULLIF(REGEXP_REPLACE(COALESCE(p_celular_cliente, ''), '[^0-9]', '', 'g'), '')::bigint;

  SELECT id, nombre
  INTO v_cliente_id, v_cliente_nombre
  FROM public.tb_cliente
  WHERE tipo_documento = v_tipo_documento
    AND numero_documento = v_dni_parseado
  LIMIT 1;

  IF v_cliente_id IS NULL THEN
    SELECT x.id, x.nombre
    INTO v_cliente_id, v_cliente_nombre
    FROM jsonb_to_record(
      public.f_post_tb_cliente(
        p_tipo_documento := v_tipo_documento,
        p_numero_documento := v_dni_parseado,
        p_nombre := p_nombre_cliente,
        p_celular := v_celular_cliente,
        p_id_comunidad := p_id_comunidad,
        p_id_estado := (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1),
        p_id_usuario := p_id_usuario
      )
    ) AS x(id bigint, nombre character varying);
  ELSIF NULLIF(BTRIM(COALESCE(p_nombre_cliente, '')), '') IS NOT NULL
     OR NULLIF(BTRIM(COALESCE(p_celular_cliente, '')), '') IS NOT NULL THEN
    PERFORM public.f_patch_tb_cliente(
      p_id := v_cliente_id,
      p_nombre := NULLIF(BTRIM(COALESCE(p_nombre_cliente, '')), ''),
      p_celular := v_celular_cliente,
      p_id_usuario := p_id_usuario
    );
    v_cliente_nombre := COALESCE(NULLIF(BTRIM(COALESCE(p_nombre_cliente, '')), ''), v_cliente_nombre);
  END IF;

  SELECT cs.id, cs.nombre
  INTO v_codigo_servicio_id, v_codigo_servicio_nombre
  FROM public.tb_codigo_servicio cs
  WHERE UPPER(COALESCE(cs.nombre, '')) LIKE '%PAGO%DEUDA%'
  ORDER BY cs.id
  LIMIT 1;

  IF v_codigo_servicio_id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro el servicio Pago Deuda.');
  END IF;

  SELECT r.*
  INTO v_regla
  FROM public.tb_reglas_efectivizacion r
  WHERE r.id_codigo_servicio = v_codigo_servicio_id
    AND r.id_banco = p_id_banco_cliente
    AND r.id_estado = (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1)
  ORDER BY r.id
  LIMIT 1;

  IF v_regla.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro una regla activa de Pago Deuda para el banco seleccionado.');
  END IF;

  IF p_comision_servicio_manual IS NOT NULL AND p_comision_servicio_manual < 0 THEN
    RETURN jsonb_build_object('error', 'La comision especial debe ser mayor o igual a 0.');
  END IF;

  v_comision_servicio_final := COALESCE(p_comision_servicio_manual, v_regla.comision_servicio);
  v_monto_minimo_deposito_final := CASE
    WHEN p_comision_servicio_manual IS NOT NULL THEN 0
    ELSE v_regla.monto_minimo_deposito_servicio
  END;

  v_comunidad_id := COALESCE(p_id_comunidad, v_regla.id_comunidad);

  SELECT nombre
  INTO v_comunidad_nombre
  FROM public.tb_comunidad
  WHERE id = v_comunidad_id
  LIMIT 1;

  SELECT id, nombre
  INTO v_estado_pendiente_id, v_estado_pendiente_nombre
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'PENDIENTE'
  LIMIT 1;

  SELECT username
  INTO v_username
  FROM public.tb_usuario
  WHERE id = p_id_usuario;

  v_username := COALESCE(v_username, 'Sistema');

  IF p_id_usuario_gestor IS NOT NULL AND p_nombre_usuario_gestor IS NULL THEN
    SELECT username
    INTO v_nombre_usuario_gestor
    FROM public.tb_usuario
    WHERE id = p_id_usuario_gestor;
  ELSE
    v_nombre_usuario_gestor := p_nombre_usuario_gestor;
  END IF;

  IF p_id_usuario_solicitud IS NOT NULL AND p_nombre_usuario_solicitud IS NULL THEN
    SELECT username
    INTO v_nombre_usuario_solicitud
    FROM public.tb_usuario
    WHERE id = p_id_usuario_solicitud;
  ELSE
    v_nombre_usuario_solicitud := p_nombre_usuario_solicitud;
  END IF;

  SELECT rc.ruta
  INTO v_ruta_banco
  FROM public.tb_ruta_operacion_caja rc
  JOIN public.tb_empresa e ON e.id = rc.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = rc.id_empresa_cuenta_bancaria
  WHERE rc.id_estado = 1
    AND ecb.id_estado = 1
    AND ecb.id_banco = p_id_banco_cliente
    AND e.id_estado = 1
    -- SafetyPay es una ruta de recaudacion y no atiende solicitudes de Pago Deuda.
    AND LOWER(COALESCE(rc.ruta, '')) <> 'safetypay'
    AND (p_id_empresa_destino IS NULL OR rc.id_empresa = p_id_empresa_destino)
  ORDER BY rc.flag_caja_ingreso_principal DESC, e.nombre ASC, rc.id ASC
  LIMIT 1;

  IF p_id_empresa_destino IS NOT NULL AND v_ruta_banco IS NULL THEN
    RETURN jsonb_build_object(
      'error', 'La empresa seleccionada no tiene una cuenta operativa activa para el banco solicitado.'
    );
  END IF;

  v_ruta_banco := COALESCE(
    v_ruta_banco,
    p_ruta_destino,
    lower(regexp_replace(COALESCE(p_nombre_banco_cliente, ''), '\s+', '', 'g'))
  );

  SELECT
    rc.ruta,
    rc.id_empresa,
    e.nombre AS nombre_empresa,
    rc.id_empresa_cuenta_bancaria,
    ecb.id_banco,
    b.nombre AS nombre_banco,
    ecb.comision_itf_ingreso_salida,
    ecb.comision_transf_banco_salida,
    ecb.comision_transf_inter_banco_salida
  INTO v_cuenta_salida
  FROM public.tb_ruta_operacion_caja rc
  JOIN public.tb_empresa e ON e.id = rc.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = rc.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE rc.ruta = v_ruta_banco
    AND rc.id_estado = 1
    AND ecb.id_estado = 1
    AND e.id_estado = 1
    -- Mantener Pago Deuda fuera de la asociacion interna de SafetyPay.
    AND LOWER(COALESCE(rc.ruta, '')) <> 'safetypay'
    AND (p_id_empresa_destino IS NULL OR rc.id_empresa = p_id_empresa_destino)
  ORDER BY (ecb.id_banco = p_id_banco_cliente) DESC, rc.flag_caja_ingreso_principal DESC, e.nombre ASC, rc.id ASC
  LIMIT 1;

  IF p_id_empresa_destino IS NOT NULL AND v_cuenta_salida.id_empresa IS NULL THEN
    RETURN jsonb_build_object(
      'error', 'La empresa seleccionada no tiene una cuenta operativa activa para el banco solicitado.'
    );
  END IF;

  SELECT
    cfg.id_empresa,
    e.nombre AS empresa_nombre,
    cfg.id_empresa_cuenta_bancaria,
    ecb.id_banco,
    b.nombre AS banco_nombre
  INTO v_cuenta_comision
  FROM public.tb_pago_deuda_empresa_comision cfg
  JOIN public.tb_empresa e ON e.id = cfg.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = cfg.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE cfg.flag_deposito_comision = true
    AND cfg.id_estado = 1
    AND e.id_estado = 1
    AND ecb.id_estado = 1
  ORDER BY cfg.id ASC
  LIMIT 1;

  v_calc_serv := public.f_get_tb_operacion_calculo_comision_servicio(
    p_monto_deposito_cliente,
    v_comision_servicio_final,
    v_monto_minimo_deposito_final,
    v_regla.comision_minima_servicio,
    0
  );

  IF v_cuenta_salida.id_empresa IS NOT NULL THEN
    v_calc_sal := public.f_get_tb_operacion_calculo_comision_banco_salida(
      p_monto_deposito_cliente,
      COALESCE(v_cuenta_salida.comision_transf_banco_salida, 0),
      COALESCE(v_cuenta_salida.comision_transf_inter_banco_salida, 0),
      COALESCE(v_cuenta_salida.comision_itf_ingreso_salida, 0),
      p_id_empresa_salida := v_cuenta_salida.id_empresa,
      p_id_empresa_cuenta_salida := v_cuenta_salida.id_empresa_cuenta_bancaria,
      p_id_banco_empresa_cuenta_salida := v_cuenta_salida.id_banco,
      p_id_banco_cliente_transferencia := p_id_banco_cliente
    );
  END IF;

  IF p_id_operacion IS NULL THEN
    v_codigo_operacion := NULL;

    INSERT INTO public.tb_operacion_proceso (
      codigo_operacion_deposito_cliente, id_codigo_servicio, nombre_codigo_servicio, tipo_servicio,
      id_comunidad, nombre_comunidad, nombre_tipo_deposito, id_cliente, dni_cliente, nombre_cliente,
      id_banco_cliente, nombre_banco_cliente, monto_deposito_cliente, comision_servicio,
      monto_minimo_deposito_servicio, comision_minima_servicio, comision_monto_extra_servicio,
      resultado_comision_servicio, id_banco_cliente_transferencia, nombre_banco_cliente_transferencia,
      id_empresa_ingreso, nombre_empresa_ingreso, id_empresa_cuenta_ingreso,
      id_banco_empresa_cuenta_ingreso, nombre_banco_empresa_cuenta_ingreso,
      id_estado, nombre_estado, id_usuario, nombre_usuario, id_usuario_gestor, nombre_usuario_gestor,
      id_usuario_solicitud, nombre_usuario_solicitud, tipo_flujo_pago_deuda, ruta_origen, ruta_destino,
      fecha_pendiente
    )
    VALUES (
      v_codigo_operacion, v_codigo_servicio_id, v_codigo_servicio_nombre, 'Pago Deuda',
      v_comunidad_id, v_comunidad_nombre,
      v_regla.tipo_deposito, v_cliente_id, v_dni_parseado, COALESCE(v_cliente_nombre, p_nombre_cliente),
      p_id_banco_cliente, p_nombre_banco_cliente, p_monto_deposito_cliente, v_comision_servicio_final,
      v_monto_minimo_deposito_final, v_regla.comision_minima_servicio, 0,
      (v_calc_serv->>'resultado_comision_servicio')::numeric, p_id_banco_cliente, p_nombre_banco_cliente,
      v_cuenta_comision.id_empresa, v_cuenta_comision.empresa_nombre,
      v_cuenta_comision.id_empresa_cuenta_bancaria, v_cuenta_comision.id_banco,
      v_cuenta_comision.banco_nombre,
      v_estado_pendiente_id, v_estado_pendiente_nombre, p_id_usuario, v_username,
      COALESCE(p_id_usuario_gestor, p_id_usuario), COALESCE(v_nombre_usuario_gestor, v_username),
      COALESCE(p_id_usuario_solicitud, p_id_usuario), COALESCE(v_nombre_usuario_solicitud, v_username),
      'SOLICITUD', COALESCE(p_ruta_origen, 'deuda'), 'deuda', NOW()
    )
    RETURNING id INTO v_root_id;
  ELSE
    v_root_id := p_id_operacion;

    SELECT op.*
    INTO v_existing
    FROM public.tb_operacion_proceso op
    WHERE op.id = v_root_id
      AND op.id_operacion_padre IS NULL
      AND UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'SOLICITUD'
    LIMIT 1;

    IF v_existing.id IS NULL THEN
      RETURN jsonb_build_object('error', 'Solicitud de Pago Deuda no encontrada.');
    END IF;

    IF EXISTS (
      SELECT 1
      FROM public.tb_operacion_proceso h
      WHERE h.id_operacion_padre = v_root_id
        AND UPPER(COALESCE(h.tipo_flujo_pago_deuda, '')) = 'BANCO'
        AND UPPER(COALESCE(h.nombre_estado, '')) <> 'PENDIENTE'
    ) THEN
      RETURN jsonb_build_object('error', 'Solo se puede editar una solicitud en paso 1.');
    END IF;

    UPDATE public.tb_operacion_proceso
    SET id_comunidad = v_comunidad_id,
        nombre_comunidad = v_comunidad_nombre,
        nombre_tipo_deposito = v_regla.tipo_deposito,
        id_cliente = v_cliente_id,
        dni_cliente = v_dni_parseado,
        nombre_cliente = COALESCE(v_cliente_nombre, p_nombre_cliente),
        id_banco_cliente = p_id_banco_cliente,
        nombre_banco_cliente = p_nombre_banco_cliente,
        monto_deposito_cliente = p_monto_deposito_cliente,
        comision_servicio = v_comision_servicio_final,
        monto_minimo_deposito_servicio = v_monto_minimo_deposito_final,
        comision_minima_servicio = v_regla.comision_minima_servicio,
        comision_monto_extra_servicio = 0,
        resultado_comision_servicio = (v_calc_serv->>'resultado_comision_servicio')::numeric,
        id_banco_cliente_transferencia = p_id_banco_cliente,
        nombre_banco_cliente_transferencia = p_nombre_banco_cliente,
        id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
        nombre_usuario_gestor = COALESCE(v_nombre_usuario_gestor, nombre_usuario_gestor),
        id_usuario_solicitud = COALESCE(p_id_usuario_solicitud, id_usuario_solicitud),
        nombre_usuario_solicitud = COALESCE(v_nombre_usuario_solicitud, nombre_usuario_solicitud)
    WHERE id = v_root_id;
  END IF;

  SELECT id
  INTO v_child_id
  FROM public.tb_operacion_proceso
  WHERE id_operacion_padre = v_root_id
    AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
  ORDER BY id
  LIMIT 1;

  IF v_child_id IS NULL THEN
    INSERT INTO public.tb_operacion_proceso (
      codigo_operacion_deposito_cliente, id_codigo_servicio, nombre_codigo_servicio, tipo_servicio,
      id_comunidad, nombre_comunidad, nombre_tipo_deposito, id_cliente, dni_cliente, nombre_cliente,
      id_banco_cliente, nombre_banco_cliente, monto_deposito_cliente, comision_servicio,
      monto_minimo_deposito_servicio, comision_minima_servicio, comision_monto_extra_servicio,
      resultado_comision_servicio, id_empresa_salida, nombre_empresa_salida, id_empresa_cuenta_salida,
      id_banco_empresa_cuenta_salida, nombre_banco_empresa_cuenta_salida, comision_transf_banco_salida,
      comision_transf_inter_banco_salida, resultado_comision_banco_salida, monto_transferencia_cliente,
      monto_itf_salida, id_banco_cliente_transferencia, nombre_banco_cliente_transferencia,
      id_empresa_ingreso, nombre_empresa_ingreso, id_empresa_cuenta_ingreso,
      id_banco_empresa_cuenta_ingreso, nombre_banco_empresa_cuenta_ingreso,
      id_estado, nombre_estado, id_usuario, nombre_usuario, id_usuario_gestor, nombre_usuario_gestor,
      id_usuario_solicitud, nombre_usuario_solicitud, id_operacion_padre, tipo_flujo_pago_deuda,
      ruta_origen, ruta_destino, fecha_pendiente
    )
    VALUES (
      v_codigo_operacion, v_codigo_servicio_id, v_codigo_servicio_nombre, 'Pago Deuda',
      v_comunidad_id, v_comunidad_nombre,
      v_regla.tipo_deposito, v_cliente_id, v_dni_parseado, COALESCE(v_cliente_nombre, p_nombre_cliente),
      p_id_banco_cliente, p_nombre_banco_cliente, p_monto_deposito_cliente, v_comision_servicio_final,
      v_monto_minimo_deposito_final, v_regla.comision_minima_servicio, 0,
      (v_calc_serv->>'resultado_comision_servicio')::numeric, v_cuenta_salida.id_empresa,
      v_cuenta_salida.nombre_empresa, v_cuenta_salida.id_empresa_cuenta_bancaria, v_cuenta_salida.id_banco,
      v_cuenta_salida.nombre_banco, COALESCE(v_cuenta_salida.comision_transf_banco_salida, 0),
      COALESCE(v_cuenta_salida.comision_transf_inter_banco_salida, 0),
      COALESCE((v_calc_sal->>'resultado_comision_banco_salida')::numeric, 0), p_monto_deposito_cliente,
      COALESCE(v_cuenta_salida.comision_itf_ingreso_salida, 0), p_id_banco_cliente, p_nombre_banco_cliente,
      v_cuenta_comision.id_empresa, v_cuenta_comision.empresa_nombre,
      v_cuenta_comision.id_empresa_cuenta_bancaria, v_cuenta_comision.id_banco,
      v_cuenta_comision.banco_nombre,
      v_estado_pendiente_id, v_estado_pendiente_nombre, p_id_usuario, v_username,
      COALESCE(p_id_usuario_gestor, p_id_usuario), COALESCE(v_nombre_usuario_gestor, v_username),
      COALESCE(p_id_usuario_solicitud, p_id_usuario), COALESCE(v_nombre_usuario_solicitud, v_username),
      v_root_id, 'BANCO', 'deuda', v_ruta_banco, NOW()
    )
    RETURNING id INTO v_child_id;
  ELSE
    UPDATE public.tb_operacion_proceso
    SET id_comunidad = v_comunidad_id,
        nombre_comunidad = v_comunidad_nombre,
        nombre_tipo_deposito = v_regla.tipo_deposito,
        id_cliente = v_cliente_id,
        dni_cliente = v_dni_parseado,
        nombre_cliente = COALESCE(v_cliente_nombre, p_nombre_cliente),
        id_banco_cliente = p_id_banco_cliente,
        nombre_banco_cliente = p_nombre_banco_cliente,
        monto_deposito_cliente = p_monto_deposito_cliente,
        comision_servicio = v_comision_servicio_final,
        monto_minimo_deposito_servicio = v_monto_minimo_deposito_final,
        comision_minima_servicio = v_regla.comision_minima_servicio,
        comision_monto_extra_servicio = 0,
        resultado_comision_servicio = (v_calc_serv->>'resultado_comision_servicio')::numeric,
        id_empresa_salida = v_cuenta_salida.id_empresa,
        nombre_empresa_salida = v_cuenta_salida.nombre_empresa,
        id_empresa_cuenta_salida = v_cuenta_salida.id_empresa_cuenta_bancaria,
        id_banco_empresa_cuenta_salida = v_cuenta_salida.id_banco,
        nombre_banco_empresa_cuenta_salida = v_cuenta_salida.nombre_banco,
        comision_transf_banco_salida = COALESCE(v_cuenta_salida.comision_transf_banco_salida, 0),
        comision_transf_inter_banco_salida = COALESCE(v_cuenta_salida.comision_transf_inter_banco_salida, 0),
        resultado_comision_banco_salida = COALESCE((v_calc_sal->>'resultado_comision_banco_salida')::numeric, 0),
        monto_transferencia_cliente = p_monto_deposito_cliente,
        monto_itf_salida = COALESCE(v_cuenta_salida.comision_itf_ingreso_salida, 0),
        id_banco_cliente_transferencia = p_id_banco_cliente,
        nombre_banco_cliente_transferencia = p_nombre_banco_cliente,
        ruta_destino = v_ruta_banco,
        id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
        nombre_usuario_gestor = COALESCE(v_nombre_usuario_gestor, nombre_usuario_gestor),
        id_usuario_solicitud = COALESCE(p_id_usuario_solicitud, id_usuario_solicitud),
        nombre_usuario_solicitud = COALESCE(v_nombre_usuario_solicitud, nombre_usuario_solicitud)
    WHERE id = v_child_id;
  END IF;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_banco, p_id_usuario);

  SELECT x
  INTO v_result
  FROM public.f_get_tb_pago_deuda(p_id := v_root_id) AS x
  LIMIT 1;

  RETURN v_result;
END;
$function$
