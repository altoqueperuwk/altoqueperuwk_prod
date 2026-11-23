CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_proceso(p_id_codigo_servicio bigint DEFAULT NULL::bigint, p_nombre_codigo_servicio character varying DEFAULT NULL::character varying, p_tipo_servicio character varying DEFAULT NULL::character varying, p_id_comunidad bigint DEFAULT NULL::bigint, p_nombre_comunidad character varying DEFAULT NULL::character varying, p_nombre_tipo_deposito character varying DEFAULT NULL::character varying, p_id_cliente bigint DEFAULT NULL::bigint, p_dni_cliente character varying DEFAULT NULL::character varying, p_nombre_cliente character varying DEFAULT NULL::character varying, p_id_banco_cliente bigint DEFAULT NULL::bigint, p_nombre_banco_cliente character varying DEFAULT NULL::character varying, p_monto_deposito_cliente numeric DEFAULT NULL::numeric, p_codigo_operacion_deposito_cliente character varying DEFAULT NULL::character varying, p_fecha_deposito_cliente timestamp with time zone DEFAULT NULL::timestamp with time zone, p_id_empresa_ingreso bigint DEFAULT NULL::bigint, p_nombre_empresa_ingreso character varying DEFAULT NULL::character varying, p_id_empresa_cuenta_ingreso bigint DEFAULT NULL::bigint, p_id_banco_empresa_cuenta_ingreso bigint DEFAULT NULL::bigint, p_nombre_banco_empresa_cuenta_ingreso character varying DEFAULT NULL::character varying, p_flag_por_sol_comision_banco_ingreso boolean DEFAULT NULL::boolean, p_comision_banco_ingreso numeric DEFAULT NULL::numeric, p_comision_minimo_banco_ingreso numeric DEFAULT NULL::numeric, p_comision_igv_banco_ingreso numeric DEFAULT NULL::numeric, p_resultado_comision_banco_ingreso numeric DEFAULT NULL::numeric, p_monto_itf_ingreso numeric DEFAULT NULL::numeric, p_comision_servicio numeric DEFAULT NULL::numeric, p_monto_minimo_deposito_servicio numeric DEFAULT NULL::numeric, p_comision_minima_servicio numeric DEFAULT NULL::numeric, p_comision_monto_extra_servicio numeric DEFAULT NULL::numeric, p_resultado_comision_servicio numeric DEFAULT NULL::numeric, p_id_empresa_salida bigint DEFAULT NULL::bigint, p_nombre_empresa_salida character varying DEFAULT NULL::character varying, p_id_empresa_cuenta_salida bigint DEFAULT NULL::bigint, p_id_banco_empresa_cuenta_salida bigint DEFAULT NULL::bigint, p_nombre_banco_empresa_cuenta_salida character varying DEFAULT NULL::character varying, p_comision_transf_banco_salida numeric DEFAULT NULL::numeric, p_comision_transf_inter_banco_salida numeric DEFAULT NULL::numeric, p_resultado_comision_banco_salida numeric DEFAULT NULL::numeric, p_monto_transferencia_cliente numeric DEFAULT NULL::numeric, p_monto_itf_salida numeric DEFAULT NULL::numeric, p_id_banco_cliente_transferencia bigint DEFAULT NULL::bigint, p_nombre_banco_cliente_transferencia character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint, p_nombre_estado character varying DEFAULT NULL::character varying, p_id_usuario bigint DEFAULT NULL::bigint, p_nombre_usuario character varying DEFAULT NULL::character varying, p_id_usuario_gestor bigint DEFAULT NULL::bigint, p_nombre_usuario_gestor character varying DEFAULT NULL::character varying, p_id_usuario_reasignado bigint DEFAULT NULL::bigint, p_nombre_usuario_reasignado character varying DEFAULT NULL::character varying, p_id_usuario_solicitud bigint DEFAULT NULL::bigint, p_nombre_usuario_solicitud character varying DEFAULT NULL::character varying, p_ruta_origen character varying DEFAULT NULL::character varying, p_ruta_destino character varying DEFAULT NULL::character varying, p_flag_derivado boolean DEFAULT false, p_fecha_derivacion timestamp with time zone DEFAULT NULL::timestamp with time zone, p_id_usuario_deriva bigint DEFAULT NULL::bigint, p_nombre_usuario_deriva character varying DEFAULT NULL::character varying, p_flag_retenido boolean DEFAULT false, p_fecha_retencion timestamp with time zone DEFAULT NULL::timestamp with time zone, p_id_usuario_retiene bigint DEFAULT NULL::bigint, p_nombre_usuario_retiene character varying DEFAULT NULL::character varying, p_motivo_retencion text DEFAULT NULL::text, p_fecha_pendiente timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_pagado timestamp with time zone DEFAULT NULL::timestamp with time zone, p_error_motivo character varying DEFAULT NULL::character varying, p_observacion_tiempo text DEFAULT NULL::text, p_tipo_facturacion character varying DEFAULT NULL::character varying, p_ruta_actual character varying DEFAULT NULL::character varying, p_tipo_documento_cliente bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_id bigint;
  v_cliente_id bigint;
  v_cliente_nombre character varying;
  v_cliente_existente boolean := false;
  v_estado_activo_id bigint;
  v_tipo_servicio character varying;
  v_tipo_documento bigint;
  v_ruta_ingreso jsonb;
  v_id_banco_ruta bigint;
  v_nombre_banco_ruta character varying;
  v_ruta_origen_final character varying;
  v_ruta_destino_final character varying;
  v_id_empresa_ingreso_final bigint;
  v_nombre_empresa_ingreso_final character varying;
  v_id_empresa_cuenta_ingreso_final bigint;
  v_id_banco_empresa_cuenta_ingreso_final bigint;
  v_nombre_banco_empresa_cuenta_ingreso_final character varying;
  v_ruta_kpi character varying;
  v_caja_result jsonb;
  v_id_ecb_ingreso bigint;
  v_itf_cuenta numeric := 0;
  v_flag_por_sol_comision_banco_ingreso_val boolean := false;
  v_flag_retencion_cuenta_val boolean := false;
  v_flag_fuera_horario_val boolean := false;
  v_flag_retenido_final boolean := false;
  v_hora_corte time;
  v_clasificacion_horaria jsonb := '{}'::jsonb;
  v_comision_banco_ingreso_val numeric := 0;
  v_comision_minimo_banco_ingreso_val numeric := 0;
  v_comision_igv_banco_ingreso_val numeric := 0;
  v_regla record;
  v_dup_id bigint;
  v_monto_duplicidad numeric;
  v_codigo_duplicidad character varying;
  v_es_safetypay boolean := false;
  v_calc_serv jsonb;
  v_comision_efectivizacion jsonb;
  v_calc_ing jsonb;
  v_calc_sal jsonb;
  v_sincroniza_cliente boolean := false;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM public.tb_codigo_servicio cs
    WHERE cs.id = p_id_codigo_servicio
      AND LOWER(BTRIM(cs.nombre)) = 'safetypay'
  ) INTO v_es_safetypay;
  IF p_monto_deposito_cliente IS NOT NULL THEN
    p_monto_deposito_cliente := ROUND(p_monto_deposito_cliente::numeric, 2);
  END IF;

  v_cliente_id := p_id_cliente;
  v_cliente_nombre := p_nombre_cliente;
  v_tipo_servicio := p_tipo_servicio;
  v_tipo_documento := public.f_get_tb_documento_tipo_codigo('DNI');
  v_ruta_origen_final := COALESCE(p_ruta_origen, p_ruta_actual);
  v_ruta_destino_final := COALESCE(p_ruta_destino, p_ruta_origen, p_ruta_actual);
  v_id_empresa_ingreso_final := p_id_empresa_ingreso;
  v_nombre_empresa_ingreso_final := p_nombre_empresa_ingreso;
  v_id_empresa_cuenta_ingreso_final := p_id_empresa_cuenta_ingreso;
  v_id_banco_empresa_cuenta_ingreso_final := p_id_banco_empresa_cuenta_ingreso;
  v_nombre_banco_empresa_cuenta_ingreso_final := p_nombre_banco_empresa_cuenta_ingreso;
  v_ruta_kpi := COALESCE(v_ruta_destino_final, v_ruta_origen_final);

  IF v_tipo_servicio IS NULL AND p_id_codigo_servicio IS NOT NULL THEN
    SELECT cs.tipo
    INTO v_tipo_servicio
    FROM public.tb_codigo_servicio cs
    WHERE cs.id = p_id_codigo_servicio
    LIMIT 1;
  END IF;

  v_sincroniza_cliente := UPPER(BTRIM(COALESCE(v_tipo_servicio, ''))) = 'EFECTIVIZACION'
    AND LOWER(BTRIM(COALESCE(v_ruta_origen_final, ''))) IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay');

  IF v_cliente_id IS NULL AND COALESCE(p_dni_cliente, '') <> '' THEN
    p_dni_cliente := REGEXP_REPLACE(COALESCE(p_dni_cliente, ''), '[^0-9]', '', 'g');

    IF p_tipo_documento_cliente IS NOT NULL THEN
      IF p_tipo_documento_cliente NOT IN (1, 2) THEN
        RETURN jsonb_build_object('error', 'Tipo de documento invalido.');
      END IF;

      v_tipo_documento := p_tipo_documento_cliente;

      IF v_tipo_documento = 1 AND LENGTH(p_dni_cliente) <> 8 THEN
        RETURN jsonb_build_object('error', 'El DNI debe tener exactamente 8 dígitos.');
      END IF;

      IF v_tipo_documento = 2 AND LENGTH(p_dni_cliente) <> 9 THEN
        RETURN jsonb_build_object('error', 'El CE debe tener exactamente 9 dígitos.');
      END IF;
    ELSIF LENGTH(p_dni_cliente) = 11 THEN
      v_tipo_documento := public.f_get_tb_documento_tipo_codigo('RUC');
    END IF;

    SELECT id, nombre
    INTO v_cliente_id, v_cliente_nombre
    FROM public.tb_cliente
    WHERE tipo_documento = v_tipo_documento
      AND numero_documento = p_dni_cliente
    LIMIT 1;

    v_cliente_existente := v_cliente_id IS NOT NULL;

    IF v_cliente_id IS NULL THEN
      SELECT id INTO v_estado_activo_id
      FROM public.tb_estado
      WHERE UPPER(nombre) = 'ACTIVO'
      LIMIT 1;

      INSERT INTO public.tb_cliente (
        tipo_documento,
        numero_documento,
        nombre,
        id_comunidad,
        id_estado,
        id_usuario
      )
      VALUES (
        v_tipo_documento,
        p_dni_cliente,
        COALESCE(p_nombre_cliente, ''),
        p_id_comunidad,
        v_estado_activo_id,
        p_id_usuario
      )
      RETURNING id, nombre INTO v_cliente_id, v_cliente_nombre;
    END IF;

    IF v_cliente_existente AND p_id_comunidad IS NOT NULL AND v_sincroniza_cliente THEN
      PERFORM public.f_patch_tb_cliente(
        p_id := v_cliente_id,
        p_id_comunidad := p_id_comunidad,
        p_id_usuario := p_id_usuario
      );
    END IF;
  END IF;

  IF COALESCE(v_ruta_origen_final, '') <> '' THEN
    IF LOWER(COALESCE(v_ruta_origen_final, '')) = 'safetypay' THEN
      v_ruta_ingreso := public.f_get_tb_ruta_operacion_caja_ingreso_principal(v_ruta_origen_final);

      IF v_ruta_ingreso IS NULL THEN
        RETURN jsonb_build_object(
          'error', 'La ruta SafetyPay no tiene una caja primaria de ingreso configurada.'
        );
      END IF;

      IF p_id_empresa_ingreso IS NOT NULL
         AND p_id_empresa_ingreso <> COALESCE((v_ruta_ingreso->>'id_empresa')::bigint, 0) THEN
        RETURN jsonb_build_object(
          'error', 'La empresa de ingreso no coincide con la caja primaria de SafetyPay.'
        );
      END IF;

      IF p_id_empresa_cuenta_ingreso IS NOT NULL
         AND p_id_empresa_cuenta_ingreso <> COALESCE((v_ruta_ingreso->>'id_empresa_cuenta_bancaria')::bigint, 0) THEN
        RETURN jsonb_build_object(
          'error', 'La cuenta bancaria de ingreso no coincide con la caja primaria de SafetyPay.'
        );
      END IF;

      v_id_empresa_ingreso_final := (v_ruta_ingreso->>'id_empresa')::bigint;
      v_nombre_empresa_ingreso_final := v_ruta_ingreso->>'nombre_empresa';
      v_id_empresa_cuenta_ingreso_final := (v_ruta_ingreso->>'id_empresa_cuenta_bancaria')::bigint;
      v_id_banco_empresa_cuenta_ingreso_final := (v_ruta_ingreso->>'id_banco')::bigint;
      v_nombre_banco_empresa_cuenta_ingreso_final := v_ruta_ingreso->>'nombre_banco';
    ELSE
      SELECT b.id, b.nombre
      INTO v_id_banco_ruta, v_nombre_banco_ruta
      FROM public.tb_banco b
      WHERE UPPER(b.nombre) = CASE LOWER(v_ruta_origen_final)
          WHEN 'bcp' THEN 'BCP'
          WHEN 'bbva' THEN 'BBVA'
          WHEN 'scotiabank' THEN 'SCOTIABANK'
          WHEN 'banbif' THEN 'BANBIF'
          WHEN 'interbank' THEN 'INTERBANK'
          WHEN 'safetypay' THEN 'SAFETYPAY'
          ELSE ''
        END
         OR UPPER(COALESCE(b.nombre_abreviatura, '')) = CASE LOWER(v_ruta_origen_final)
          WHEN 'bcp' THEN 'BCP'
          WHEN 'bbva' THEN 'BBVA'
          WHEN 'scotiabank' THEN 'SCOTIABANK'
          WHEN 'banbif' THEN 'BANBIF'
          WHEN 'interbank' THEN 'IBK'
          WHEN 'safetypay' THEN 'SFPAY'
          ELSE ''
        END
      LIMIT 1;

      IF v_id_banco_ruta IS NOT NULL THEN
        IF v_id_empresa_ingreso_final IS NULL THEN
          v_ruta_ingreso := public.f_get_tb_ruta_operacion_caja_ingreso_principal(v_ruta_origen_final);

          IF v_ruta_ingreso IS NULL THEN
            RETURN jsonb_build_object(
              'error', 'Selecciona una empresa de ingreso para la ruta actual.'
            );
          END IF;

          v_id_empresa_ingreso_final := (v_ruta_ingreso->>'id_empresa')::bigint;
          v_nombre_empresa_ingreso_final := v_ruta_ingreso->>'nombre_empresa';
        END IF;

        SELECT ecb.id
        INTO v_id_empresa_cuenta_ingreso_final
        FROM public.tb_empresa_cuenta_bancaria ecb
        WHERE ecb.id_empresa = v_id_empresa_ingreso_final
          AND ecb.id_banco = v_id_banco_ruta
        LIMIT 1;

        IF v_id_empresa_cuenta_ingreso_final IS NULL THEN
          RETURN jsonb_build_object(
            'error', 'La empresa seleccionada no tiene cuenta bancaria activa para el banco de la ruta.'
          );
        END IF;

        IF p_id_empresa_cuenta_ingreso IS NOT NULL
           AND p_id_empresa_cuenta_ingreso <> v_id_empresa_cuenta_ingreso_final THEN
          RETURN jsonb_build_object(
            'error', 'La cuenta bancaria de ingreso no corresponde al banco de la ruta.'
          );
        END IF;

        IF v_nombre_empresa_ingreso_final IS NULL THEN
          SELECT e.nombre
          INTO v_nombre_empresa_ingreso_final
          FROM public.tb_empresa e
          WHERE e.id = v_id_empresa_ingreso_final
          LIMIT 1;
        END IF;

        v_id_banco_empresa_cuenta_ingreso_final := v_id_banco_ruta;
        v_nombre_banco_empresa_cuenta_ingreso_final := v_nombre_banco_ruta;
      ELSE
        v_ruta_ingreso := public.f_get_tb_ruta_operacion_caja_ingreso_principal(v_ruta_origen_final);

        IF v_ruta_ingreso IS NULL THEN
          RETURN jsonb_build_object(
            'error', 'La ruta actual no tiene una caja primaria de ingreso configurada.'
          );
        END IF;

        IF p_id_empresa_ingreso IS NOT NULL
           AND p_id_empresa_ingreso <> COALESCE((v_ruta_ingreso->>'id_empresa')::bigint, 0) THEN
          RETURN jsonb_build_object(
            'error', 'La empresa de ingreso no coincide con la caja primaria de la ruta.'
          );
        END IF;

        IF p_id_empresa_cuenta_ingreso IS NOT NULL
           AND p_id_empresa_cuenta_ingreso <> COALESCE((v_ruta_ingreso->>'id_empresa_cuenta_bancaria')::bigint, 0) THEN
          RETURN jsonb_build_object(
            'error', 'La cuenta bancaria de ingreso no coincide con la caja primaria de la ruta.'
          );
        END IF;

        v_id_empresa_ingreso_final := (v_ruta_ingreso->>'id_empresa')::bigint;
        v_nombre_empresa_ingreso_final := v_ruta_ingreso->>'nombre_empresa';
        v_id_empresa_cuenta_ingreso_final := (v_ruta_ingreso->>'id_empresa_cuenta_bancaria')::bigint;
        v_id_banco_empresa_cuenta_ingreso_final := (v_ruta_ingreso->>'id_banco')::bigint;
        v_nombre_banco_empresa_cuenta_ingreso_final := v_ruta_ingreso->>'nombre_banco';
      END IF;
    END IF;
  END IF;

  SELECT
    ecb.id,
    ecb.comision_itf_ingreso_salida,
    ecb.flag_por_sol_comision_banco_ingreso,
    ecb.comision_banco_ingreso,
    ecb.comision_minimo_banco_ingreso,
    ecb.comision_igv_banco_ingreso
  INTO
    v_id_ecb_ingreso,
    v_itf_cuenta,
    v_flag_por_sol_comision_banco_ingreso_val,
    v_comision_banco_ingreso_val,
    v_comision_minimo_banco_ingreso_val,
    v_comision_igv_banco_ingreso_val
  FROM public.tb_empresa_cuenta_bancaria ecb
  WHERE ecb.id_empresa = v_id_empresa_ingreso_final
    AND ecb.id_banco   = v_id_banco_empresa_cuenta_ingreso_final
    AND ecb.id_estado  = (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1)
  LIMIT 1;

  IF v_id_ecb_ingreso IS NULL THEN
    RETURN jsonb_build_object(
      'error', 'No existe una cuenta bancaria activa de ingreso para la empresa y banco de la ruta.'
    );
  END IF;

  v_clasificacion_horaria := public.f_get_tb_operacion_retencion_hardcodeada(
    v_id_empresa_ingreso_final,
    v_id_ecb_ingreso,
    v_id_banco_empresa_cuenta_ingreso_final,
    p_fecha_deposito_cliente
  );
  v_flag_fuera_horario_val := COALESCE((v_clasificacion_horaria->>'flag_fuera_horario')::boolean, false);
  v_flag_retenido_final := COALESCE((v_clasificacion_horaria->>'flag_retenido')::boolean, false);

  v_codigo_duplicidad := NULLIF(BTRIM(COALESCE(p_codigo_operacion_deposito_cliente, '')), '');
    -- Solo se normaliza la clave; se guarda el código original.
    IF v_es_safetypay AND v_codigo_duplicidad ~ '^[0-9]+$' THEN
      v_codigo_duplicidad := COALESCE(NULLIF(LTRIM(v_codigo_duplicidad, '0'), ''), '0');
    END IF;

  IF v_codigo_duplicidad IS NOT NULL
     AND p_id_codigo_servicio IS NOT NULL
     AND p_monto_deposito_cliente IS NOT NULL
     AND p_fecha_deposito_cliente IS NOT NULL THEN
    v_monto_duplicidad := ROUND(COALESCE(p_monto_deposito_cliente, 0)::numeric, 2);

    -- Serialize identical deposits across simultaneous manual and Excel loads.
    PERFORM pg_advisory_xact_lock(
      hashtextextended(
        CONCAT_WS('|', p_id_codigo_servicio::text, UPPER(v_codigo_duplicidad), v_monto_duplicidad::text),
        0
      )
    );

    SELECT id
    INTO v_dup_id
    FROM public.tb_operacion_proceso
    WHERE 1 = 1
      -- AND dni_cliente = p_dni_cliente
      AND ROUND(COALESCE(monto_deposito_cliente, 0)::numeric, 2) = v_monto_duplicidad
      AND (CASE
            WHEN v_es_safetypay AND BTRIM(COALESCE(codigo_operacion_deposito_cliente, '')) ~ '^[0-9]+$'
              THEN COALESCE(NULLIF(LTRIM(BTRIM(codigo_operacion_deposito_cliente), '0'), ''), '0')
            ELSE UPPER(BTRIM(COALESCE(codigo_operacion_deposito_cliente, '')))
          END) = UPPER(v_codigo_duplicidad)
      AND id_codigo_servicio = p_id_codigo_servicio
      AND fecha_deposito_cliente::date BETWEEN (p_fecha_deposito_cliente::date - 7) AND (p_fecha_deposito_cliente::date + 7)
    LIMIT 1;

    IF v_dup_id IS NOT NULL THEN
      RETURN jsonb_build_object(
        'error', 'Operacion duplicada por monto, codigo de operacion, servicio y ventana de deposito de 7 dias.',
        'estado', 'OMITIDO',
        'id_operacion', v_dup_id
      );
    END IF;
  END IF;

  SELECT r.*
  INTO v_regla
  FROM public.tb_reglas_efectivizacion r
  WHERE r.id_codigo_servicio = p_id_codigo_servicio
    AND r.id_banco   = v_id_banco_empresa_cuenta_ingreso_final
    AND r.id_comunidad = p_id_comunidad
    AND (p_nombre_tipo_deposito IS NULL OR r.tipo_deposito = p_nombre_tipo_deposito)
    AND r.id_estado  = (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1)
  LIMIT 1;

  IF v_regla.id IS NULL THEN
    RETURN jsonb_build_object(
      'error', 'No se encontro una regla activa de efectivizacion para la combinacion seleccionada.'
    );
  END IF;

  IF v_sincroniza_cliente THEN
    v_comision_efectivizacion := public.f_get_tb_operacion_comision_efectivizacion_cliente(
      v_cliente_id,
      COALESCE(p_monto_deposito_cliente, 0),
      v_regla.comision_servicio,
      v_regla.monto_minimo_deposito_servicio,
      v_regla.comision_minima_servicio
    );
  ELSE
    v_comision_efectivizacion := public.f_get_tb_operacion_calculo_comision_servicio(
      COALESCE(p_monto_deposito_cliente, 0),
      v_regla.comision_servicio,
      v_regla.monto_minimo_deposito_servicio,
      v_regla.comision_minima_servicio,
      0
    ) || jsonb_build_object(
      'comision_servicio', v_regla.comision_servicio,
      'monto_minimo_deposito_servicio', v_regla.monto_minimo_deposito_servicio,
      'comision_minima_servicio', v_regla.comision_minima_servicio,
      'comision_monto_extra_servicio', 0
    );
  END IF;
  v_calc_serv := v_comision_efectivizacion;

  v_calc_ing := public.f_get_tb_operacion_calculo_comision_banco_ingreso(
    v_flag_por_sol_comision_banco_ingreso_val,
    COALESCE(p_monto_deposito_cliente, 0),
    v_comision_banco_ingreso_val,
    v_comision_minimo_banco_ingreso_val,
    v_comision_igv_banco_ingreso_val,
    v_itf_cuenta
  );

  v_calc_sal := public.f_get_tb_operacion_calculo_comision_banco_salida(
    (v_calc_serv->>'monto_transferencia_cliente')::numeric,
    0,
    0,
    v_itf_cuenta,
    v_id_empresa_ingreso_final,
    v_id_empresa_cuenta_ingreso_final,
    v_id_banco_empresa_cuenta_ingreso_final,
    v_id_banco_empresa_cuenta_ingreso_final
  );

  INSERT INTO public.tb_operacion_proceso (
    id_codigo_servicio,
    nombre_codigo_servicio,
    tipo_servicio,
    id_comunidad,
    nombre_comunidad,
    nombre_tipo_deposito,
    id_cliente,
    dni_cliente,
    nombre_cliente,
    id_banco_cliente,
    nombre_banco_cliente,
    monto_deposito_cliente,
    codigo_operacion_deposito_cliente,
    fecha_deposito_cliente,
    id_empresa_ingreso,
    nombre_empresa_ingreso,
    id_empresa_cuenta_ingreso,
    id_banco_empresa_cuenta_ingreso,
    nombre_banco_empresa_cuenta_ingreso,
    flag_por_sol_comision_banco_ingreso,
    comision_banco_ingreso,
    comision_minimo_banco_ingreso,
    comision_igv_banco_ingreso,
    resultado_comision_banco_ingreso,
    monto_itf_ingreso,
    comision_servicio,
    monto_minimo_deposito_servicio,
    comision_minima_servicio,
    comision_monto_extra_servicio,
    resultado_comision_servicio,
    id_empresa_salida,
    nombre_empresa_salida,
    id_empresa_cuenta_salida,
    id_banco_empresa_cuenta_salida,
    nombre_banco_empresa_cuenta_salida,
    comision_transf_banco_salida,
    comision_transf_inter_banco_salida,
    resultado_comision_banco_salida,
    monto_transferencia_cliente,
    monto_itf_salida,
    id_banco_cliente_transferencia,
    nombre_banco_cliente_transferencia,
    id_estado,
    nombre_estado,
    id_usuario,
    nombre_usuario,
    id_usuario_gestor,
    nombre_usuario_gestor,
    id_usuario_reasignado,
    nombre_usuario_reasignado,
    id_usuario_solicitud,
    nombre_usuario_solicitud,
    ruta_origen,
    ruta_destino,
    flag_derivado,
    fecha_derivacion,
    id_usuario_deriva,
    nombre_usuario_deriva,
    flag_retenido,
    fecha_retencion,
    id_usuario_retiene,
    nombre_usuario_retiene,
    motivo_retencion,
    flag_fuera_horario,
    fecha_fuera_horario,
    id_usuario_fuera_horario,
    motivo_fuera_horario,
    fecha_pendiente,
    fecha_pagado,
    error_motivo,
    observacion_tiempo,
    tipo_facturacion
  )
  VALUES (
    p_id_codigo_servicio,
    p_nombre_codigo_servicio,
    v_tipo_servicio,
    p_id_comunidad,
    p_nombre_comunidad,
    v_regla.tipo_deposito,
    v_cliente_id,
    p_dni_cliente,
    COALESCE(v_cliente_nombre, p_nombre_cliente),
    v_id_banco_empresa_cuenta_ingreso_final,
    v_nombre_banco_empresa_cuenta_ingreso_final,
    p_monto_deposito_cliente,
    p_codigo_operacion_deposito_cliente,
    p_fecha_deposito_cliente,
    v_id_empresa_ingreso_final,
    v_nombre_empresa_ingreso_final,
    v_id_empresa_cuenta_ingreso_final,
    v_id_banco_empresa_cuenta_ingreso_final,
    v_nombre_banco_empresa_cuenta_ingreso_final,
    v_flag_por_sol_comision_banco_ingreso_val,
    v_comision_banco_ingreso_val,
    v_comision_minimo_banco_ingreso_val,
    v_comision_igv_banco_ingreso_val,
    (v_calc_ing->>'resultado_comision_banco_ingreso')::numeric,
    v_itf_cuenta,
    (v_calc_serv->>'comision_servicio')::numeric,
    (v_calc_serv->>'monto_minimo_deposito_servicio')::numeric,
    (v_calc_serv->>'comision_minima_servicio')::numeric,
    (v_calc_serv->>'comision_monto_extra_servicio')::numeric,
    (v_calc_serv->>'resultado_comision_servicio')::numeric,
    v_id_empresa_ingreso_final,
    v_nombre_empresa_ingreso_final,
    v_id_empresa_cuenta_ingreso_final,
    v_id_banco_empresa_cuenta_ingreso_final,
    v_nombre_banco_empresa_cuenta_ingreso_final,
    0,
    0,
    (v_calc_sal->>'resultado_comision_banco_salida')::numeric,
    (v_calc_serv->>'monto_transferencia_cliente')::numeric,
    v_itf_cuenta,
    v_id_banco_empresa_cuenta_ingreso_final,
    v_nombre_banco_empresa_cuenta_ingreso_final,
    p_id_estado,
    p_nombre_estado,
    p_id_usuario,
    p_nombre_usuario,
    COALESCE(p_id_usuario_gestor, p_id_usuario),
    COALESCE(p_nombre_usuario_gestor, p_nombre_usuario),
    p_id_usuario_reasignado,
    p_nombre_usuario_reasignado,
    p_id_usuario_solicitud,
    p_nombre_usuario_solicitud,
    v_ruta_origen_final,
    v_ruta_destino_final,
    COALESCE(p_flag_derivado, false),
    p_fecha_derivacion,
    p_id_usuario_deriva,
    p_nombre_usuario_deriva,
    v_flag_retenido_final,
    CASE WHEN v_flag_retenido_final THEN now() ELSE p_fecha_retencion END,
    p_id_usuario_retiene,
    p_nombre_usuario_retiene,
    p_motivo_retencion,
    v_flag_fuera_horario_val,
    CASE WHEN v_flag_fuera_horario_val THEN now() ELSE NULL END,
    CASE WHEN v_flag_fuera_horario_val THEN p_id_usuario ELSE NULL END,
    CASE WHEN v_flag_fuera_horario_val THEN COALESCE(v_clasificacion_horaria->>'motivo', 'Fuera de horario') ELSE NULL END,
    p_fecha_pendiente,
    p_fecha_pagado,
    p_error_motivo,
    p_observacion_tiempo,
    COALESCE(p_tipo_facturacion, 'Boleta')
  )
  RETURNING id INTO v_id;

  v_caja_result := public.f_post_tb_operacion_caja_desde_proceso(
    p_id_operacion_proceso := v_id,
    p_tipo_origen := 'EFECTIVIZACION',
    p_tipo_movimiento := 'INGRESO',
    p_id_usuario := p_id_usuario,
    p_nombre_usuario := p_nombre_usuario,
    p_id_estado := p_id_estado
  );

  IF v_caja_result ? 'error' THEN
    RETURN v_caja_result;
  END IF;

  IF to_regprocedure('public.f_patch_tb_recaudacion_confirmar_si_vencida(bigint,bigint,character varying)') IS NOT NULL THEN
    PERFORM public.f_patch_tb_recaudacion_confirmar_si_vencida(v_id, p_id_usuario, p_nombre_usuario);
  END IF;

  IF UPPER(COALESCE(p_nombre_estado, '')) = 'PAGADO' THEN
    v_caja_result := public.f_post_tb_operacion_caja_desde_proceso(
      p_id_operacion_proceso := v_id,
      p_tipo_origen := 'EFECTIVIZACION',
      p_tipo_movimiento := 'SALIDA',
      p_id_usuario := p_id_usuario,
      p_nombre_usuario := p_nombre_usuario,
      p_id_estado := p_id_estado
    );

    IF v_caja_result ? 'error' THEN
      RETURN v_caja_result;
    END IF;
  END IF;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_kpi, p_id_usuario);

  RETURN (
    SELECT x
    FROM public.f_get_tb_operacion_proceso(p_id := v_id) AS x
    LIMIT 1
  );
END;
$function$

CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_proceso_excel(p_datos_excel_json jsonb, p_id_codigo_servicio bigint, p_nombre_codigo_servicio character varying, p_id_comunidad bigint, p_nombre_comunidad character varying, p_nombre_tipo_deposito character varying, p_id_empresa_ingreso bigint, p_nombre_empresa_ingreso character varying, p_id_banco bigint, p_id_usuario bigint, p_nombre_usuario character varying DEFAULT NULL::character varying, p_ruta_actual character varying DEFAULT NULL::character varying, p_tipo_recaudacion_sf character varying DEFAULT NULL::character varying, p_nombre_archivo character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_fila record;
  v_username character varying;
  v_estado_pendiente_id bigint;
  v_estado_pendiente_nombre character varying;
  v_estado_error_id bigint;
  v_id_empresa_cuenta_ingreso bigint;
  v_itf_cuenta numeric := 0;
  v_flag_por_sol_comision_banco_ingreso boolean := false;
  v_comision_banco_ingreso numeric := 0;
  v_comision_minimo_banco_ingreso numeric := 0;
  v_comision_igv_banco_ingreso numeric := 0;
  v_flag_retencion_cuenta boolean := false;
  v_flag_fuera_horario boolean := false;
  v_flag_retenido_fila boolean := false;
  v_hora_corte time;
  v_clasificacion_horaria jsonb := '{}'::jsonb;
  v_regla record;
  v_regla_cliente record;
  v_dni_parseado character varying;
  v_tipo_doc character varying;
  v_tipo_documento bigint;
  v_monto numeric;
  v_monto_raw character varying;
  v_monto_normalizado character varying;
  v_ultima_coma integer;
  v_ultimo_punto integer;
  v_fecha_deposito timestamp with time zone;
  v_cliente_id bigint;
  v_cliente_nombre character varying;
  v_cliente_comunidad bigint;
  v_dup_id bigint;
  v_codigo_duplicidad character varying;
  v_es_safetypay boolean := false;
  v_banco_cliente_id bigint;
  v_banco_cliente_nombre character varying;
  v_calc_serv jsonb;
  v_calc_ing jsonb;
  v_calc_sal jsonb;
  v_error_motivo character varying;
  v_new_id bigint;
  v_filas_procesadas integer := 0;
  v_filas_omitidas integer := 0;
  v_filas_error integer := 0;
  v_detalle jsonb := '[]'::jsonb;
  v_excel_nombre_codigo_servicio character varying;
  v_excel_tipo_servicio character varying;
  v_ruta_ingreso jsonb;
  v_id_banco_ruta bigint;
  v_nombre_banco_ruta character varying;
  v_id_empresa_ingreso_final bigint;
  v_nombre_empresa_ingreso_final character varying;
  v_id_banco_ingreso_final bigint;
  v_nombre_banco_ingreso_final character varying;
  v_caja_result jsonb;
  v_tipo_recaudacion_sf character varying;
  v_id_carga_excel bigint;
  v_nombre_archivo_final character varying;
  v_fecha_carga_excel timestamp with time zone;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM public.tb_codigo_servicio cs
    WHERE cs.id = p_id_codigo_servicio
      AND LOWER(BTRIM(cs.nombre)) = 'safetypay'
  ) INTO v_es_safetypay;
  SELECT username INTO v_username
  FROM public.tb_usuario
  WHERE id = p_id_usuario;

  IF NOT FOUND THEN
    v_username := 'Sistema';
  END IF;

  SELECT id, nombre INTO v_estado_pendiente_id, v_estado_pendiente_nombre
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'PENDIENTE'
  LIMIT 1;

  SELECT id INTO v_estado_error_id
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'ERROR'
  LIMIT 1;

  v_excel_nombre_codigo_servicio := p_nombre_codigo_servicio;
  v_excel_tipo_servicio := NULL;
  v_id_empresa_ingreso_final := p_id_empresa_ingreso;
  v_nombre_empresa_ingreso_final := p_nombre_empresa_ingreso;
  v_id_banco_ingreso_final := p_id_banco;
  v_nombre_banco_ingreso_final := NULL;
  IF p_id_empresa_ingreso IS NOT NULL THEN
    SELECT COALESCE(cs.nombre, p_nombre_codigo_servicio), cs.tipo
    INTO v_excel_nombre_codigo_servicio, v_excel_tipo_servicio
    FROM public.tb_empresa e
    CROSS JOIN public.tb_codigo_servicio cs
    WHERE e.id = p_id_empresa_ingreso
      AND cs.id = p_id_codigo_servicio
    LIMIT 1;
  ELSIF p_id_codigo_servicio IS NOT NULL THEN
    SELECT cs.tipo
    INTO v_excel_tipo_servicio
    FROM public.tb_codigo_servicio cs
    WHERE cs.id = p_id_codigo_servicio
    LIMIT 1;
  END IF;

  v_tipo_recaudacion_sf := CASE
    WHEN LOWER(COALESCE(p_ruta_actual, '')) = 'safetypay'
      THEN CASE
        WHEN UPPER(BTRIM(COALESCE(p_tipo_recaudacion_sf, ''))) = 'MANUAL' THEN 'Manual'
        ELSE 'Automatico'
      END
    ELSE NULL
  END;

  IF COALESCE(p_ruta_actual, '') <> '' THEN
    IF LOWER(COALESCE(p_ruta_actual, '')) = 'safetypay' THEN
      v_ruta_ingreso := public.f_get_tb_ruta_operacion_caja_ingreso_principal(p_ruta_actual);

      IF v_ruta_ingreso IS NULL THEN
        RETURN jsonb_build_object(
          'filas_procesadas', 0,
          'filas_omitidas', 0,
          'filas_error', 1,
          'detalle', jsonb_build_array(
            jsonb_build_object(
              'fila', 0,
              'estado', 'ERROR',
              'motivo', 'La ruta SafetyPay no tiene una caja primaria de ingreso configurada'
            )
          )
        );
      END IF;

      IF p_id_empresa_ingreso IS NOT NULL
         AND p_id_empresa_ingreso <> COALESCE((v_ruta_ingreso->>'id_empresa')::bigint, 0) THEN
        RETURN jsonb_build_object(
          'filas_procesadas', 0,
          'filas_omitidas', 0,
          'filas_error', 1,
          'detalle', jsonb_build_array(
            jsonb_build_object(
              'fila', 0,
              'estado', 'ERROR',
              'motivo', 'La empresa seleccionada no coincide con la caja primaria de ingreso de SafetyPay'
            )
          )
        );
      END IF;

      v_id_empresa_ingreso_final := (v_ruta_ingreso->>'id_empresa')::bigint;
      v_nombre_empresa_ingreso_final := v_ruta_ingreso->>'nombre_empresa';
      v_id_banco_ingreso_final := (v_ruta_ingreso->>'id_banco')::bigint;
      v_nombre_banco_ingreso_final := v_ruta_ingreso->>'nombre_banco';
    ELSE
      SELECT b.id, b.nombre
      INTO v_id_banco_ruta, v_nombre_banco_ruta
      FROM public.tb_banco b
      WHERE UPPER(b.nombre) = CASE LOWER(p_ruta_actual)
          WHEN 'bcp' THEN 'BCP'
          WHEN 'bbva' THEN 'BBVA'
          WHEN 'scotiabank' THEN 'SCOTIABANK'
          WHEN 'banbif' THEN 'BANBIF'
          WHEN 'interbank' THEN 'INTERBANK'
          WHEN 'safetypay' THEN 'SAFETYPAY'
          ELSE ''
        END
         OR UPPER(COALESCE(b.nombre_abreviatura, '')) = CASE LOWER(p_ruta_actual)
          WHEN 'bcp' THEN 'BCP'
          WHEN 'bbva' THEN 'BBVA'
          WHEN 'scotiabank' THEN 'SCOTIABANK'
          WHEN 'banbif' THEN 'BANBIF'
          WHEN 'interbank' THEN 'IBK'
          WHEN 'safetypay' THEN 'SFPAY'
          ELSE ''
        END
      LIMIT 1;

      IF v_id_banco_ruta IS NOT NULL THEN
        IF v_id_empresa_ingreso_final IS NULL THEN
          v_ruta_ingreso := public.f_get_tb_ruta_operacion_caja_ingreso_principal(p_ruta_actual);

          IF v_ruta_ingreso IS NULL THEN
            RETURN jsonb_build_object(
              'filas_procesadas', 0,
              'filas_omitidas', 0,
              'filas_error', 1,
              'detalle', jsonb_build_array(
                jsonb_build_object(
                  'fila', 0,
                  'estado', 'ERROR',
                  'motivo', 'Selecciona una empresa de ingreso para la ruta actual'
                )
              )
            );
          END IF;

          v_id_empresa_ingreso_final := (v_ruta_ingreso->>'id_empresa')::bigint;
          v_nombre_empresa_ingreso_final := v_ruta_ingreso->>'nombre_empresa';
        END IF;

        IF v_nombre_empresa_ingreso_final IS NULL THEN
          SELECT e.nombre
          INTO v_nombre_empresa_ingreso_final
          FROM public.tb_empresa e
          WHERE e.id = v_id_empresa_ingreso_final
          LIMIT 1;
        END IF;

        v_id_banco_ingreso_final := v_id_banco_ruta;
        v_nombre_banco_ingreso_final := v_nombre_banco_ruta;
      ELSE
        v_ruta_ingreso := public.f_get_tb_ruta_operacion_caja_ingreso_principal(p_ruta_actual);

        IF v_ruta_ingreso IS NULL THEN
          RETURN jsonb_build_object(
            'filas_procesadas', 0,
            'filas_omitidas', 0,
            'filas_error', 1,
            'detalle', jsonb_build_array(
              jsonb_build_object(
                'fila', 0,
                'estado', 'ERROR',
                'motivo', 'La ruta actual no tiene una caja primaria de ingreso configurada'
              )
            )
          );
        END IF;

        IF p_id_empresa_ingreso IS NOT NULL
           AND p_id_empresa_ingreso <> COALESCE((v_ruta_ingreso->>'id_empresa')::bigint, 0) THEN
          RETURN jsonb_build_object(
            'filas_procesadas', 0,
            'filas_omitidas', 0,
            'filas_error', 1,
            'detalle', jsonb_build_array(
              jsonb_build_object(
                'fila', 0,
                'estado', 'ERROR',
                'motivo', 'La empresa seleccionada no coincide con la caja primaria de ingreso de la ruta'
              )
            )
          );
        END IF;

        v_id_empresa_ingreso_final := (v_ruta_ingreso->>'id_empresa')::bigint;
        v_nombre_empresa_ingreso_final := v_ruta_ingreso->>'nombre_empresa';
        v_id_banco_ingreso_final := (v_ruta_ingreso->>'id_banco')::bigint;
        v_nombre_banco_ingreso_final := v_ruta_ingreso->>'nombre_banco';
      END IF;
    END IF;
  END IF;

  SELECT
    ecb.id,
    ecb.comision_itf_ingreso_salida,
    ecb.flag_por_sol_comision_banco_ingreso,
    ecb.comision_banco_ingreso,
    ecb.comision_minimo_banco_ingreso,
    ecb.comision_igv_banco_ingreso
  INTO
    v_id_empresa_cuenta_ingreso,
    v_itf_cuenta,
    v_flag_por_sol_comision_banco_ingreso,
    v_comision_banco_ingreso,
    v_comision_minimo_banco_ingreso,
    v_comision_igv_banco_ingreso
  FROM public.tb_empresa_cuenta_bancaria ecb
  WHERE ecb.id_empresa = v_id_empresa_ingreso_final
    AND ecb.id_banco = v_id_banco_ingreso_final
  LIMIT 1;

  IF v_id_empresa_cuenta_ingreso IS NULL THEN
    RETURN jsonb_build_object(
      'filas_procesadas', 0,
      'filas_omitidas', 0,
      'filas_error', 1,
      'detalle', jsonb_build_array(
        jsonb_build_object(
          'fila', 0,
          'estado', 'ERROR',
      'motivo', 'No existe una cuenta bancaria de ingreso para la empresa y banco definidos por la ruta'
        )
      )
    );
  END IF;

  v_nombre_archivo_final := COALESCE(NULLIF(BTRIM(p_nombre_archivo), ''), 'Archivo sin nombre');

  INSERT INTO public.tb_operacion_carga_excel (
    nombre_archivo,
    ruta,
    id_empresa_ingreso,
    nombre_empresa_ingreso,
    id_empresa_cuenta_ingreso,
    id_banco,
    nombre_banco,
    id_usuario,
    nombre_usuario
  )
  VALUES (
    v_nombre_archivo_final,
    p_ruta_actual,
    v_id_empresa_ingreso_final,
    v_nombre_empresa_ingreso_final,
    v_id_empresa_cuenta_ingreso,
    v_id_banco_ingreso_final,
    COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
    p_id_usuario,
    v_username
  )
  RETURNING id, fecha_carga INTO v_id_carga_excel, v_fecha_carga_excel;

  -- Los movimientos y saldos siguen aplicandose por fila; el KPI de caja se sincroniza al final.
  PERFORM set_config('app.defer_kpi_sync', 'on', true);

  FOR v_fila IN
    SELECT *
    FROM jsonb_to_recordset(p_datos_excel_json) AS x(
      dni text,
      monto text,
      codigo_operacion text,
      fecha_pago text,
      hora_proceso text,
      nombre_cliente_banco_ingreso text,
      estado text
    )
  LOOP
    v_error_motivo := NULL;
    v_dni_parseado := NULL;
    v_monto := 0;
    v_fecha_deposito := NULL;
    v_cliente_id := NULL;
    v_cliente_nombre := NULL;
    v_cliente_comunidad := NULL;
    v_banco_cliente_id := NULL;
    v_banco_cliente_nombre := NULL;

    IF LOWER(COALESCE(p_ruta_actual, '')) = 'safetypay'
       AND BTRIM(COALESCE(v_fila.estado, '')) <> ''
       AND UPPER(TRANSLATE(BTRIM(COALESCE(v_fila.estado, '')), 'ÁÉÍÓÚÜáéíóúü', 'AEIOUUaeiouu')) NOT IN ('PAGADO', 'COMPRA COMPLETADA') THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
        'codigo_operacion', v_fila.codigo_operacion,
        'estado', 'OMITIDO',
        'estado_excel', v_fila.estado,
        'motivo', 'SafetyPay solo procesa filas con estado Pagado o Compra completada'
      );
      v_filas_omitidas := v_filas_omitidas + 1;
      CONTINUE;
    END IF;

    BEGIN
      SELECT valor, tipo
      INTO v_dni_parseado, v_tipo_doc
      FROM public.f_get_tb_parse_documento(
        p_raw := COALESCE(v_fila.dni, ''),
        p_id_codigo_servicio := p_id_codigo_servicio
      );
    EXCEPTION WHEN OTHERS THEN
      v_error_motivo := 'DNI invÃ¡lido: ' || COALESCE(v_fila.dni, 'vacÃ­o');
    END;

    IF v_error_motivo IS NULL THEN
      BEGIN
        v_monto_raw := BTRIM(COALESCE(v_fila.monto, '0'));

        -- Excel puede enviar el resultado como =DECIMAL("2,000.00").
        IF v_monto_raw ~ '^\s*=' THEN
          v_monto_raw := REGEXP_REPLACE(
            v_monto_raw,
            '^.*\(\s*"?([^")]+)"?\s*\).*$','\1'
          );
        END IF;

        v_monto_raw := REGEXP_REPLACE(v_monto_raw, '[^0-9,.-]', '', 'g');
        v_monto_normalizado := v_monto_raw;
        v_ultima_coma := LENGTH(v_monto_raw) - STRPOS(REVERSE(v_monto_raw), ',') + 1;
        v_ultimo_punto := LENGTH(v_monto_raw) - STRPOS(REVERSE(v_monto_raw), '.') + 1;

        IF STRPOS(v_monto_raw, ',') > 0 AND STRPOS(v_monto_raw, '.') > 0 THEN
          IF v_ultima_coma > v_ultimo_punto THEN
            v_monto_normalizado := REPLACE(REPLACE(v_monto_raw, '.', ''), ',', '.');
          ELSE
            v_monto_normalizado := REPLACE(v_monto_raw, ',', '');
          END IF;
        ELSIF STRPOS(v_monto_raw, ',') > 0 THEN
          IF LENGTH(v_monto_raw) - v_ultima_coma <= 2
             AND LENGTH(v_monto_raw) - LENGTH(REPLACE(v_monto_raw, ',', '')) = 1 THEN
            v_monto_normalizado := REPLACE(v_monto_raw, ',', '.');
          ELSE
            v_monto_normalizado := REPLACE(v_monto_raw, ',', '');
          END IF;
        END IF;

        v_monto := COALESCE(NULLIF(v_monto_normalizado, '')::numeric, 0);
        IF v_monto < 0 THEN
          RAISE EXCEPTION 'monto negativo';
        END IF;
        v_monto := ROUND(v_monto, 2);
      EXCEPTION WHEN OTHERS THEN
        v_error_motivo := 'Monto invÃ¡lido: ' || COALESCE(v_fila.monto, 'vacÃ­o');
      END;
    END IF;

    IF v_error_motivo IS NULL THEN
      BEGIN
        v_fecha_deposito := public.f_get_tb_parsear_fecha(v_fila.fecha_pago)::timestamp with time zone;
        IF v_fecha_deposito IS NULL THEN
          v_fecha_deposito := NOW();
        ELSIF v_fecha_deposito::time = '00:00:00'::time THEN
          IF COALESCE(v_fila.hora_proceso, '') <> '' THEN
            -- BCP entrega la hora en horario local de Lima. Convertirla
            -- explicitamente evita interpretarla como UTC.
            BEGIN
              v_fecha_deposito := (
                v_fecha_deposito::date + v_fila.hora_proceso::time
              ) AT TIME ZONE 'America/Lima';
            EXCEPTION WHEN OTHERS THEN
              -- Una hora mal formada no debe bloquear la carga. Se conserva
              -- la fecha valida y se usa la hora local actual como respaldo.
              v_fecha_deposito := (
                v_fecha_deposito::date + (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::time
              ) AT TIME ZONE 'America/Lima';
            END;
          ELSE
            v_fecha_deposito := (
              v_fecha_deposito::date + (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::time
            ) AT TIME ZONE 'America/Lima';
          END IF;
        END IF;
      EXCEPTION WHEN OTHERS THEN
        -- La fecha tambien es informativa para este flujo: si no se puede
        -- interpretar, registrar la operacion con la fecha/hora actual.
        v_fecha_deposito := NOW();
      END;
    END IF;

    IF v_error_motivo IS NULL THEN
      v_codigo_duplicidad := NULLIF(BTRIM(COALESCE(v_fila.codigo_operacion, '')), '');
    -- Solo se normaliza la clave; se guarda el código original.
    IF v_es_safetypay AND v_codigo_duplicidad ~ '^[0-9]+$' THEN
      v_codigo_duplicidad := COALESCE(NULLIF(LTRIM(v_codigo_duplicidad, '0'), ''), '0');
    END IF;
      IF v_codigo_duplicidad IS NOT NULL THEN
        -- Fast path: duplicated rows do not need to wait for an advisory lock.
        SELECT id
        INTO v_dup_id
        FROM public.tb_operacion_proceso
        WHERE id_codigo_servicio = p_id_codigo_servicio
          AND ROUND(COALESCE(monto_deposito_cliente, 0)::numeric, 2) = ROUND(COALESCE(v_monto, 0)::numeric, 2)
          AND (CASE
            WHEN v_es_safetypay AND BTRIM(COALESCE(codigo_operacion_deposito_cliente, '')) ~ '^[0-9]+$'
              THEN COALESCE(NULLIF(LTRIM(BTRIM(codigo_operacion_deposito_cliente), '0'), ''), '0')
            ELSE UPPER(BTRIM(COALESCE(codigo_operacion_deposito_cliente, '')))
          END) = UPPER(v_codigo_duplicidad)
          AND fecha_deposito_cliente >= (v_fecha_deposito::date - 7)
          AND fecha_deposito_cliente < (v_fecha_deposito::date + 8)
        LIMIT 1;

        IF v_dup_id IS NULL THEN
          -- The second lookup after the transaction lock preserves idempotency
          -- when two Excel loads insert the same deposit concurrently.
          PERFORM pg_advisory_xact_lock(
            hashtextextended(
              CONCAT_WS('|', p_id_codigo_servicio::text, UPPER(v_codigo_duplicidad), ROUND(COALESCE(v_monto, 0)::numeric, 2)::text),
              0
            )
          );

          SELECT id
          INTO v_dup_id
          FROM public.tb_operacion_proceso
          WHERE id_codigo_servicio = p_id_codigo_servicio
            AND ROUND(COALESCE(monto_deposito_cliente, 0)::numeric, 2) = ROUND(COALESCE(v_monto, 0)::numeric, 2)
            AND (CASE
            WHEN v_es_safetypay AND BTRIM(COALESCE(codigo_operacion_deposito_cliente, '')) ~ '^[0-9]+$'
              THEN COALESCE(NULLIF(LTRIM(BTRIM(codigo_operacion_deposito_cliente), '0'), ''), '0')
            ELSE UPPER(BTRIM(COALESCE(codigo_operacion_deposito_cliente, '')))
          END) = UPPER(v_codigo_duplicidad)
            AND fecha_deposito_cliente >= (v_fecha_deposito::date - 7)
            AND fecha_deposito_cliente < (v_fecha_deposito::date + 8)
          LIMIT 1;
        END IF;
      ELSE
        v_dup_id := NULL;
      END IF;

      IF v_dup_id IS NOT NULL THEN
        v_detalle := v_detalle || jsonb_build_object(
          'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
          'codigo_operacion', v_fila.codigo_operacion,
          'estado', 'OMITIDO',
          'motivo', 'Duplicado por monto, codigo de operacion, servicio y ventana de deposito de 7 dias',
          'id_operacion', v_dup_id
        );
        v_filas_omitidas := v_filas_omitidas + 1;
        CONTINUE;
      END IF;
    END IF;

    IF v_error_motivo IS NULL THEN
      v_clasificacion_horaria := public.f_get_tb_operacion_retencion_hardcodeada(
        v_id_empresa_ingreso_final,
        v_id_empresa_cuenta_ingreso,
        v_id_banco_ingreso_final,
        v_fecha_deposito
      );
      v_flag_fuera_horario := COALESCE((v_clasificacion_horaria->>'flag_fuera_horario')::boolean, false);
      v_flag_retenido_fila := COALESCE((v_clasificacion_horaria->>'flag_retenido')::boolean, false);
    END IF;

    IF v_error_motivo IS NOT NULL THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
        'dni', v_fila.dni,
        'monto', v_fila.monto,
        'codigo_operacion', v_fila.codigo_operacion,
        'fecha_pago', v_fila.fecha_pago,
        'estado', 'ERROR',
        'error_motivo', v_error_motivo
      );
      v_filas_error := v_filas_error + 1;
      CONTINUE;
    END IF;

    IF COALESCE(v_dni_parseado, '') <> '' THEN
      v_tipo_documento := public.f_get_tb_documento_tipo_codigo(v_tipo_doc);
      SELECT id, nombre, id_comunidad
      INTO v_cliente_id, v_cliente_nombre, v_cliente_comunidad
      FROM public.tb_cliente
      WHERE tipo_documento = v_tipo_documento
        AND numero_documento = v_dni_parseado
      LIMIT 1;

      IF v_cliente_id IS NULL THEN
        SELECT id, nombre
        INTO v_cliente_id, v_cliente_nombre
        FROM (
          SELECT *
          FROM jsonb_to_record(
            public.f_post_tb_cliente(
              p_tipo_documento := v_tipo_documento,
              p_numero_documento := v_dni_parseado,
              p_nombre := '',
              p_id_comunidad := p_id_comunidad,
              p_id_estado := (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1),
              p_id_usuario := p_id_usuario
            )
          ) AS x(id bigint, nombre character varying)
        ) z;
        v_cliente_comunidad := p_id_comunidad;
      END IF;
    END IF;

    SELECT b.id, b.nombre
    INTO v_banco_cliente_id, v_banco_cliente_nombre
    FROM public.tb_banco b
    WHERE b.id = v_id_banco_ingreso_final
       OR UPPER(COALESCE(v_fila.nombre_cliente_banco_ingreso, '')) LIKE '%' || UPPER(COALESCE(b.nombre, '')) || '%'
       OR UPPER(COALESCE(v_fila.nombre_cliente_banco_ingreso, '')) LIKE '%' || UPPER(COALESCE(b.nombre_abreviatura, '')) || '%'
       OR EXISTS (
         SELECT 1
         FROM jsonb_array_elements_text(COALESCE(b.nombre_equivalencia, '[]'::jsonb)) eq(valor)
         WHERE UPPER(COALESCE(v_fila.nombre_cliente_banco_ingreso, '')) LIKE '%' || UPPER(eq.valor) || '%'
       )
    ORDER BY CASE WHEN b.id = v_id_banco_ingreso_final THEN 0 ELSE 1 END, b.id
    LIMIT 1;

    IF v_banco_cliente_id IS NULL THEN
      v_banco_cliente_id := v_id_banco_ingreso_final;
      SELECT nombre INTO v_banco_cliente_nombre
      FROM public.tb_banco
      WHERE id = v_id_banco_ingreso_final;
    END IF;

    SELECT r.*
    INTO v_regla
    FROM public.tb_reglas_efectivizacion r
    WHERE r.id_codigo_servicio = p_id_codigo_servicio
      AND r.id_banco = v_id_banco_ingreso_final
      AND r.id_comunidad = COALESCE(v_cliente_comunidad, p_id_comunidad)
      AND (p_nombre_tipo_deposito IS NULL OR r.tipo_deposito = p_nombre_tipo_deposito)
      AND r.id_estado = (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1)
    LIMIT 1;

    IF v_regla.id IS NULL THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
        'codigo_operacion', v_fila.codigo_operacion,
        'estado', 'ERROR',
        'motivo', 'No se encontrÃ³ una regla activa de efectivizaciÃ³n'
      );
      v_filas_error := v_filas_error + 1;
      CONTINUE;
    END IF;

    IF UPPER(BTRIM(COALESCE(v_excel_tipo_servicio, ''))) = 'EFECTIVIZACION'
       AND LOWER(BTRIM(COALESCE(p_ruta_actual, ''))) IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay') THEN
      v_calc_serv := public.f_get_tb_operacion_comision_efectivizacion_cliente(
        v_cliente_id,
        v_monto,
        v_regla.comision_servicio,
        v_regla.monto_minimo_deposito_servicio,
        v_regla.comision_minima_servicio
      );
    ELSE
      v_calc_serv := public.f_get_tb_operacion_calculo_comision_servicio(
        v_monto,
        v_regla.comision_servicio,
        v_regla.monto_minimo_deposito_servicio,
        v_regla.comision_minima_servicio,
        0
      ) || jsonb_build_object(
        'comision_servicio', v_regla.comision_servicio,
        'monto_minimo_deposito_servicio', v_regla.monto_minimo_deposito_servicio,
        'comision_minima_servicio', v_regla.comision_minima_servicio,
        'comision_monto_extra_servicio', 0
      );
    END IF;

    v_calc_ing := public.f_get_tb_operacion_calculo_comision_banco_ingreso(
      v_flag_por_sol_comision_banco_ingreso,
      v_monto,
      v_comision_banco_ingreso,
      v_comision_minimo_banco_ingreso,
      v_comision_igv_banco_ingreso,
      v_itf_cuenta
    );

    v_calc_sal := public.f_get_tb_operacion_calculo_comision_banco_salida(
      (v_calc_serv->>'monto_transferencia_cliente')::numeric,
      0,
      0,
      v_itf_cuenta,
      v_id_empresa_ingreso_final,
      v_id_empresa_cuenta_ingreso,
      v_id_banco_ingreso_final,
      v_id_banco_ingreso_final
    );

    INSERT INTO public.tb_operacion_proceso (
      id_codigo_servicio,
      nombre_codigo_servicio,
      tipo_servicio,
      id_comunidad,
      nombre_comunidad,
      nombre_tipo_deposito,
      id_cliente,
      dni_cliente,
      nombre_cliente,
      id_banco_cliente,
      nombre_banco_cliente,
      monto_deposito_cliente,
      codigo_operacion_deposito_cliente,
      fecha_deposito_cliente,
      id_empresa_ingreso,
      nombre_empresa_ingreso,
      id_empresa_cuenta_ingreso,
      id_banco_empresa_cuenta_ingreso,
      nombre_banco_empresa_cuenta_ingreso,
      flag_por_sol_comision_banco_ingreso,
      comision_banco_ingreso,
      comision_minimo_banco_ingreso,
      comision_igv_banco_ingreso,
      resultado_comision_banco_ingreso,
      monto_itf_ingreso,
      comision_servicio,
      monto_minimo_deposito_servicio,
      comision_minima_servicio,
      comision_monto_extra_servicio,
      resultado_comision_servicio,
      id_empresa_salida,
      nombre_empresa_salida,
      id_empresa_cuenta_salida,
      id_banco_empresa_cuenta_salida,
      nombre_banco_empresa_cuenta_salida,
      comision_transf_banco_salida,
      comision_transf_inter_banco_salida,
      resultado_comision_banco_salida,
      monto_transferencia_cliente,
      monto_itf_salida,
      id_banco_cliente_transferencia,
      nombre_banco_cliente_transferencia,
      id_estado,
      nombre_estado,
      id_usuario,
      nombre_usuario,
      id_usuario_gestor,
      nombre_usuario_gestor,
      ruta_origen,
      ruta_destino,
      flag_derivado,
      flag_retenido,
      fecha_retencion,
      id_usuario_retiene,
      nombre_usuario_retiene,
      motivo_retencion,
      flag_fuera_horario,
      fecha_fuera_horario,
      id_usuario_fuera_horario,
      motivo_fuera_horario,
      fecha_pendiente,
      tipo_recaudacion_sf,
      id_carga_excel,
      nombre_carga_excel,
      fecha_carga_excel,
      tipo_facturacion
    )
    VALUES (
      p_id_codigo_servicio,
      v_excel_nombre_codigo_servicio,
      v_excel_tipo_servicio,
      COALESCE(v_cliente_comunidad, p_id_comunidad),
      COALESCE((SELECT nombre FROM public.tb_comunidad WHERE id = COALESCE(v_cliente_comunidad, p_id_comunidad) LIMIT 1), p_nombre_comunidad),
      v_regla.tipo_deposito,
      v_cliente_id,
      v_dni_parseado,
      COALESCE(v_cliente_nombre, ''),
      v_banco_cliente_id,
      v_banco_cliente_nombre,
      v_monto,
      COALESCE(v_fila.codigo_operacion, ''),
      v_fecha_deposito,
      v_id_empresa_ingreso_final,
      v_nombre_empresa_ingreso_final,
      v_id_empresa_cuenta_ingreso,
      v_id_banco_ingreso_final,
      COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
      v_flag_por_sol_comision_banco_ingreso,
      v_comision_banco_ingreso,
      v_comision_minimo_banco_ingreso,
      v_comision_igv_banco_ingreso,
      (v_calc_ing->>'resultado_comision_banco_ingreso')::numeric,
      v_itf_cuenta,
      (v_calc_serv->>'comision_servicio')::numeric,
      (v_calc_serv->>'monto_minimo_deposito_servicio')::numeric,
      (v_calc_serv->>'comision_minima_servicio')::numeric,
      (v_calc_serv->>'comision_monto_extra_servicio')::numeric,
      (v_calc_serv->>'resultado_comision_servicio')::numeric,
      v_id_empresa_ingreso_final,
      v_nombre_empresa_ingreso_final,
      v_id_empresa_cuenta_ingreso,
      v_id_banco_ingreso_final,
      COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
      0,
      0,
      (v_calc_sal->>'resultado_comision_banco_salida')::numeric,
      (v_calc_serv->>'monto_transferencia_cliente')::numeric,
      v_itf_cuenta,
      v_id_banco_ingreso_final,
      COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
      v_estado_pendiente_id,
      v_estado_pendiente_nombre,
      p_id_usuario,
      v_username,
      p_id_usuario,
      v_username,
      p_ruta_actual,
      COALESCE(p_ruta_actual, NULL),
      false,
      v_flag_retenido_fila,
      CASE WHEN v_flag_retenido_fila THEN NOW() ELSE NULL END,
      CASE WHEN v_flag_retenido_fila THEN p_id_usuario ELSE NULL END,
      CASE WHEN v_flag_retenido_fila THEN v_username ELSE NULL END,
      CASE
        WHEN v_flag_retenido_fila
          THEN 'Retencion automatica por cuenta bancaria'
        ELSE NULL
      END,
      v_flag_fuera_horario,
      CASE WHEN v_flag_fuera_horario THEN NOW() ELSE NULL END,
      CASE WHEN v_flag_fuera_horario THEN p_id_usuario ELSE NULL END,
      CASE WHEN v_flag_fuera_horario THEN COALESCE(v_clasificacion_horaria->>'motivo', 'Fuera de horario') ELSE NULL END,
      NOW(),
      v_tipo_recaudacion_sf,
      v_id_carga_excel,
      v_nombre_archivo_final,
      v_fecha_carga_excel,
      'Boleta'
    )
    RETURNING id INTO v_new_id;

    v_caja_result := public.f_post_tb_operacion_caja_desde_proceso(
      p_id_operacion_proceso := v_new_id,
      p_tipo_origen := 'EFECTIVIZACION',
      p_tipo_movimiento := 'INGRESO',
      p_id_usuario := p_id_usuario,
      p_nombre_usuario := v_username,
      p_id_estado := v_estado_pendiente_id
    );

    IF v_caja_result ? 'error' THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
        'codigo_operacion', v_fila.codigo_operacion,
        'estado', 'ERROR',
        'id_operacion', v_new_id,
        'motivo', v_caja_result->>'error'
      );
      v_filas_error := v_filas_error + 1;
      CONTINUE;
    END IF;

    v_detalle := v_detalle || jsonb_build_object(
      'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
      'codigo_operacion', v_fila.codigo_operacion,
      'estado', 'PROCESADO',
      'id_operacion', v_new_id
    );
    v_filas_procesadas := v_filas_procesadas + 1;
  END LOOP;

  IF v_id_carga_excel IS NOT NULL THEN
    IF v_filas_procesadas = 0
       AND NOT EXISTS (
         SELECT 1
         FROM public.tb_operacion_proceso
         WHERE id_carga_excel = v_id_carga_excel
       ) THEN
      DELETE FROM public.tb_operacion_carga_excel
      WHERE id = v_id_carga_excel;
    ELSE
      UPDATE public.tb_operacion_carga_excel
      SET filas_procesadas = v_filas_procesadas,
          filas_omitidas = v_filas_omitidas,
          filas_error = v_filas_error
      WHERE id = v_id_carga_excel;
    END IF;
  END IF;

  PERFORM set_config('app.defer_kpi_sync', 'off', true);

  IF v_filas_procesadas > 0 THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(p_ruta_actual, p_id_usuario);
  END IF;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(p_ruta_actual, p_id_usuario);

  RETURN jsonb_build_object(
    'filas_procesadas', v_filas_procesadas,
    'filas_omitidas', v_filas_omitidas,
    'filas_error', v_filas_error,
    'detalle', v_detalle
  );
END;
$function$

CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_proceso_excel_ganancia(p_datos_excel_json jsonb, p_id_codigo_servicio bigint, p_nombre_codigo_servicio character varying, p_id_comunidad bigint, p_nombre_comunidad character varying, p_nombre_tipo_deposito character varying, p_id_empresa_ingreso bigint, p_nombre_empresa_ingreso character varying, p_id_banco bigint, p_id_usuario bigint, p_nombre_usuario character varying DEFAULT NULL::character varying, p_ruta_actual character varying DEFAULT NULL::character varying, p_nombre_archivo character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_fila record;
  v_username character varying;
  v_estado_pagado_id bigint;
  v_estado_pagado_nombre character varying;
  v_dni_parseado character varying;
  v_tipo_doc character varying;
  v_tipo_documento bigint;
  v_monto numeric;
  v_monto_raw character varying;
  v_monto_normalizado character varying;
  v_ultima_coma integer;
  v_ultimo_punto integer;
  v_fecha_deposito timestamp with time zone;
  v_cliente_id bigint;
  v_cliente_nombre character varying;
  v_dup_id bigint;
  v_codigo_duplicidad character varying;
  v_es_safetypay boolean := false;
  v_id_empresa_cuenta_ingreso bigint;
  v_itf_cuenta numeric := 0;
  v_flag_por_sol_comision_banco_ingreso boolean := false;
  v_flag_fuera_horario boolean := false;
  v_flag_retenido_fila boolean := false;
  v_hora_corte time;
  v_clasificacion_horaria jsonb := '{}'::jsonb;
  v_comision_banco_ingreso numeric := 0;
  v_comision_minimo_banco_ingreso numeric := 0;
  v_comision_igv_banco_ingreso numeric := 0;
  v_calc_ing jsonb;
  v_new_id bigint;
  v_detalle jsonb := '[]'::jsonb;
  v_filas_procesadas integer := 0;
  v_filas_omitidas integer := 0;
  v_filas_error integer := 0;
  v_excel_nombre_codigo_servicio character varying;
  v_excel_tipo_servicio character varying;
  v_ruta_ingreso jsonb;
  v_id_banco_ruta bigint;
  v_nombre_banco_ruta character varying;
  v_id_empresa_ingreso_final bigint;
  v_nombre_empresa_ingreso_final character varying;
  v_id_banco_ingreso_final bigint;
  v_nombre_banco_ingreso_final character varying;
  v_caja_result jsonb;
  v_id_carga_excel bigint;
  v_nombre_archivo_final character varying;
  v_fecha_carga_excel timestamp with time zone;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM public.tb_codigo_servicio cs
    WHERE cs.id = p_id_codigo_servicio
      AND LOWER(BTRIM(cs.nombre)) = 'safetypay'
  ) INTO v_es_safetypay;
  SELECT username INTO v_username
  FROM public.tb_usuario
  WHERE id = p_id_usuario;

  IF NOT FOUND THEN
    v_username := 'Sistema';
  END IF;

  SELECT id, nombre INTO v_estado_pagado_id, v_estado_pagado_nombre
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'PAGADO'
  LIMIT 1;

  v_excel_nombre_codigo_servicio := p_nombre_codigo_servicio;
  v_excel_tipo_servicio := NULL;
  v_id_empresa_ingreso_final := p_id_empresa_ingreso;
  v_nombre_empresa_ingreso_final := p_nombre_empresa_ingreso;
  v_id_banco_ingreso_final := p_id_banco;
  v_nombre_banco_ingreso_final := NULL;
  IF p_id_empresa_ingreso IS NOT NULL THEN
    SELECT COALESCE(cs.nombre, p_nombre_codigo_servicio), cs.tipo
    INTO v_excel_nombre_codigo_servicio, v_excel_tipo_servicio
    FROM public.tb_empresa e
    CROSS JOIN public.tb_codigo_servicio cs
    WHERE e.id = p_id_empresa_ingreso
      AND cs.id = p_id_codigo_servicio
    LIMIT 1;
  ELSIF p_id_codigo_servicio IS NOT NULL THEN
    SELECT cs.tipo
    INTO v_excel_tipo_servicio
    FROM public.tb_codigo_servicio cs
    WHERE cs.id = p_id_codigo_servicio
    LIMIT 1;
  END IF;

  IF COALESCE(p_ruta_actual, '') <> '' THEN
    SELECT b.id, b.nombre
    INTO v_id_banco_ruta, v_nombre_banco_ruta
    FROM public.tb_banco b
    WHERE UPPER(b.nombre) = CASE LOWER(p_ruta_actual)
        WHEN 'bcp' THEN 'BCP'
        WHEN 'bbva' THEN 'BBVA'
        WHEN 'scotiabank' THEN 'SCOTIABANK'
        WHEN 'banbif' THEN 'BANBIF'
        WHEN 'interbank' THEN 'INTERBANK'
        WHEN 'safetypay' THEN 'SAFETYPAY'
        ELSE ''
      END
       OR UPPER(COALESCE(b.nombre_abreviatura, '')) = CASE LOWER(p_ruta_actual)
        WHEN 'bcp' THEN 'BCP'
        WHEN 'bbva' THEN 'BBVA'
        WHEN 'scotiabank' THEN 'SCOTIABANK'
        WHEN 'banbif' THEN 'BANBIF'
        WHEN 'interbank' THEN 'IBK'
        WHEN 'safetypay' THEN 'SFPAY'
        ELSE ''
      END
    LIMIT 1;

    IF v_id_banco_ruta IS NOT NULL THEN
      IF v_id_empresa_ingreso_final IS NULL THEN
        v_ruta_ingreso := public.f_get_tb_ruta_operacion_caja_ingreso_principal(p_ruta_actual);

        IF v_ruta_ingreso IS NULL THEN
          RETURN jsonb_build_object(
            'filas_procesadas', 0,
            'filas_omitidas', 0,
            'filas_error', 1,
            'detalle', jsonb_build_array(
              jsonb_build_object(
                'fila', 0,
                'estado', 'ERROR',
                'motivo', 'Selecciona una empresa de ingreso para la ruta actual'
              )
            )
          );
        END IF;

        v_id_empresa_ingreso_final := (v_ruta_ingreso->>'id_empresa')::bigint;
        v_nombre_empresa_ingreso_final := v_ruta_ingreso->>'nombre_empresa';
      END IF;

      IF v_nombre_empresa_ingreso_final IS NULL THEN
        SELECT e.nombre
        INTO v_nombre_empresa_ingreso_final
        FROM public.tb_empresa e
        WHERE e.id = v_id_empresa_ingreso_final
        LIMIT 1;
      END IF;

      v_id_banco_ingreso_final := v_id_banco_ruta;
      v_nombre_banco_ingreso_final := v_nombre_banco_ruta;
    ELSE
      v_ruta_ingreso := public.f_get_tb_ruta_operacion_caja_ingreso_principal(p_ruta_actual);

      IF v_ruta_ingreso IS NULL THEN
        RETURN jsonb_build_object(
          'filas_procesadas', 0,
          'filas_omitidas', 0,
          'filas_error', 1,
          'detalle', jsonb_build_array(
            jsonb_build_object(
              'fila', 0,
              'estado', 'ERROR',
              'motivo', 'La ruta actual no tiene una caja primaria de ingreso configurada'
            )
          )
        );
      END IF;

      IF p_id_empresa_ingreso IS NOT NULL
         AND p_id_empresa_ingreso <> COALESCE((v_ruta_ingreso->>'id_empresa')::bigint, 0) THEN
        RETURN jsonb_build_object(
          'filas_procesadas', 0,
          'filas_omitidas', 0,
          'filas_error', 1,
          'detalle', jsonb_build_array(
            jsonb_build_object(
              'fila', 0,
              'estado', 'ERROR',
              'motivo', 'La empresa seleccionada no coincide con la caja primaria de ingreso de la ruta'
            )
          )
        );
      END IF;

      v_id_empresa_ingreso_final := (v_ruta_ingreso->>'id_empresa')::bigint;
      v_nombre_empresa_ingreso_final := v_ruta_ingreso->>'nombre_empresa';
      v_id_banco_ingreso_final := (v_ruta_ingreso->>'id_banco')::bigint;
      v_nombre_banco_ingreso_final := v_ruta_ingreso->>'nombre_banco';
    END IF;
  END IF;

  SELECT
    ecb.id,
    ecb.comision_itf_ingreso_salida,
    ecb.flag_por_sol_comision_banco_ingreso,
    ecb.comision_banco_ingreso,
    ecb.comision_minimo_banco_ingreso,
    ecb.comision_igv_banco_ingreso
  INTO
    v_id_empresa_cuenta_ingreso,
    v_itf_cuenta,
    v_flag_por_sol_comision_banco_ingreso,
    v_comision_banco_ingreso,
    v_comision_minimo_banco_ingreso,
    v_comision_igv_banco_ingreso
  FROM public.tb_empresa_cuenta_bancaria ecb
  WHERE ecb.id_empresa = v_id_empresa_ingreso_final
    AND ecb.id_banco = v_id_banco_ingreso_final
  LIMIT 1;

  IF v_id_empresa_cuenta_ingreso IS NULL THEN
    RETURN jsonb_build_object(
      'filas_procesadas', 0,
      'filas_omitidas', 0,
      'filas_error', 1,
      'detalle', jsonb_build_array(
        jsonb_build_object(
          'fila', 0,
          'estado', 'ERROR',
      'motivo', 'No existe una cuenta bancaria de ingreso para la empresa y banco definidos por la ruta'
        )
      )
    );
  END IF;

  v_nombre_archivo_final := COALESCE(NULLIF(BTRIM(p_nombre_archivo), ''), 'Archivo sin nombre');

  INSERT INTO public.tb_operacion_carga_excel (
    nombre_archivo,
    ruta,
    id_empresa_ingreso,
    nombre_empresa_ingreso,
    id_empresa_cuenta_ingreso,
    id_banco,
    nombre_banco,
    id_usuario,
    nombre_usuario
  )
  VALUES (
    v_nombre_archivo_final,
    p_ruta_actual,
    v_id_empresa_ingreso_final,
    v_nombre_empresa_ingreso_final,
    v_id_empresa_cuenta_ingreso,
    v_id_banco_ingreso_final,
    COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
    p_id_usuario,
    v_username
  )
  RETURNING id, fecha_carga INTO v_id_carga_excel, v_fecha_carga_excel;

  -- Los movimientos y saldos siguen aplicandose por fila; el KPI de caja se sincroniza al final.
  PERFORM set_config('app.defer_kpi_sync', 'on', true);

  FOR v_fila IN
    SELECT *
    FROM jsonb_to_recordset(p_datos_excel_json) AS x(
      dni text,
      monto text,
      codigo_operacion text,
      fecha_pago text,
      hora_proceso text,
      nombre_cliente_banco_ingreso text,
      estado text
    )
  LOOP
    BEGIN
      SELECT valor, tipo
      INTO v_dni_parseado, v_tipo_doc
      FROM public.f_get_tb_parse_documento(
        p_raw := COALESCE(v_fila.dni, ''),
        p_id_codigo_servicio := p_id_codigo_servicio
      );
    EXCEPTION WHEN OTHERS THEN
      v_dni_parseado := '';
    END;

    BEGIN
      v_monto_raw := BTRIM(COALESCE(v_fila.monto, '0'));

      -- Excel puede enviar el resultado como =DECIMAL(2,000.00).
      IF v_monto_raw ~ '^\s*=' THEN
        v_monto_raw := REGEXP_REPLACE(
          v_monto_raw,
          '^.*\(\s*?([^)]+)?\s*\).*$','\1'
        );
      END IF;

      v_monto_raw := REGEXP_REPLACE(v_monto_raw, '[^0-9,.-]', '', 'g');
      v_monto_normalizado := v_monto_raw;
      v_ultima_coma := LENGTH(v_monto_raw) - STRPOS(REVERSE(v_monto_raw), ',') + 1;
      v_ultimo_punto := LENGTH(v_monto_raw) - STRPOS(REVERSE(v_monto_raw), '.') + 1;

      IF STRPOS(v_monto_raw, ',') > 0 AND STRPOS(v_monto_raw, '.') > 0 THEN
        IF v_ultima_coma > v_ultimo_punto THEN
          v_monto_normalizado := REPLACE(REPLACE(v_monto_raw, '.', ''), ',', '.');
        ELSE
          v_monto_normalizado := REPLACE(v_monto_raw, ',', '');
        END IF;
      ELSIF STRPOS(v_monto_raw, ',') > 0 THEN
        IF LENGTH(v_monto_raw) - v_ultima_coma <= 2
           AND LENGTH(v_monto_raw) - LENGTH(REPLACE(v_monto_raw, ',', '')) = 1 THEN
          v_monto_normalizado := REPLACE(v_monto_raw, ',', '.');
        ELSE
          v_monto_normalizado := REPLACE(v_monto_raw, ',', '');
        END IF;
      END IF;

      v_monto := COALESCE(NULLIF(v_monto_normalizado, '')::numeric, 0);
      IF v_monto < 0 THEN
        RAISE EXCEPTION 'monto negativo';
      END IF;
      v_monto := ROUND(v_monto, 2);
    EXCEPTION WHEN OTHERS THEN
      v_monto := 0;
    END;

    BEGIN
      v_fecha_deposito := public.f_get_tb_parsear_fecha(v_fila.fecha_pago)::timestamp with time zone;
      IF v_fecha_deposito IS NULL THEN
        v_fecha_deposito := NOW();
      ELSIF v_fecha_deposito::time = '00:00:00'::time THEN
        IF COALESCE(v_fila.hora_proceso, '') <> '' THEN
          -- BCP entrega la hora en horario local de Lima. Convertirla
          -- explicitamente evita interpretarla como UTC.
          BEGIN
            v_fecha_deposito := (
              v_fecha_deposito::date + v_fila.hora_proceso::time
            ) AT TIME ZONE 'America/Lima';
          EXCEPTION WHEN OTHERS THEN
            -- Una hora mal formada no debe bloquear la carga. Se conserva
            -- la fecha valida y se usa la hora local actual como respaldo.
            v_fecha_deposito := (
              v_fecha_deposito::date + (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::time
            ) AT TIME ZONE 'America/Lima';
          END;
        ELSE
          v_fecha_deposito := (
            v_fecha_deposito::date + (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::time
          ) AT TIME ZONE 'America/Lima';
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      v_fecha_deposito := NOW();
    END;

    v_clasificacion_horaria := public.f_get_tb_operacion_retencion_hardcodeada(
      v_id_empresa_ingreso_final,
      v_id_empresa_cuenta_ingreso,
      v_id_banco_ingreso_final,
      v_fecha_deposito
    );
    v_flag_fuera_horario := COALESCE((v_clasificacion_horaria->>'flag_fuera_horario')::boolean, false);
    v_flag_retenido_fila := COALESCE((v_clasificacion_horaria->>'flag_retenido')::boolean, false);

    v_cliente_id := NULL;
    v_cliente_nombre := '';
    IF COALESCE(v_dni_parseado, '') <> '' THEN
      v_tipo_documento := public.f_get_tb_documento_tipo_codigo(v_tipo_doc);
      SELECT id, nombre
      INTO v_cliente_id, v_cliente_nombre
      FROM public.tb_cliente
      WHERE tipo_documento = v_tipo_documento
        AND numero_documento = v_dni_parseado
      LIMIT 1;

      IF v_cliente_id IS NULL THEN
        SELECT id, nombre
        INTO v_cliente_id, v_cliente_nombre
        FROM (
          SELECT *
          FROM jsonb_to_record(
            public.f_post_tb_cliente(
              p_tipo_documento := v_tipo_documento,
              p_numero_documento := v_dni_parseado,
              p_nombre := '',
              p_id_comunidad := p_id_comunidad,
              p_id_estado := (SELECT id FROM public.tb_estado WHERE UPPER(nombre) = 'ACTIVO' LIMIT 1),
              p_id_usuario := p_id_usuario
            )
          ) AS x(id bigint, nombre character varying)
        ) z;
      END IF;
    END IF;

    v_codigo_duplicidad := NULLIF(BTRIM(COALESCE(v_fila.codigo_operacion, '')), '');
    -- Solo se normaliza la clave; se guarda el código original.
    IF v_es_safetypay AND v_codigo_duplicidad ~ '^[0-9]+$' THEN
      v_codigo_duplicidad := COALESCE(NULLIF(LTRIM(v_codigo_duplicidad, '0'), ''), '0');
    END IF;
    IF v_codigo_duplicidad IS NOT NULL THEN
      -- Serialize identical deposits across simultaneous Excel loads.
      PERFORM pg_advisory_xact_lock(
        hashtextextended(
          CONCAT_WS('|', p_id_codigo_servicio::text, UPPER(v_codigo_duplicidad), ROUND(COALESCE(v_monto, 0)::numeric, 2)::text),
          0
        )
      );

      SELECT id
      INTO v_dup_id
      FROM public.tb_operacion_proceso
      WHERE 1 = 1
        -- AND dni_cliente = v_dni_parseado
        AND ROUND(COALESCE(monto_deposito_cliente, 0)::numeric, 2) = ROUND(COALESCE(v_monto, 0)::numeric, 2)
        AND (CASE
            WHEN v_es_safetypay AND BTRIM(COALESCE(codigo_operacion_deposito_cliente, '')) ~ '^[0-9]+$'
              THEN COALESCE(NULLIF(LTRIM(BTRIM(codigo_operacion_deposito_cliente), '0'), ''), '0')
            ELSE UPPER(BTRIM(COALESCE(codigo_operacion_deposito_cliente, '')))
          END) = UPPER(v_codigo_duplicidad)
        AND id_codigo_servicio = p_id_codigo_servicio
        AND fecha_deposito_cliente::date BETWEEN (v_fecha_deposito::date - 7) AND (v_fecha_deposito::date + 7)
      LIMIT 1;
    ELSE
      v_dup_id := NULL;
    END IF;

    IF v_dup_id IS NOT NULL THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
        'codigo_operacion', v_fila.codigo_operacion,
        'estado', 'OMITIDO',
        'motivo', 'Duplicado por monto, codigo de operacion, servicio y ventana de deposito de 7 dias',
        'id_operacion', v_dup_id
      );
      v_filas_omitidas := v_filas_omitidas + 1;
      CONTINUE;
    END IF;

    v_calc_ing := public.f_get_tb_operacion_calculo_comision_banco_ingreso(
      v_flag_por_sol_comision_banco_ingreso,
      v_monto,
      v_comision_banco_ingreso,
      v_comision_minimo_banco_ingreso,
      v_comision_igv_banco_ingreso,
      v_itf_cuenta
    );

    INSERT INTO public.tb_operacion_proceso (
      id_codigo_servicio,
      nombre_codigo_servicio,
      tipo_servicio,
      id_comunidad,
      nombre_comunidad,
      nombre_tipo_deposito,
      id_cliente,
      dni_cliente,
      nombre_cliente,
      id_banco_cliente,
      nombre_banco_cliente,
      monto_deposito_cliente,
      codigo_operacion_deposito_cliente,
      fecha_deposito_cliente,
      id_empresa_ingreso,
      nombre_empresa_ingreso,
      id_empresa_cuenta_ingreso,
      id_banco_empresa_cuenta_ingreso,
      nombre_banco_empresa_cuenta_ingreso,
      flag_por_sol_comision_banco_ingreso,
      comision_banco_ingreso,
      comision_minimo_banco_ingreso,
      comision_igv_banco_ingreso,
      resultado_comision_banco_ingreso,
      monto_itf_ingreso,
      comision_servicio,
      monto_minimo_deposito_servicio,
      comision_minima_servicio,
      comision_monto_extra_servicio,
      resultado_comision_servicio,
      id_empresa_salida,
      nombre_empresa_salida,
      id_empresa_cuenta_salida,
      id_banco_empresa_cuenta_salida,
      nombre_banco_empresa_cuenta_salida,
      resultado_comision_banco_salida,
      monto_transferencia_cliente,
      id_banco_cliente_transferencia,
      nombre_banco_cliente_transferencia,
      id_estado,
      nombre_estado,
      id_usuario,
      nombre_usuario,
      id_usuario_gestor,
      nombre_usuario_gestor,
      ruta_origen,
      ruta_destino,
      flag_derivado,
      flag_retenido,
      fecha_pendiente,
      flag_fuera_horario,
      fecha_fuera_horario,
      id_usuario_fuera_horario,
      motivo_fuera_horario,
      id_carga_excel,
      nombre_carga_excel,
      fecha_carga_excel,
      tipo_facturacion
    )
    VALUES (
      p_id_codigo_servicio,
      v_excel_nombre_codigo_servicio,
      v_excel_tipo_servicio,
      p_id_comunidad,
      p_nombre_comunidad,
      p_nombre_tipo_deposito,
      v_cliente_id,
      v_dni_parseado,
      COALESCE(v_cliente_nombre, ''),
      v_id_banco_ingreso_final,
      COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
      v_monto,
      COALESCE(v_fila.codigo_operacion, ''),
      v_fecha_deposito,
      v_id_empresa_ingreso_final,
      v_nombre_empresa_ingreso_final,
      v_id_empresa_cuenta_ingreso,
      v_id_banco_ingreso_final,
      COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
      v_flag_por_sol_comision_banco_ingreso,
      v_comision_banco_ingreso,
      v_comision_minimo_banco_ingreso,
      v_comision_igv_banco_ingreso,
      (v_calc_ing->>'resultado_comision_banco_ingreso')::numeric,
      v_itf_cuenta,
      0,
      0,
      0,
      0,
      0,
      v_id_empresa_ingreso_final,
      v_nombre_empresa_ingreso_final,
      v_id_empresa_cuenta_ingreso,
      v_id_banco_ingreso_final,
      COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
      0,
      0,
      v_id_banco_ingreso_final,
      COALESCE(v_nombre_banco_ingreso_final, (SELECT nombre FROM public.tb_banco WHERE id = v_id_banco_ingreso_final LIMIT 1)),
      v_estado_pagado_id,
      v_estado_pagado_nombre,
      p_id_usuario,
      v_username,
      p_id_usuario,
      v_username,
      p_ruta_actual,
      COALESCE(p_ruta_actual, NULL),
      false,
      v_flag_retenido_fila,
      NOW(),
      v_flag_fuera_horario,
      CASE WHEN v_flag_fuera_horario THEN NOW() ELSE NULL END,
      CASE WHEN v_flag_fuera_horario THEN p_id_usuario ELSE NULL END,
      CASE WHEN v_flag_fuera_horario THEN COALESCE(v_clasificacion_horaria->>'motivo', 'Fuera de horario') ELSE NULL END,
      v_id_carga_excel,
      v_nombre_archivo_final,
      v_fecha_carga_excel,
      'Boleta'
    )
    RETURNING id INTO v_new_id;

    v_caja_result := public.f_post_tb_operacion_caja_desde_proceso(
      p_id_operacion_proceso := v_new_id,
      p_tipo_origen := 'EFECTIVIZACION',
      p_tipo_movimiento := 'INGRESO',
      p_id_usuario := p_id_usuario,
      p_nombre_usuario := v_username,
      p_id_estado := v_estado_pagado_id
    );

    IF v_caja_result ? 'error' THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
        'codigo_operacion', v_fila.codigo_operacion,
        'estado', 'ERROR',
        'id_operacion', v_new_id,
        'motivo', v_caja_result->>'error'
      );
      v_filas_error := v_filas_error + 1;
      CONTINUE;
    END IF;

    v_caja_result := public.f_post_tb_operacion_caja_desde_proceso(
      p_id_operacion_proceso := v_new_id,
      p_tipo_origen := 'EFECTIVIZACION',
      p_tipo_movimiento := 'SALIDA',
      p_id_usuario := p_id_usuario,
      p_nombre_usuario := v_username,
      p_id_estado := v_estado_pagado_id
    );

    IF v_caja_result ? 'error' THEN
      v_detalle := v_detalle || jsonb_build_object(
        'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
        'codigo_operacion', v_fila.codigo_operacion,
        'estado', 'ERROR',
        'id_operacion', v_new_id,
        'motivo', v_caja_result->>'error'
      );
      v_filas_error := v_filas_error + 1;
      CONTINUE;
    END IF;

    v_detalle := v_detalle || jsonb_build_object(
      'fila', v_filas_procesadas + v_filas_omitidas + v_filas_error + 1,
      'codigo_operacion', v_fila.codigo_operacion,
      'estado', 'PROCESADO',
      'id_operacion', v_new_id
    );
    v_filas_procesadas := v_filas_procesadas + 1;
  END LOOP;

  IF v_id_carga_excel IS NOT NULL THEN
    IF v_filas_procesadas = 0
       AND NOT EXISTS (
         SELECT 1
         FROM public.tb_operacion_proceso
         WHERE id_carga_excel = v_id_carga_excel
       ) THEN
      DELETE FROM public.tb_operacion_carga_excel
      WHERE id = v_id_carga_excel;
    ELSE
      UPDATE public.tb_operacion_carga_excel
      SET filas_procesadas = v_filas_procesadas,
          filas_omitidas = v_filas_omitidas,
          filas_error = v_filas_error
      WHERE id = v_id_carga_excel;
    END IF;
  END IF;

  PERFORM set_config('app.defer_kpi_sync', 'off', true);

  IF v_filas_procesadas > 0 THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(p_ruta_actual, p_id_usuario);
  END IF;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(p_ruta_actual, p_id_usuario);

  RETURN jsonb_build_object(
    'filas_procesadas', v_filas_procesadas,
    'filas_omitidas', v_filas_omitidas,
    'filas_error', v_filas_error,
    'detalle', v_detalle
  );
END;
$function$
