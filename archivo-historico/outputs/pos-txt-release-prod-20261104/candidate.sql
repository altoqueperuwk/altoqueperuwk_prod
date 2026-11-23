CREATE OR REPLACE FUNCTION public.f_patch_tb_operacion_proceso_eliminar(p_id bigint, p_id_usuario bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $pos_release$
DECLARE
  v_actual record;
  v_mov record;
  v_estado_eliminado_id bigint;
  v_estado_eliminado_nombre character varying;
  v_snapshot jsonb := '[]'::jsonb;
  v_usuario bigint;
  v_ruta character varying;
  v_es_linkpago boolean := false;
  v_es_pos_pagado boolean := false;
  v_actor_id bigint;
  v_actor_autorizado boolean := false;
  v_saldo_caja numeric;
  v_saldo_simulado numeric;
  v_caja_simulada bigint;
  v_monto_reversion numeric;
  v_es_operacion_pendiente boolean := false;
  v_movimientos_cerrados_conservados integer := 0;
BEGIN
  SELECT * INTO v_actual
  FROM public.tb_operacion_proceso
  WHERE id = p_id
  FOR UPDATE;

  IF v_actual.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La operacion no existe.');
  END IF;

  v_es_linkpago := LOWER(COALESCE(v_actual.ruta_origen, '')) = 'linkpago';
  v_es_pos_pagado := LOWER(COALESCE(v_actual.ruta_origen, '')) = 'pos'
    AND (v_actual.id_estado = 4 OR UPPER(BTRIM(COALESCE(v_actual.nombre_estado, ''))) = 'PAGADO');
  v_es_operacion_pendiente := NOT v_es_pos_pagado
    AND UPPER(BTRIM(COALESCE(v_actual.nombre_estado, ''))) IN ('PENDIENTE', 'RECHAZADO');
  v_usuario := COALESCE(p_id_usuario, v_actual.id_usuario_gestor, v_actual.id_usuario);

  IF v_es_linkpago OR v_es_pos_pagado THEN
    IF auth.uid() IS NULL THEN
      RETURN jsonb_build_object('error', 'Sesion autenticada requerida para eliminar Link Pago o POS pagado.');
    END IF;

    SELECT u.id,
      u.id_estado = 1 AND (
        COALESCE(u.flag_super_admin, false)
        OR u.id_rol IN (1, 3)
        OR UPPER(BTRIM(COALESCE(r.nombre, ''))) IN ('ADMINISTRADOR', 'JEFE DE TIENDA')
      )
    INTO v_actor_id, v_actor_autorizado
    FROM public.tb_usuario u
    LEFT JOIN public.tb_rol r ON r.id = u.id_rol
    WHERE u.auth_user_id = auth.uid()
       OR (
         u.auth_user_id IS NULL
         AND LOWER(BTRIM(u.email)) = LOWER(BTRIM(auth.jwt() ->> 'email'))
       )
    ORDER BY (u.auth_user_id = auth.uid()) DESC NULLS LAST, u.id
    LIMIT 1;

    IF NOT COALESCE(v_actor_autorizado, false) THEN
      RETURN jsonb_build_object('error', 'Solo administrador o jefe de tienda activo puede eliminar Link Pago o POS pagado.');
    END IF;
    IF p_id_usuario IS NOT NULL AND p_id_usuario IS DISTINCT FROM v_actor_id THEN
      RETURN jsonb_build_object('error', 'El usuario indicado no corresponde a la sesion autenticada.');
    END IF;
    v_usuario := v_actor_id;
  END IF;

  IF LOWER(COALESCE(v_actual.ruta_origen, '')) = 'pos'
     AND NOT v_es_pos_pagado
     AND EXISTS (
       SELECT 1
       FROM public.tb_usuario u
       LEFT JOIN public.tb_rol r ON r.id = u.id_rol
       WHERE u.id = p_id_usuario
         AND (
           u.id_rol = 3
           OR UPPER(BTRIM(COALESCE(r.nombre, ''))) = 'JEFE DE TIENDA'
         )
     )
     AND (
       v_actual.id_usuario_solicitud IS NULL
       OR v_actual.id_usuario_solicitud IS DISTINCT FROM p_id_usuario
     ) THEN
    RETURN jsonb_build_object('error', 'Solo el usuario que registro la operacion puede eliminarla.');
  END IF;

  IF COALESCE(v_actual.id_estado, 0) = 10
     OR UPPER(COALESCE(v_actual.nombre_estado, '')) = 'ELIMINADO'
     OR (
       (v_actual.id_estado = 4 OR UPPER(COALESCE(v_actual.nombre_estado, '')) = 'PAGADO')
       AND NOT (v_es_linkpago OR v_es_pos_pagado)
     ) THEN
    RETURN jsonb_build_object('error', 'No se puede eliminar una operacion Pagada o Eliminada.');
  END IF;

  IF v_es_pos_pagado AND v_actual.id_caja_cierre IS NOT NULL THEN
    RETURN jsonb_build_object('error', 'No se puede eliminar una operacion incluida en un cierre de caja.');
  END IF;

  IF EXISTS (
    SELECT 1
    FROM public.tb_operacion_caja c
    WHERE c.id_operacion_proceso = p_id
      AND c.id_caja_cierre IS NOT NULL
  ) AND NOT v_es_operacion_pendiente THEN
    RETURN jsonb_build_object('error', 'No se puede eliminar una operacion con movimientos cerrados por caja.');
  END IF;

  -- Validate the reversal before changing the caja. A prior income may have
  -- already been consumed by later operations in the same open cycle.
  FOR v_mov IN
    SELECT c.*
    FROM public.tb_operacion_caja c
    WHERE c.id_operacion_proceso = p_id
      AND (c.id_caja_cierre IS NULL OR v_es_operacion_pendiente)
    ORDER BY c.id
  LOOP
    IF v_caja_simulada IS DISTINCT FROM v_mov.id_caja THEN
      SELECT c.saldo_actual
      INTO v_saldo_caja
      FROM public.tb_caja_operativa c
      WHERE c.id = v_mov.id_caja
      FOR UPDATE;

      v_caja_simulada := v_mov.id_caja;
      v_saldo_simulado := COALESCE(v_saldo_caja, 0);
    END IF;

    IF UPPER(BTRIM(COALESCE(v_mov.tipo_movimiento, ''))) = 'INGRESO' THEN
      IF UPPER(BTRIM(COALESCE(v_mov.nombre_estado, ''))) = 'RETENIDO' THEN
        v_monto_reversion := -COALESCE(v_mov.monto_gasto, 0);
      ELSE
        v_monto_reversion := COALESCE(v_mov.monto_ingreso, 0) - COALESCE(v_mov.monto_gasto, 0);
      END IF;
    ELSIF UPPER(BTRIM(COALESCE(v_mov.tipo_movimiento, ''))) = 'SALIDA' THEN
      v_monto_reversion := -(COALESCE(v_mov.monto_salida, 0) + COALESCE(v_mov.monto_gasto, 0));
    ELSE
      v_monto_reversion := 0;
    END IF;

    v_saldo_simulado := COALESCE(v_saldo_simulado, 0) - v_monto_reversion;

    IF v_saldo_simulado < 0 THEN
      RETURN jsonb_build_object(
        'error', 'No se puede eliminar la operacion porque la caja no tiene saldo suficiente para revertir el movimiento.',
        'saldo_disponible', COALESCE(v_saldo_caja, 0),
        'monto_reversion', ABS(v_monto_reversion),
        'id_caja', v_mov.id_caja
      );
    END IF;
  END LOOP;

  -- Los movimientos ya cerrados de una operacion pendiente se conservan como
  -- historico. Solo se descuenta su impacto del saldo de la caja viva.
  IF v_es_operacion_pendiente THEN
    FOR v_mov IN
      SELECT c.*
      FROM public.tb_operacion_caja c
      WHERE c.id_operacion_proceso = p_id
        AND c.id_caja_cierre IS NOT NULL
      ORDER BY c.id
    LOOP
      IF UPPER(BTRIM(COALESCE(v_mov.tipo_movimiento, ''))) = 'INGRESO' THEN
        IF UPPER(BTRIM(COALESCE(v_mov.nombre_estado, ''))) = 'RETENIDO' THEN
          v_monto_reversion := -COALESCE(v_mov.monto_gasto, 0);
        ELSE
          v_monto_reversion := COALESCE(v_mov.monto_ingreso, 0) - COALESCE(v_mov.monto_gasto, 0);
        END IF;
      ELSIF UPPER(BTRIM(COALESCE(v_mov.tipo_movimiento, ''))) = 'SALIDA' THEN
        v_monto_reversion := -(COALESCE(v_mov.monto_salida, 0) + COALESCE(v_mov.monto_gasto, 0));
      ELSE
        v_monto_reversion := 0;
      END IF;

      UPDATE public.tb_caja_operativa c
      SET saldo_actual = c.saldo_actual - v_monto_reversion,
          saldo_total = c.saldo_total - v_monto_reversion,
          id_usuario = COALESCE(v_usuario, c.id_usuario)
      WHERE c.id = v_mov.id_caja;

      v_movimientos_cerrados_conservados := v_movimientos_cerrados_conservados + 1;
    END LOOP;
  END IF;

  SELECT id, nombre INTO v_estado_eliminado_id, v_estado_eliminado_nombre
  FROM public.tb_estado
  WHERE id = 10 OR UPPER(nombre) = 'ELIMINADO'
  ORDER BY id
  LIMIT 1;

  IF v_estado_eliminado_id IS NULL THEN
    RETURN jsonb_build_object('error', 'No existe el estado Eliminado (id 10).');
  END IF;

  SELECT COALESCE(v_actual.ruta_destino, v_actual.ruta_origen) INTO v_ruta;

  SELECT COALESCE(jsonb_agg(to_jsonb(c) ORDER BY c.id), '[]'::jsonb)
  INTO v_snapshot
  FROM public.tb_operacion_caja c
  WHERE c.id_operacion_proceso = p_id
    AND c.id_caja_cierre IS NULL;

  INSERT INTO public.tb_operacion_proceso_eliminada (
    id_operacion_proceso,
    id_estado_anterior,
    nombre_estado_anterior,
    flag_retenido_anterior,
    movimientos_snapshot,
    id_usuario
  )
  VALUES (
    p_id,
    v_actual.id_estado,
    CASE WHEN COALESCE(v_actual.flag_retenido, false) THEN 'Retenido' ELSE v_actual.nombre_estado END,
    COALESCE(v_actual.flag_retenido, false),
    v_snapshot,
    v_usuario
  )
  ON CONFLICT (id_operacion_proceso) DO UPDATE SET
    id_estado_anterior = EXCLUDED.id_estado_anterior,
    nombre_estado_anterior = EXCLUDED.nombre_estado_anterior,
    flag_retenido_anterior = EXCLUDED.flag_retenido_anterior,
    movimientos_snapshot = EXCLUDED.movimientos_snapshot,
    id_usuario = EXCLUDED.id_usuario,
    fecha_eliminacion = now();

  IF NOT v_es_linkpago THEN
    FOR v_mov IN
      SELECT *
      FROM public.tb_operacion_caja
      WHERE id_operacion_proceso = p_id
        AND id_caja_cierre IS NULL
      ORDER BY id
    LOOP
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
        p_id_usuario := v_usuario
      );

      UPDATE public.tb_operacion_caja
      SET id_operacion_caja_relacionada = NULL
      WHERE id_operacion_caja_relacionada = v_mov.id;

      DELETE FROM public.tb_operacion_caja WHERE id = v_mov.id;
    END LOOP;
  END IF;

  UPDATE public.tb_operacion_proceso
  SET id_estado = v_estado_eliminado_id,
      nombre_estado = v_estado_eliminado_nombre,
      flag_retenido = false,
      id_usuario_gestor = CASE WHEN v_es_pos_pagado THEN v_usuario ELSE COALESCE(p_id_usuario, id_usuario_gestor) END,
      fecha_retencion = NULL,
      id_usuario_retiene = NULL,
      nombre_usuario_retiene = NULL,
      motivo_retencion = NULL
  WHERE id = p_id;

  PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta, v_usuario);
  IF NOT v_es_linkpago THEN
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(v_ruta, v_usuario);
  END IF;

  RETURN jsonb_build_object(
    'id', p_id,
    'id_estado', v_estado_eliminado_id,
    'nombre_estado', v_estado_eliminado_nombre,
    'movimientos_revertidos', jsonb_array_length(v_snapshot),
    'movimientos_historicos_conservados', v_movimientos_cerrados_conservados
  );
END;
$pos_release$;