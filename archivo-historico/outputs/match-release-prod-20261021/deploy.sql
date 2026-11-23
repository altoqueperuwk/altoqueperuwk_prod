BEGIN;
CREATE OR REPLACE FUNCTION public.f_lock_tb_cajas_operativas(p_ids bigint[])
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
SET lock_timeout = '1500ms'
AS $$
BEGIN
  PERFORM c.id FROM public.tb_caja_operativa c
  WHERE c.id = ANY(p_ids) ORDER BY c.id FOR UPDATE OF c;
END;
$$;
CREATE OR REPLACE FUNCTION public.f_lock_tb_pago_deuda_familia(
  p_id_operacion bigint,
  p_id_retorno bigint DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
SET lock_timeout = '1500ms'
AS $$
DECLARE
  v_root bigint;
BEGIN
  SELECT COALESCE(op.id_operacion_padre, op.id) INTO v_root
  FROM public.tb_operacion_proceso op WHERE op.id = p_id_operacion;
  PERFORM op.id FROM public.tb_operacion_proceso op
  WHERE op.id = v_root OR op.id_operacion_padre = v_root OR op.id = p_id_retorno
  ORDER BY op.id FOR UPDATE OF op;
END;
$$;
CREATE OR REPLACE FUNCTION public.f_patch_tb_pago_deuda_match(p_id_pago_deuda bigint, p_id_operacion_efectivizacion bigint, p_id_usuario_gestor bigint DEFAULT NULL::bigint, p_nombre_usuario_gestor character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $match_release$
DECLARE
  v_input record;
  v_op_deuda record;
  v_op_efect record;
  v_estado_pagado_id bigint;
  v_estado_pagado_nombre character varying;
  v_estado_retenido_id bigint;
  v_estado_retenido_nombre character varying;
  v_movimiento_efect record;
  v_ingreso_result jsonb;
  v_monto_devuelto numeric;
BEGIN
  PERFORM public.f_lock_tb_pago_deuda_familia(p_id_pago_deuda, p_id_operacion_efectivizacion);

  SELECT *
  INTO v_input
  FROM public.tb_operacion_proceso
  WHERE id = p_id_pago_deuda
  LIMIT 1;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de Pago Deuda no encontrada.');
  END IF;

  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    SELECT *
    INTO v_op_deuda
    FROM public.tb_operacion_proceso
    WHERE id_operacion_padre = v_input.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1;
  ELSE
    v_op_deuda := v_input;
  END IF;

  IF v_op_deuda.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de Pago Deuda.');
  END IF;

  SELECT *
  INTO v_op_efect
  FROM public.tb_operacion_proceso
  WHERE id = p_id_operacion_efectivizacion
  LIMIT 1
  FOR UPDATE;

  IF v_op_efect.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de efectivizacion no encontrada.');
  END IF;

  IF UPPER(BTRIM(COALESCE(v_op_efect.tipo_flujo_pago_deuda, ''))) = 'RETORNO'
     AND v_op_efect.id_operacion_match = v_op_deuda.id THEN
    RETURN (
      SELECT x
      FROM public.f_get_tb_operacion_proceso(p_id := v_op_efect.id) AS x
      LIMIT 1
    );
  END IF;

  IF UPPER(BTRIM(COALESCE(v_op_efect.tipo_servicio, ''))) <> 'EFECTIVIZACION'
     OR UPPER(BTRIM(COALESCE(v_op_efect.nombre_estado, ''))) <> 'PENDIENTE'
     OR v_op_efect.id_operacion_match IS NOT NULL THEN
    RETURN jsonb_build_object(
      'error', 'La operacion ya no esta disponible para realizar el match de Pago Deuda.'
    );
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_operacion_caja oc
    WHERE oc.id_operacion_proceso = v_op_efect.id
      AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA'
      AND UPPER(BTRIM(COALESCE(oc.nombre_estado, ''))) <> 'ELIMINADO'
  ) THEN
    RETURN jsonb_build_object(
      'error', 'La operacion ya tiene una salida bancaria y no puede utilizarse como retorno.'
    );
  END IF;

  -- El match reutiliza el ingreso de la efectivizacion. Se bloquea el
  -- movimiento para poder actualizarlo en sitio y evitar una reversa
  -- temporal que pueda llevar la caja a saldo negativo.
  SELECT oc.*
  INTO v_movimiento_efect
  FROM public.tb_operacion_caja oc
  WHERE oc.id_operacion_proceso = v_op_efect.id
    AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
  ORDER BY oc.id
  LIMIT 1
  FOR UPDATE;

  IF COALESCE(v_op_deuda.dni_cliente, '') <> COALESCE(v_op_efect.dni_cliente, '') THEN
    RETURN jsonb_build_object('error', 'Los DNIs no coinciden.');
  END IF;

  IF v_op_efect.fecha_deposito_cliente IS NULL
     OR ABS(
       EXTRACT(epoch FROM (v_op_efect.fecha_deposito_cliente - COALESCE(v_op_deuda.fecha_pendiente, v_op_deuda.fecha_registro)))
     ) > 86400 THEN
    RETURN jsonb_build_object('error', 'La fecha de deposito excede el rango de 24h con la solicitud Pago Deuda.');
  END IF;

  SELECT id, nombre
  INTO v_estado_pagado_id, v_estado_pagado_nombre
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'PAGADO'
  LIMIT 1;

  SELECT id, nombre
  INTO v_estado_retenido_id, v_estado_retenido_nombre
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'RETENIDO'
  LIMIT 1;

  v_monto_devuelto :=
    COALESCE(v_op_deuda.monto_devuelto, 0) + COALESCE(v_op_efect.monto_deposito_cliente, 0);

  -- Reservar solo las cajas realmente involucradas antes de mutar saldos.
  PERFORM public.f_lock_tb_cajas_operativas(ARRAY(
    SELECT c.id FROM public.tb_caja_operativa c
    WHERE c.id = v_movimiento_efect.id_caja
       OR (c.id_empresa = v_op_efect.id_empresa_ingreso
           AND c.id_empresa_cuenta_bancaria = v_op_efect.id_empresa_cuenta_ingreso)
  ));

  UPDATE public.tb_operacion_proceso
  SET fecha_deposito_cliente = v_op_efect.fecha_deposito_cliente,
      monto_devuelto = v_monto_devuelto,
      id_operacion_match = CASE
        WHEN v_monto_devuelto >= COALESCE(v_op_deuda.monto_deposito_cliente, 0)
        THEN COALESCE(id_operacion_match, v_op_efect.id)
        ELSE id_operacion_match
      END,
      id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
      nombre_usuario_gestor = COALESCE(p_nombre_usuario_gestor, nombre_usuario_gestor)
  WHERE id = v_op_deuda.id;

  IF v_monto_devuelto >= COALESCE(v_op_deuda.monto_deposito_cliente, 0) THEN
    UPDATE public.tb_operacion_proceso
    SET id_operacion_match = v_op_efect.id,
        id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
        nombre_usuario_gestor = COALESCE(p_nombre_usuario_gestor, nombre_usuario_gestor)
    WHERE id = v_op_deuda.id_operacion_padre AND id_operacion_match IS NULL;
  END IF;

  IF v_op_deuda.id_operacion_padre IS NOT NULL THEN
    UPDATE public.tb_operacion_proceso
    SET fecha_deposito_cliente = v_op_efect.fecha_deposito_cliente,
        monto_devuelto = v_monto_devuelto,
        id_operacion_match = CASE
          WHEN v_monto_devuelto >= COALESCE(v_op_deuda.monto_deposito_cliente, 0)
            THEN COALESCE(id_operacion_match, v_op_efect.id)
          ELSE id_operacion_match
        END,
        id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
        nombre_usuario_gestor = COALESCE(p_nombre_usuario_gestor, nombre_usuario_gestor)
    WHERE id = v_op_deuda.id_operacion_padre;
  END IF;

  UPDATE public.tb_operacion_proceso
  SET tipo_servicio = 'Pago Deuda',
      tipo_flujo_pago_deuda = 'RETORNO',
      id_operacion_match = v_op_deuda.id,
      id_estado = v_estado_pagado_id,
      nombre_estado = v_estado_pagado_nombre,
      fecha_pagado = COALESCE(fecha_pagado, NOW()),
      resultado_comision_servicio = 0,
      monto_transferencia_cliente = monto_deposito_cliente,
      id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
      nombre_usuario_gestor = COALESCE(p_nombre_usuario_gestor, nombre_usuario_gestor)
  WHERE id = v_op_efect.id;

  IF v_movimiento_efect.id IS NOT NULL THEN
    -- El monto ingresado no cambia con el match. Solo se reemplaza la
    -- naturaleza del movimiento y se revierten los acumulados que ya no
    -- corresponden a la efectivizacion original.
    UPDATE public.tb_operacion_caja
    SET tipo_origen = 'PAGO_DEUDA_DEVOLUCION',
        detalle = 'Retorno Pago Deuda',
        monto_ingreso = COALESCE(v_op_efect.monto_deposito_cliente, 0),
        monto_gasto = 0,
        monto_ganancia = 0,
        monto_salida = 0,
        id_estado = CASE
          WHEN COALESCE(v_op_efect.flag_retenido, false) AND v_estado_retenido_id IS NOT NULL
            THEN v_estado_retenido_id
          ELSE v_estado_pagado_id
        END,
        nombre_estado = CASE
          WHEN COALESCE(v_op_efect.flag_retenido, false) AND v_estado_retenido_nombre IS NOT NULL
            THEN v_estado_retenido_nombre
          ELSE v_estado_pagado_nombre
        END,
        id_usuario = COALESCE(p_id_usuario_gestor, v_op_efect.id_usuario_gestor, v_op_efect.id_usuario, id_usuario),
        nombre_usuario = COALESCE(p_nombre_usuario_gestor, v_op_efect.nombre_usuario_gestor, v_op_efect.nombre_usuario, nombre_usuario)
    WHERE id = v_movimiento_efect.id;

    UPDATE public.tb_caja_operativa
    SET gastos = GREATEST(COALESCE(gastos, 0) - COALESCE(v_movimiento_efect.monto_gasto, 0), 0),
        ganancia = CASE
          WHEN UPPER(BTRIM(COALESCE(v_movimiento_efect.nombre_estado, ''))) = 'RETENIDO'
            THEN COALESCE(ganancia, 0)
          ELSE GREATEST(COALESCE(ganancia, 0) - COALESCE(v_movimiento_efect.monto_ganancia, 0), 0)
        END,
        ganancia_retenido = CASE
          WHEN UPPER(BTRIM(COALESCE(v_movimiento_efect.nombre_estado, ''))) = 'RETENIDO'
            THEN GREATEST(COALESCE(ganancia_retenido, 0) - COALESCE(v_movimiento_efect.monto_ganancia, 0), 0)
          ELSE COALESCE(ganancia_retenido, 0)
        END,
        id_usuario = COALESCE(p_id_usuario_gestor, id_usuario)
    WHERE id = v_movimiento_efect.id_caja;

    PERFORM public.f_sync_tb_caja_operativa_despues_movimiento(
      v_movimiento_efect.id_caja, p_id_usuario_gestor
    );
  ELSE
    v_ingreso_result := public.f_post_tb_operacion_caja_desde_proceso(
      p_id_operacion_proceso := v_op_efect.id,
      p_tipo_origen := 'PAGO_DEUDA_DEVOLUCION',
      p_tipo_movimiento := 'INGRESO',
      p_id_usuario := COALESCE(p_id_usuario_gestor, v_op_efect.id_usuario_gestor, v_op_efect.id_usuario),
      p_nombre_usuario := COALESCE(p_nombre_usuario_gestor, v_op_efect.nombre_usuario_gestor, v_op_efect.nombre_usuario),
      p_id_estado := v_estado_pagado_id
    );

    IF v_ingreso_result ? 'error' THEN
      RAISE EXCEPTION USING MESSAGE = v_ingreso_result->>'error';
    END IF;
  END IF;

  RETURN (
    SELECT x
    FROM public.f_get_tb_operacion_proceso(p_id := v_op_efect.id) AS x
    LIMIT 1
  );
END;
$match_release$;
CREATE OR REPLACE FUNCTION public.f_patch_tb_pago_deuda_salida(p_id_operacion bigint, p_id_empresa_salida bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_salida bigint DEFAULT NULL::bigint, p_id_usuario_gestor bigint DEFAULT NULL::bigint, p_nombre_usuario_gestor character varying DEFAULT NULL::character varying, p_ruta_destino character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $match_release$
DECLARE
  v_input record;
  v_op record;
  v_cuenta record;
  v_calc_sal jsonb;
  v_result jsonb;
  v_caja_result jsonb;
  v_estado_procesado_id bigint;
  v_estado_procesado_nombre character varying;
  v_ruta_kpi_actual character varying;
  v_ruta_kpi_final character varying;
  v_id_empresa_salida_final bigint;
  v_id_empresa_cuenta_salida_final bigint;
  v_caja_salida record;
BEGIN
  PERFORM public.f_lock_tb_pago_deuda_familia(p_id_operacion);

  SELECT *
  INTO v_input
  FROM public.tb_operacion_proceso
  WHERE id = p_id_operacion
  LIMIT 1
  FOR UPDATE;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion no encontrada.');
  END IF;

  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    SELECT *
    INTO v_op
    FROM public.tb_operacion_proceso
    WHERE id_operacion_padre = v_input.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1
    FOR UPDATE;
  ELSE
    v_op := v_input;
  END IF;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de Pago Deuda.');
  END IF;

  IF public.f_get_tb_pago_deuda_tiene_cierre(v_op.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;

  v_ruta_kpi_actual := COALESCE(v_op.ruta_destino, v_op.ruta_origen);
  v_id_empresa_salida_final := COALESCE(p_id_empresa_salida, v_op.id_empresa_salida);
  v_id_empresa_cuenta_salida_final := COALESCE(p_id_empresa_cuenta_salida, v_op.id_empresa_cuenta_salida);

  SELECT
    ecb.id,
    ecb.id_banco,
    ecb.id_empresa,
    e.nombre AS empresa_nombre,
    b.nombre AS banco_nombre,
    ecb.comision_itf_ingreso_salida,
    ecb.comision_transf_banco_salida,
    ecb.comision_transf_inter_banco_salida
  INTO v_cuenta
  FROM public.tb_empresa_cuenta_bancaria ecb
  JOIN public.tb_empresa e ON ecb.id_empresa = e.id
  JOIN public.tb_banco b ON ecb.id_banco = b.id
  WHERE ecb.id = v_id_empresa_cuenta_salida_final
    AND ecb.id_empresa = v_id_empresa_salida_final
  LIMIT 1;

  IF v_cuenta.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Cuenta de salida no encontrada. Selecciona Empresa antes de transferir.');
  END IF;

  v_calc_sal := public.f_get_tb_operacion_calculo_comision_banco_salida(
    COALESCE(v_op.monto_deposito_cliente, 0),
    COALESCE(v_cuenta.comision_transf_banco_salida, 0),
    COALESCE(v_cuenta.comision_transf_inter_banco_salida, 0),
    COALESCE(v_cuenta.comision_itf_ingreso_salida, 0),
    p_id_empresa_salida := v_id_empresa_salida_final,
    p_id_empresa_cuenta_salida := v_id_empresa_cuenta_salida_final,
    p_id_banco_empresa_cuenta_salida := v_cuenta.id_banco,
    p_id_banco_cliente_transferencia := v_op.id_banco_cliente
  );

  /* Mantener el lock y validar que exista la caja, sin bloquear por saldo. */
  PERFORM public.f_lock_tb_cajas_operativas(ARRAY(
    SELECT c.id FROM public.tb_caja_operativa c
    WHERE (c.id_empresa = v_id_empresa_salida_final
           AND c.id_empresa_cuenta_bancaria = v_id_empresa_cuenta_salida_final)
       OR c.id IN (
         SELECT oc.id_caja FROM public.tb_operacion_caja oc
         WHERE oc.id_operacion_proceso = v_op.id AND oc.id_caja_cierre IS NULL
       )
  ));
  SELECT c.id, c.saldo_actual
  INTO v_caja_salida
  FROM public.tb_caja_operativa c
  WHERE c.id_empresa = v_id_empresa_salida_final
    AND c.id_empresa_cuenta_bancaria = v_id_empresa_cuenta_salida_final
  LIMIT 1
  FOR UPDATE;

  IF v_caja_salida.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No existe caja inicial para la empresa y cuenta de salida seleccionada.');
  END IF;

  SELECT id, nombre
  INTO v_estado_procesado_id, v_estado_procesado_nombre
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'PROCESADO'
  LIMIT 1;

  IF v_estado_procesado_id IS NULL THEN
    INSERT INTO public.tb_estado (nombre, id_usuario)
    VALUES ('Procesado', p_id_usuario_gestor)
    RETURNING id, nombre INTO v_estado_procesado_id, v_estado_procesado_nombre;
  END IF;

  UPDATE public.tb_operacion_proceso
  SET id_empresa_salida = v_id_empresa_salida_final,
      nombre_empresa_salida = v_cuenta.empresa_nombre,
      id_empresa_cuenta_salida = v_id_empresa_cuenta_salida_final,
      id_banco_empresa_cuenta_salida = v_cuenta.id_banco,
      nombre_banco_empresa_cuenta_salida = v_cuenta.banco_nombre,
      comision_transf_banco_salida = COALESCE(v_cuenta.comision_transf_banco_salida, 0),
      comision_transf_inter_banco_salida = COALESCE(v_cuenta.comision_transf_inter_banco_salida, 0),
      resultado_comision_banco_salida = (v_calc_sal->>'resultado_comision_banco_salida')::numeric,
      monto_transferencia_cliente = COALESCE(v_op.monto_deposito_cliente, 0),
      monto_itf_salida = COALESCE(v_cuenta.comision_itf_ingreso_salida, 0),
      ruta_destino = COALESCE(p_ruta_destino, ruta_destino),
      id_estado = v_estado_procesado_id,
      nombre_estado = v_estado_procesado_nombre,
      id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
      nombre_usuario_gestor = COALESCE(p_nombre_usuario_gestor, nombre_usuario_gestor)
  WHERE id = v_op.id;

  IF v_op.id_operacion_padre IS NOT NULL THEN
    UPDATE public.tb_operacion_proceso
    SET id_estado = v_estado_procesado_id,
        nombre_estado = v_estado_procesado_nombre,
        id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
        nombre_usuario_gestor = COALESCE(p_nombre_usuario_gestor, nombre_usuario_gestor)
    WHERE id = v_op.id_operacion_padre;
  END IF;

  v_caja_result := public.f_post_tb_operacion_caja_desde_proceso(
    p_id_operacion_proceso := v_op.id,
    p_tipo_origen := 'PAGO_DEUDA',
    p_tipo_movimiento := 'SALIDA',
    p_id_usuario := COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario),
    p_nombre_usuario := COALESCE(p_nombre_usuario_gestor, v_op.nombre_usuario_gestor, v_op.nombre_usuario),
    p_id_estado := v_estado_procesado_id
  );

  IF v_caja_result ? 'error' THEN
    RAISE EXCEPTION USING MESSAGE = v_caja_result->>'error';
  END IF;

  v_ruta_kpi_final := COALESCE(p_ruta_destino, v_op.ruta_destino, v_op.ruta_origen);

  IF v_ruta_kpi_actual IS NOT NULL THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_kpi_actual, COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario));
  END IF;
  IF v_ruta_kpi_final IS DISTINCT FROM v_ruta_kpi_actual THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_kpi_final, COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario));
  END IF;

  SELECT x
  INTO v_result
  FROM public.f_get_tb_operacion_proceso(p_id := v_op.id) AS x
  LIMIT 1;

  RETURN v_result;
END;
$match_release$;
CREATE OR REPLACE FUNCTION public.f_patch_tb_pago_deuda_pagado(p_id_operacion bigint, p_resultado_comision_servicio numeric DEFAULT NULL::numeric, p_id_usuario_gestor bigint DEFAULT NULL::bigint, p_nombre_usuario_gestor character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $match_release$
DECLARE
  v_estado_pagado_id bigint;
  v_estado_pagado_nombre character varying;
  v_result jsonb;
  v_input record;
  v_op record;
  v_root record;
  v_cuenta_comision record;
  v_ruta_kpi character varying;
  v_salida_result jsonb;
  v_comision_result jsonb;
BEGIN
  PERFORM public.f_lock_tb_pago_deuda_familia(p_id_operacion);

  SELECT *
  INTO v_input
  FROM public.tb_operacion_proceso
  WHERE id = p_id_operacion
  LIMIT 1
  FOR UPDATE;

  IF v_input.id IS NULL THEN
    RETURN jsonb_build_object('error', 'Operacion de Pago Deuda no encontrada.');
  END IF;

  IF UPPER(COALESCE(v_input.tipo_flujo_pago_deuda, '')) = 'SOLICITUD' THEN
    SELECT *
    INTO v_op
    FROM public.tb_operacion_proceso
    WHERE id_operacion_padre = v_input.id
      AND UPPER(COALESCE(tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY id
    LIMIT 1
    FOR UPDATE;
  ELSE
    v_op := v_input;
  END IF;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la operacion bancaria de Pago Deuda.');
  END IF;

  SELECT *
  INTO v_root
  FROM public.tb_operacion_proceso
  WHERE id = COALESCE(v_op.id_operacion_padre, v_op.id)
  FOR UPDATE;

  IF v_root.id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro la solicitud raiz de Pago Deuda.');
  END IF;

  IF public.f_get_tb_pago_deuda_tiene_cierre(v_root.id) THEN
    RETURN jsonb_build_object('error', 'La solicitud de Pago Deuda ya pertenece a un cierre de caja.');
  END IF;

  IF v_op.id_empresa_salida IS NULL OR v_op.id_empresa_cuenta_salida IS NULL THEN
    RETURN jsonb_build_object('error', 'Selecciona la empresa y cuenta de salida antes de finalizar Pago Deuda.');
  END IF;

  IF COALESCE(v_op.monto_devuelto, 0) <= 0 THEN
    RETURN jsonb_build_object('error', 'Primero registra el monto devuelto mediante el match con la efectivizacion de retorno.');
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_operacion_proceso retorno
    WHERE (
      retorno.id = v_op.id_operacion_match
      OR retorno.id_operacion_match = v_op.id
      OR retorno.id_operacion_padre = v_op.id
    )
      AND UPPER(BTRIM(COALESCE(retorno.tipo_flujo_pago_deuda, ''))) IN ('RETORNO', 'RETORNO_DIRECTO')
      AND GREATEST(
        COALESCE(retorno.monto_deposito_cliente, 0),
        COALESCE(retorno.monto_transferencia_cliente, 0)
      ) > 0
      AND retorno.id_empresa_ingreso IS NOT NULL
      AND retorno.id_empresa_cuenta_ingreso IS NOT NULL
  ) THEN
    RETURN jsonb_build_object(
      'error', 'La devolucion debe tener un monto y una empresa/cuenta de ingreso configuradas.'
    );
  END IF;

  IF v_root.id_empresa_ingreso IS NULL OR v_root.id_empresa_cuenta_ingreso IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion de Pago Deuda no tiene empresa y cuenta de ingreso configuradas.');
  END IF;

  SELECT
    ecb.id,
    ecb.id_empresa,
    e.nombre AS empresa_nombre,
    ecb.id_banco,
    b.nombre AS banco_nombre,
    cfg.flag_deposito_comision
  INTO v_cuenta_comision
  FROM public.tb_empresa_cuenta_bancaria ecb
  JOIN public.tb_empresa e ON e.id = ecb.id_empresa
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  JOIN public.tb_pago_deuda_empresa_comision cfg
    ON cfg.id_empresa_cuenta_bancaria = ecb.id
   AND cfg.id_empresa = ecb.id_empresa
   AND cfg.flag_deposito_comision = true
   AND cfg.id_estado = 1
  WHERE ecb.id = v_root.id_empresa_cuenta_ingreso
    AND ecb.id_empresa = v_root.id_empresa_ingreso
    AND e.id_estado = 1
    AND ecb.id_estado = 1
  LIMIT 1;

  IF v_cuenta_comision.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La cuenta de comision seleccionada no esta habilitada para recibir comisiones.');
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_operacion_caja oc
    JOIN public.tb_caja_operativa caja ON caja.id = oc.id_caja
    WHERE oc.id_operacion_proceso = v_root.id
      AND UPPER(COALESCE(oc.tipo_origen, '')) = 'PAGO_DEUDA_COMISION'
      AND oc.id_caja_cierre IS NOT NULL
      AND (
        caja.id_empresa IS DISTINCT FROM v_cuenta_comision.id_empresa
        OR caja.id_empresa_cuenta_bancaria IS DISTINCT FROM v_cuenta_comision.id
      )
  ) THEN
    RETURN jsonb_build_object('error', 'La comision ya pertenece a un cierre de caja distinto y no puede reubicarse.');
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_caja_operativa c
    WHERE c.id_empresa = v_root.id_empresa_ingreso
      AND c.id_empresa_cuenta_bancaria = v_root.id_empresa_cuenta_ingreso
  ) THEN
    RETURN jsonb_build_object('error', 'No existe caja inicial para la empresa y cuenta de ingreso seleccionada.');
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.tb_caja_operativa c
    WHERE c.id_empresa = v_op.id_empresa_salida
      AND c.id_empresa_cuenta_bancaria = v_op.id_empresa_cuenta_salida
  ) THEN
    RETURN jsonb_build_object('error', 'No existe caja inicial para la empresa y cuenta de salida seleccionada.');
  END IF;

  -- Bloquear cajas vieja/nueva de salida y comision en un orden unico.
  PERFORM public.f_lock_tb_cajas_operativas(ARRAY(
    SELECT c.id FROM public.tb_caja_operativa c
    WHERE (c.id_empresa = v_op.id_empresa_salida
           AND c.id_empresa_cuenta_bancaria = v_op.id_empresa_cuenta_salida)
       OR (c.id_empresa = v_root.id_empresa_ingreso
           AND c.id_empresa_cuenta_bancaria = v_root.id_empresa_cuenta_ingreso)
       OR c.id IN (
         SELECT oc.id_caja FROM public.tb_operacion_caja oc
         WHERE oc.id_operacion_proceso IN (v_op.id, v_root.id)
           AND oc.id_caja_cierre IS NULL
       )
  ));

  UPDATE public.tb_operacion_proceso
  SET id_empresa_ingreso = v_root.id_empresa_ingreso,
      nombre_empresa_ingreso = v_cuenta_comision.empresa_nombre,
      id_empresa_cuenta_ingreso = v_root.id_empresa_cuenta_ingreso,
      id_banco_empresa_cuenta_ingreso = v_cuenta_comision.id_banco,
      nombre_banco_empresa_cuenta_ingreso = v_cuenta_comision.banco_nombre
  WHERE id = v_op.id;

  v_op.id_empresa_ingreso := v_root.id_empresa_ingreso;
  v_op.nombre_empresa_ingreso := v_cuenta_comision.empresa_nombre;
  v_op.id_empresa_cuenta_ingreso := v_root.id_empresa_cuenta_ingreso;
  v_op.id_banco_empresa_cuenta_ingreso := v_cuenta_comision.id_banco;
  v_op.nombre_banco_empresa_cuenta_ingreso := v_cuenta_comision.banco_nombre;

  SELECT id, nombre
  INTO v_estado_pagado_id, v_estado_pagado_nombre
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'PAGADO'
  LIMIT 1;

  UPDATE public.tb_operacion_proceso
  SET id_estado = v_estado_pagado_id,
      nombre_estado = v_estado_pagado_nombre,
      resultado_comision_servicio = COALESCE(p_resultado_comision_servicio, resultado_comision_servicio),
      fecha_pagado = COALESCE(fecha_pagado, NOW()),
      id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
      nombre_usuario_gestor = COALESCE(p_nombre_usuario_gestor, nombre_usuario_gestor)
  WHERE id = v_op.id;

  IF v_op.id_operacion_padre IS NOT NULL THEN
    UPDATE public.tb_operacion_proceso
    SET id_estado = v_estado_pagado_id,
        nombre_estado = v_estado_pagado_nombre,
        id_operacion_match = COALESCE(id_operacion_match, v_op.id_operacion_match),
        fecha_pagado = COALESCE(fecha_pagado, NOW()),
        id_usuario_gestor = COALESCE(p_id_usuario_gestor, id_usuario_gestor),
        nombre_usuario_gestor = COALESCE(p_nombre_usuario_gestor, nombre_usuario_gestor)
    WHERE id = v_op.id_operacion_padre;
  END IF;

  v_salida_result := public.f_post_tb_operacion_caja_desde_proceso(
    p_id_operacion_proceso := v_op.id,
    p_tipo_origen := 'PAGO_DEUDA',
    p_tipo_movimiento := 'SALIDA',
    p_id_usuario := COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario),
    p_nombre_usuario := COALESCE(p_nombre_usuario_gestor, v_op.nombre_usuario_gestor, v_op.nombre_usuario),
    p_id_estado := v_estado_pagado_id
  );

  IF v_salida_result ? 'error' THEN
    RAISE EXCEPTION USING MESSAGE = v_salida_result->>'error';
  END IF;

  v_comision_result := public.f_sync_tb_pago_deuda_comision_caja(
    p_id_operacion := v_op.id_operacion_padre,
    p_id_estado := v_estado_pagado_id,
    p_id_usuario := COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario),
    p_nombre_usuario := COALESCE(p_nombre_usuario_gestor, v_op.nombre_usuario_gestor, v_op.nombre_usuario),
    p_id_empresa_ingreso := v_op.id_empresa_ingreso,
    p_id_empresa_cuenta_ingreso := v_op.id_empresa_cuenta_ingreso,
    p_monto_comision := v_op.resultado_comision_servicio
  );

  IF v_comision_result ? 'error' THEN
    RAISE EXCEPTION USING MESSAGE = v_comision_result->>'error';
  END IF;

  v_ruta_kpi := COALESCE(v_op.ruta_destino, v_op.ruta_origen);
  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_kpi, COALESCE(p_id_usuario_gestor, v_op.id_usuario_gestor, v_op.id_usuario));

  SELECT x
  INTO v_result
  FROM public.f_get_tb_operacion_proceso(p_id := v_op.id) AS x
  LIMIT 1;

  RETURN v_result;
END;
$match_release$;
CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_caja_desde_proceso(p_id_operacion_proceso bigint, p_tipo_origen character varying DEFAULT 'EFECTIVIZACION'::character varying, p_tipo_movimiento character varying DEFAULT NULL::character varying, p_id_usuario bigint DEFAULT NULL::bigint, p_nombre_usuario character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $match_release$
DECLARE
  v_op record;
  v_mov record;
  v_caja_destino record;
  v_existente jsonb;
  v_relacionada jsonb;
  v_tipo_movimiento character varying;
  v_id_caja bigint;
  v_id_movimiento bigint;
  v_id_relacionada bigint;
  v_estado_id bigint;
  v_estado_nombre character varying;
  v_estado_retenido_id bigint;
  v_estado_retenido_nombre character varying;
  v_nombre_usuario character varying;
  v_saldo_anterior_nuevo numeric;
  v_saldo_actual_nuevo numeric;
  v_monto_ingreso numeric := 0;
  v_monto_transferencia numeric := 0;
  v_monto_gasto numeric := 0;
  v_monto_ganancia numeric := 0;
  v_monto_salida numeric := 0;
  v_saldo_delta_anterior numeric := 0;
  v_saldo_delta_nuevo numeric := 0;
  v_delta_ingresos_anterior numeric := 0;
  v_delta_ingresos_nuevo numeric := 0;
  v_delta_ingresos_retenido_anterior numeric := 0;
  v_delta_ingresos_retenido_nuevo numeric := 0;
  v_delta_total_recaudado_anterior numeric := 0;
  v_delta_total_recaudado_nuevo numeric := 0;
  v_delta_gastos_anterior numeric := 0;
  v_delta_gastos_nuevo numeric := 0;
  v_delta_ganancia_anterior numeric := 0;
  v_delta_ganancia_nuevo numeric := 0;
  v_delta_ganancia_retenido_anterior numeric := 0;
  v_delta_ganancia_retenido_nuevo numeric := 0;
  v_delta_operaciones_anterior integer := 0;
  v_delta_operaciones_nuevo integer := 0;
  v_tipo_servicio character varying;
  v_tipo_flujo_pago_deuda character varying;
  v_flag_retencion boolean := false;
  v_flag_fuera_horario boolean := false;
  v_es_pagado boolean := false;
  v_reactivada_post_cierre boolean := false;
  v_detalle character varying;
  v_result jsonb;
BEGIN
  -- Serializa la comprobacion y la creacion del movimiento para una misma
  -- operacion sin alterar la semantica del movimiento ni del saldo.
  SELECT *
  INTO v_op
  FROM public.tb_operacion_proceso
  WHERE id = p_id_operacion_proceso
  LIMIT 1
  FOR UPDATE;

  IF v_op.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion comercial no existe.');
  END IF;

  SELECT UPPER(BTRIM(COALESCE(e.nombre, ''))) = 'PAGADO'
  INTO v_es_pagado
  FROM public.tb_estado e
  WHERE e.id = COALESCE(p_id_estado, v_op.id_estado)
  LIMIT 1;

  v_es_pagado := COALESCE(v_es_pagado, false)
    OR UPPER(BTRIM(COALESCE(v_op.nombre_estado, ''))) = 'PAGADO';

  -- Los depositos fuera de horario son informativos mientras la operacion
  -- siga abierta. Al pasar a Pagado deben volver al flujo financiero normal:
  -- ingreso, salida, gastos y ganancia, igual que una operacion retenida.
  -- Si una version anterior ya habia creado un movimiento abierto, se retira
  -- aqui para que la reclasificacion no deje saldo ni KPI inflados.
  IF COALESCE(v_op.flag_fuera_horario, false) AND NOT v_es_pagado THEN
    v_result := public.f_patch_tb_operacion_caja_revertir_informativa(
      p_id_operacion_proceso := p_id_operacion_proceso,
      p_id_usuario := p_id_usuario
    );

    RETURN v_result || jsonb_build_object(
      'informativo', true,
      'flag_fuera_horario', true,
      'id_operacion_proceso', p_id_operacion_proceso
    );
  END IF;

  v_tipo_servicio := UPPER(COALESCE(v_op.tipo_servicio, v_op.nombre_codigo_servicio, ''));
  v_tipo_flujo_pago_deuda := UPPER(COALESCE(v_op.tipo_flujo_pago_deuda, ''));
  v_tipo_movimiento := UPPER(
    COALESCE(
      p_tipo_movimiento,
      CASE
        WHEN v_tipo_servicio LIKE '%PAGO%DEUDA%' THEN 'SALIDA'
        ELSE 'INGRESO'
      END
    )
  );

  -- Un retorno de Pago Deuda y un directo representan ingresos conciliados.
  -- Nunca deben producir una salida de efectivizacion, aun si un consumidor
  -- conserva una seleccion anterior al cambio de flujo.
  IF v_tipo_movimiento = 'SALIDA'
     AND v_tipo_flujo_pago_deuda IN ('RETORNO', 'RETORNO_DIRECTO', 'DIRECTO_CAJA') THEN
    RETURN jsonb_build_object(
      'id_operacion_proceso', v_op.id,
      'tipo_flujo_pago_deuda', v_tipo_flujo_pago_deuda,
      'tipo_movimiento', v_tipo_movimiento,
      'monto_ingreso', 0,
      'monto_salida', 0,
      'monto_gasto', 0,
      'monto_ganancia', 0,
      'sin_movimiento', true,
      'desconectado', true,
      'motivo', 'El flujo no genera salida bancaria.'
    );
  END IF;

  -- Corte controlado de la relacion comercial: las operaciones bancarias
  -- nuevas se contabilizan desde tb_operacion_proceso/KPI V2 y no vuelven a
  -- crear filas en tb_operacion_caja. Si existe un movimiento legacy, se
  -- conserva el camino anterior para no romper historial ni reversas.
  IF LOWER(BTRIM(COALESCE(v_op.ruta_destino, v_op.ruta_origen, ''))) IN (
       'bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay'
     )
     AND v_tipo_servicio IN ('EFECTIVIZACION', 'POS')
     AND NOT EXISTS (
       SELECT 1
       FROM public.tb_operacion_caja c
       WHERE c.id_operacion_proceso = p_id_operacion_proceso
     ) THEN
    RETURN jsonb_build_object(
      'id_operacion_proceso', v_op.id,
      'tipo_movimiento', v_tipo_movimiento,
      'monto_ingreso', CASE WHEN v_tipo_movimiento = 'INGRESO' THEN COALESCE(v_op.monto_deposito_cliente, 0) ELSE 0 END,
      'monto_salida', CASE WHEN v_tipo_movimiento = 'SALIDA' THEN GREATEST(COALESCE(v_op.monto_transferencia_cliente, 0), 0) ELSE 0 END,
      'monto_gasto', CASE
        WHEN v_tipo_movimiento = 'INGRESO' THEN COALESCE(v_op.resultado_comision_banco_ingreso, 0)
        ELSE COALESCE(v_op.resultado_comision_banco_salida, 0)
      END,
      'monto_ganancia', 0,
      'sin_movimiento', true,
      'desconectado', true
    );
  END IF;

  v_reactivada_post_cierre :=
    v_op.id_caja_cierre IS NULL
    AND LOWER(BTRIM(COALESCE(v_op.ruta_destino, v_op.ruta_origen, ''))) IN ('banbif', 'scotiabank', 'interbank')
    AND v_tipo_servicio = 'EFECTIVIZACION'
    AND EXISTS (
      SELECT 1
      FROM public.tb_operacion_caja c
      WHERE c.id_operacion_proceso = p_id_operacion_proceso
        AND UPPER(BTRIM(COALESCE(c.tipo_movimiento, ''))) = 'SALIDA'
        AND c.id_caja_cierre IS NOT NULL
        AND c.tipo_origen <> 'PAGO_DEUDA_COMISION'
    );

  SELECT to_jsonb(c)
  INTO v_existente
  FROM public.tb_operacion_caja c
  WHERE c.id_operacion_proceso = p_id_operacion_proceso
    AND c.tipo_movimiento = v_tipo_movimiento
    AND c.tipo_origen <> 'PAGO_DEUDA_COMISION'
    AND NOT (
      v_reactivada_post_cierre
      AND UPPER(BTRIM(COALESCE(c.tipo_movimiento, ''))) = 'SALIDA'
      AND c.id_caja_cierre IS NOT NULL
    )
  ORDER BY c.id
  LIMIT 1;

  SELECT to_jsonb(c)
  INTO v_relacionada
  FROM public.tb_operacion_caja c
  WHERE c.id_operacion_proceso = p_id_operacion_proceso
    AND c.tipo_movimiento = CASE WHEN v_tipo_movimiento = 'INGRESO' THEN 'SALIDA' ELSE 'INGRESO' END
    AND c.tipo_origen <> 'PAGO_DEUDA_COMISION'
  ORDER BY c.id
  LIMIT 1;

  v_estado_id := COALESCE(p_id_estado, v_op.id_estado);
  v_estado_nombre := v_op.nombre_estado;

  IF v_estado_id IS NOT NULL THEN
    SELECT nombre
    INTO v_estado_nombre
    FROM public.tb_estado
    WHERE id = v_estado_id
    LIMIT 1;
  END IF;

  SELECT id, nombre
  INTO v_estado_retenido_id, v_estado_retenido_nombre
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'RETENIDO'
  LIMIT 1;

  IF p_nombre_usuario IS NOT NULL THEN
    v_nombre_usuario := p_nombre_usuario;
  ELSIF p_id_usuario IS NOT NULL THEN
    SELECT nombre
    INTO v_nombre_usuario
    FROM public.tb_usuario
    WHERE id = p_id_usuario
    LIMIT 1;
  ELSE
    v_nombre_usuario := COALESCE(v_op.nombre_usuario_gestor, v_op.nombre_usuario);
  END IF;

  IF v_tipo_movimiento = 'INGRESO' THEN
    SELECT
      c.id,
      c.saldo_actual,
      c.id_empresa,
      e.nombre AS nombre_empresa,
      c.id_empresa_cuenta_bancaria,
      ecb.id_banco,
      b.nombre AS nombre_banco
    INTO v_caja_destino
    FROM public.tb_caja_operativa c
    JOIN public.tb_empresa e ON e.id = c.id_empresa
    JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
    JOIN public.tb_banco b ON b.id = ecb.id_banco
    WHERE c.id_empresa = v_op.id_empresa_ingreso
      AND c.id_empresa_cuenta_bancaria = v_op.id_empresa_cuenta_ingreso
    LIMIT 1;

    IF v_caja_destino.id IS NULL THEN
      RETURN jsonb_build_object('error', 'No existe caja inicial para la empresa y cuenta de ingreso de la operacion.');
    END IF;

    v_id_caja := v_caja_destino.id;
    v_flag_retencion := COALESCE(v_op.flag_retenido, false);
    IF v_flag_retencion AND v_estado_retenido_id IS NOT NULL THEN
      v_estado_id := v_estado_retenido_id;
      v_estado_nombre := v_estado_retenido_nombre;
    END IF;
    v_monto_ingreso := COALESCE(v_op.monto_deposito_cliente, 0);
    IF v_tipo_flujo_pago_deuda IN ('RETORNO', 'RETORNO_DIRECTO', 'DIRECTO_CAJA') THEN
      v_monto_transferencia := 0;
    ELSE
      v_monto_transferencia := GREATEST(
        COALESCE(
          v_op.monto_transferencia_cliente,
          GREATEST(COALESCE(v_op.monto_deposito_cliente, 0) - COALESCE(v_op.resultado_comision_servicio, 0), 0),
          0
        ),
        0
      );
    END IF;
    v_monto_gasto := COALESCE(v_op.resultado_comision_banco_ingreso, 0);
    IF v_tipo_flujo_pago_deuda IN ('RETORNO', 'RETORNO_DIRECTO', 'DIRECTO_CAJA') THEN
      v_monto_ganancia := 0;
      v_detalle := CASE
        WHEN v_tipo_flujo_pago_deuda = 'DIRECTO_CAJA' THEN 'Ingreso directo a caja'
        WHEN v_tipo_flujo_pago_deuda = 'RETORNO_DIRECTO' THEN 'Retorno directo Pago Deuda'
        ELSE 'Retorno Pago Deuda'
      END;
    ELSE
      v_monto_ganancia := GREATEST(
        v_monto_ingreso -
        v_monto_transferencia -
        v_monto_gasto -
        COALESCE(v_op.resultado_comision_banco_salida, 0),
        0
      );
      v_detalle := 'Operacion comercial de ingreso';
    END IF;
  ELSIF v_tipo_movimiento = 'SALIDA' THEN
    SELECT
      c.id,
      c.saldo_actual,
      c.id_empresa,
      e.nombre AS nombre_empresa,
      c.id_empresa_cuenta_bancaria,
      ecb.id_banco,
      b.nombre AS nombre_banco
    INTO v_caja_destino
    FROM public.tb_caja_operativa c
    JOIN public.tb_empresa e ON e.id = c.id_empresa
    JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
    JOIN public.tb_banco b ON b.id = ecb.id_banco
    WHERE c.id_empresa = v_op.id_empresa_salida
      AND c.id_empresa_cuenta_bancaria = v_op.id_empresa_cuenta_salida
    LIMIT 1;

    IF v_caja_destino.id IS NULL THEN
      RETURN jsonb_build_object('error', 'No existe caja inicial para la empresa y cuenta de salida de la operacion.');
    END IF;

    v_id_caja := v_caja_destino.id;
    v_monto_salida := GREATEST(
      COALESCE(v_op.monto_transferencia_cliente, v_op.monto_deposito_cliente, 0),
      0
    );
    v_monto_gasto := COALESCE(v_op.resultado_comision_banco_salida, 0);
    v_detalle := 'Operacion comercial de salida';
  ELSE
    RETURN jsonb_build_object('error', 'tipo_movimiento debe ser INGRESO o SALIDA.');
  END IF;

  IF v_tipo_movimiento = 'INGRESO' AND v_monto_ingreso <= 0 THEN
    RETURN jsonb_build_object('error', 'La operacion no tiene monto de ingreso para caja.');
  END IF;

  IF v_tipo_movimiento = 'SALIDA' AND v_monto_salida <= 0 THEN
    IF v_existente IS NULL THEN
      -- Una transferencia cero es un pago valido sin salida financiera.
      RETURN jsonb_build_object(
        'id_operacion_proceso', v_op.id,
        'tipo_movimiento', 'SALIDA',
        'monto_salida', 0,
        'monto_gasto', 0,
        'monto_ganancia', 0,
        'sin_movimiento', true
      );
    END IF;
  END IF;

  IF v_existente IS NOT NULL THEN
    v_id_movimiento := (v_existente->>'id')::bigint;
    v_id_relacionada := NULLIF(v_relacionada->>'id', '')::bigint;

    SELECT *
    INTO v_mov
    FROM public.tb_operacion_caja
    WHERE id = v_id_movimiento
    FOR UPDATE;

    IF v_mov.id_caja_cierre IS NOT NULL THEN
      RETURN v_existente || jsonb_build_object('idempotente', true, 'cerrado', true);
    END IF;

    IF v_tipo_movimiento = 'SALIDA' THEN
    END IF;

    IF v_tipo_movimiento = 'INGRESO'
       AND UPPER(BTRIM(COALESCE(v_mov.tipo_movimiento, ''))) = 'INGRESO'
       AND v_mov.id_caja = v_id_caja THEN
      -- Reemplazar un ingreso abierto mediante diferencias evita una reversa
      -- intermedia negativa cuando el importe ya fue utilizado en salidas.
      SELECT saldo_actual
      INTO v_saldo_anterior_nuevo
      FROM public.tb_caja_operativa
      WHERE id = v_id_caja
      LIMIT 1
      FOR UPDATE;

      IF UPPER(BTRIM(COALESCE(v_mov.nombre_estado, ''))) = 'RETENIDO' THEN
        v_saldo_delta_anterior := 0;
        v_delta_ingresos_retenido_anterior := COALESCE(v_mov.monto_ingreso, 0);
        v_delta_ganancia_retenido_anterior := COALESCE(v_mov.monto_ganancia, 0);
      ELSE
        v_saldo_delta_anterior := COALESCE(v_mov.monto_ingreso, 0);
        v_delta_ingresos_anterior := COALESCE(v_mov.monto_ingreso, 0);
        v_delta_total_recaudado_anterior := COALESCE(v_mov.monto_ingreso, 0);
        v_delta_ganancia_anterior := COALESCE(v_mov.monto_ganancia, 0);
      END IF;
      v_delta_gastos_anterior := COALESCE(v_mov.monto_gasto, 0);
      IF COALESCE(v_mov.flag_contabiliza_operacion, true) THEN
        v_delta_operaciones_anterior := 1;
      END IF;

      IF UPPER(BTRIM(COALESCE(v_estado_nombre, v_op.nombre_estado, v_mov.nombre_estado))) = 'RETENIDO' THEN
        v_saldo_delta_nuevo := 0;
        v_delta_ingresos_retenido_nuevo := COALESCE(v_monto_ingreso, 0);
        v_delta_ganancia_retenido_nuevo := COALESCE(v_monto_ganancia, 0);
      ELSE
        v_saldo_delta_nuevo := COALESCE(v_monto_ingreso, 0);
        v_delta_ingresos_nuevo := COALESCE(v_monto_ingreso, 0);
        v_delta_total_recaudado_nuevo := COALESCE(v_monto_ingreso, 0);
        v_delta_ganancia_nuevo := COALESCE(v_monto_ganancia, 0);
      END IF;
      v_delta_gastos_nuevo := COALESCE(v_monto_gasto, 0);
      IF COALESCE(v_mov.flag_contabiliza_operacion, true) THEN
        v_delta_operaciones_nuevo := 1;
      END IF;

      v_saldo_actual_nuevo := COALESCE(v_saldo_anterior_nuevo, 0)
        - v_saldo_delta_anterior
        + v_saldo_delta_nuevo;

      UPDATE public.tb_caja_operativa
      SET saldo_actual = v_saldo_actual_nuevo,
          saldo_total = v_saldo_actual_nuevo,
          total_recaudado = GREATEST(
            COALESCE(total_recaudado, 0)
              - v_delta_total_recaudado_anterior
              + v_delta_total_recaudado_nuevo,
            0
          ),
          ingresos = GREATEST(
            COALESCE(ingresos, 0)
              - v_delta_ingresos_anterior
              + v_delta_ingresos_nuevo,
            0
          ),
          ingresos_retenido = GREATEST(
            COALESCE(ingresos_retenido, 0)
              - v_delta_ingresos_retenido_anterior
              + v_delta_ingresos_retenido_nuevo,
            0
          ),
          gastos = GREATEST(
            COALESCE(gastos, 0)
              - v_delta_gastos_anterior
              + v_delta_gastos_nuevo,
            0
          ),
          ganancia = GREATEST(
            COALESCE(ganancia, 0)
              - v_delta_ganancia_anterior
              + v_delta_ganancia_nuevo,
            0
          ),
          ganancia_retenido = GREATEST(
            COALESCE(ganancia_retenido, 0)
              - v_delta_ganancia_retenido_anterior
              + v_delta_ganancia_retenido_nuevo,
            0
          ),
          operaciones = GREATEST(
            COALESCE(operaciones, 0)
              - v_delta_operaciones_anterior
              + v_delta_operaciones_nuevo,
            0
          ),
          id_usuario = COALESCE(p_id_usuario, id_usuario)
      WHERE id = v_id_caja;

      IF current_setting('app.defer_kpi_sync', true) IS DISTINCT FROM 'on' THEN
        PERFORM public.f_sync_tb_caja_operativa_despues_movimiento(v_id_caja, p_id_usuario);
      END IF;
    ELSIF v_tipo_movimiento = 'SALIDA'
      AND UPPER(BTRIM(COALESCE(v_mov.tipo_movimiento, ''))) = 'SALIDA'
      AND UPPER(BTRIM(COALESCE(p_tipo_origen, ''))) = 'PAGO_DEUDA'
      AND UPPER(BTRIM(COALESCE(v_mov.tipo_origen, ''))) = 'PAGO_DEUDA'
      AND v_mov.id_caja = v_id_caja
      AND COALESCE(v_mov.monto_salida, 0) = COALESCE(v_monto_salida, 0)
      AND COALESCE(v_mov.monto_gasto, 0) = COALESCE(v_monto_gasto, 0)
      AND COALESCE(v_mov.flag_contabiliza_operacion, true) = true THEN
      -- Procesado -> Pagado no cambia dinero ni contador. Mantener el
      -- movimiento y su saldo historico; actualizar solo metadatos abajo.
      v_saldo_anterior_nuevo := v_mov.saldo_anterior;
      v_saldo_actual_nuevo := v_mov.saldo_actual;
    ELSE
      PERFORM public.f_apply_tb_operacion_caja_delta(
        p_id_caja := v_mov.id_caja,
        p_tipo_movimiento := v_mov.tipo_movimiento,
        p_nombre_estado := v_mov.nombre_estado,
        p_monto_ingreso := v_mov.monto_ingreso,
        p_monto_gasto := v_mov.monto_gasto,
        p_monto_ganancia := v_mov.monto_ganancia,
        p_monto_salida := v_mov.monto_salida,
        p_flag_contabiliza_operacion := v_mov.flag_contabiliza_operacion,
        p_factor := -1,
        p_id_usuario := COALESCE(p_id_usuario, v_op.id_usuario_gestor, v_op.id_usuario)
      );

      SELECT saldo_actual
      INTO v_saldo_anterior_nuevo
      FROM public.tb_caja_operativa
      WHERE id = v_id_caja
      LIMIT 1;

      v_saldo_actual_nuevo := public.f_apply_tb_operacion_caja_delta(
        p_id_caja := v_id_caja,
        p_tipo_movimiento := v_tipo_movimiento,
        p_nombre_estado := COALESCE(v_estado_nombre, v_op.nombre_estado, v_mov.nombre_estado),
        p_monto_ingreso := v_monto_ingreso,
        p_monto_gasto := v_monto_gasto,
        p_monto_ganancia := v_monto_ganancia,
        p_monto_salida := v_monto_salida,
        p_flag_contabiliza_operacion := COALESCE(v_mov.flag_contabiliza_operacion, true),
        p_factor := 1,
        p_id_usuario := COALESCE(p_id_usuario, v_op.id_usuario_gestor, v_op.id_usuario)
      );
    END IF;

    UPDATE public.tb_operacion_caja
    SET id_caja = v_id_caja,
        id_operacion_caja_relacionada = v_id_relacionada,
        tipo_origen = CASE
          WHEN v_tipo_movimiento = 'INGRESO' AND v_flag_retencion THEN tipo_origen
          ELSE COALESCE(p_tipo_origen, tipo_origen)
        END,
        id_codigo_servicio = v_op.id_codigo_servicio,
        nombre_codigo_servicio = v_op.nombre_codigo_servicio,
        dni_cliente = v_op.dni_cliente,
        nombre_cliente = v_op.nombre_cliente,
        codigo_operacion = v_op.codigo_operacion_deposito_cliente,
        detalle = v_detalle,
        id_empresa = v_caja_destino.id_empresa,
        nombre_empresa = v_caja_destino.nombre_empresa,
        id_empresa_cuenta_bancaria = v_caja_destino.id_empresa_cuenta_bancaria,
        id_banco = v_caja_destino.id_banco,
        nombre_banco = v_caja_destino.nombre_banco,
        id_banco_tercero = COALESCE(v_op.id_banco_cliente_transferencia, v_op.id_banco_cliente),
        nombre_banco_tercero = COALESCE(v_op.nombre_banco_cliente_transferencia, v_op.nombre_banco_cliente),
        monto_ingreso = v_monto_ingreso,
        monto_gasto = v_monto_gasto,
        monto_ganancia = v_monto_ganancia,
        monto_salida = v_monto_salida,
        saldo_anterior = v_saldo_anterior_nuevo,
        saldo_actual = v_saldo_actual_nuevo,
        id_estado = COALESCE(v_estado_id, id_estado),
        nombre_estado = COALESCE(v_estado_nombre, nombre_estado),
        id_usuario = COALESCE(p_id_usuario, v_op.id_usuario_gestor, v_op.id_usuario, id_usuario),
        nombre_usuario = COALESCE(v_nombre_usuario, nombre_usuario),
        tipo_facturacion = COALESCE(v_op.tipo_facturacion, 'Boleta')
    WHERE id = v_id_movimiento;

    IF v_id_relacionada IS NOT NULL
       AND NOT EXISTS (
         SELECT 1
         FROM public.tb_operacion_caja c
         WHERE c.id = v_id_relacionada
           AND c.id_caja_cierre IS NOT NULL
       ) THEN
      PERFORM public.f_patch_tb_operacion_caja(
        p_id := v_id_relacionada,
        p_id_operacion_caja_relacionada := v_id_movimiento,
        p_id_estado := p_id_estado,
        p_id_usuario := COALESCE(p_id_usuario, v_op.id_usuario_gestor, v_op.id_usuario),
        p_nombre_usuario := COALESCE(p_nombre_usuario, v_op.nombre_usuario_gestor, v_op.nombre_usuario),
        p_tipo_facturacion := COALESCE(v_op.tipo_facturacion, 'Boleta')
      );
    END IF;

    SELECT x
    INTO v_result
    FROM public.f_get_tb_operacion_caja(p_id := v_id_movimiento) AS x
    LIMIT 1;

    RETURN v_result || jsonb_build_object('idempotente', true);
  END IF;

  v_result := public.f_post_tb_operacion_caja(
    p_id_caja := v_id_caja,
    p_tipo_origen := COALESCE(p_tipo_origen, 'EFECTIVIZACION'),
    p_tipo_movimiento := v_tipo_movimiento,
    p_id_operacion_proceso := v_op.id,
    p_id_codigo_servicio := v_op.id_codigo_servicio,
    p_nombre_codigo_servicio := v_op.nombre_codigo_servicio,
    p_dni_cliente := v_op.dni_cliente,
    p_nombre_cliente := v_op.nombre_cliente,
    p_codigo_operacion := v_op.codigo_operacion_deposito_cliente,
    p_detalle := v_detalle,
    p_id_banco_tercero := COALESCE(v_op.id_banco_cliente_transferencia, v_op.id_banco_cliente),
    p_nombre_banco_tercero := COALESCE(v_op.nombre_banco_cliente_transferencia, v_op.nombre_banco_cliente),
    p_monto_ingreso := v_monto_ingreso,
    p_monto_gasto := v_monto_gasto,
    p_monto_ganancia := v_monto_ganancia,
    p_monto_salida := v_monto_salida,
    p_flag_contabiliza_operacion := true,
    p_id_estado := COALESCE(v_estado_id, p_id_estado, v_op.id_estado),
    p_id_usuario := COALESCE(p_id_usuario, v_op.id_usuario_gestor, v_op.id_usuario),
    p_nombre_usuario := COALESCE(p_nombre_usuario, v_op.nombre_usuario_gestor, v_op.nombre_usuario),
    p_tipo_facturacion := COALESCE(v_op.tipo_facturacion, 'Boleta')
  );

  IF v_result ? 'error' THEN
    RETURN v_result;
  END IF;

  v_id_movimiento := (v_result->>'id')::bigint;
  v_id_relacionada := NULLIF(v_relacionada->>'id', '')::bigint;

  IF v_id_relacionada IS NOT NULL
     AND NOT EXISTS (
       SELECT 1
       FROM public.tb_operacion_caja c
       WHERE c.id = v_id_relacionada
         AND c.id_caja_cierre IS NOT NULL
     ) THEN
    v_result := public.f_patch_tb_operacion_caja(
      p_id := v_id_movimiento,
      p_id_operacion_caja_relacionada := v_id_relacionada,
      p_id_estado := p_id_estado,
      p_id_usuario := COALESCE(p_id_usuario, v_op.id_usuario_gestor, v_op.id_usuario),
      p_nombre_usuario := COALESCE(p_nombre_usuario, v_op.nombre_usuario_gestor, v_op.nombre_usuario),
      p_tipo_facturacion := COALESCE(v_op.tipo_facturacion, 'Boleta')
    );

    PERFORM public.f_patch_tb_operacion_caja(
      p_id := v_id_relacionada,
      p_id_operacion_caja_relacionada := v_id_movimiento,
      p_id_estado := p_id_estado,
      p_id_usuario := COALESCE(p_id_usuario, v_op.id_usuario_gestor, v_op.id_usuario),
      p_nombre_usuario := COALESCE(p_nombre_usuario, v_op.nombre_usuario_gestor, v_op.nombre_usuario),
      p_tipo_facturacion := COALESCE(v_op.tipo_facturacion, 'Boleta')
    );
  END IF;

  RETURN v_result;
END;
$match_release$;
REVOKE ALL ON FUNCTION public.f_lock_tb_pago_deuda_familia(bigint,bigint),public.f_lock_tb_cajas_operativas(bigint[]) FROM PUBLIC,anon,authenticated;
COMMIT;
