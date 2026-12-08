-- 02. Pago Deuda: reiniciar devolucion y eliminar comision
-- Copia de backend_implementacion/39.operaciones_pago_deuda_reversion.sql. Todo o nada: si algo falla, no se instala nada.
BEGIN;
SET LOCAL lock_timeout = '5s';

-- ============================================================================
-- 39. PAGO DEUDA: REINICIAR LA DEVOLUCION (paso 3 o 4 -> paso 2)
-- Deshace la comision y el enlace con los depositos. La transferencia al cliente
-- (SALIDA) se conserva. Incluye eliminar solo la comision (paso 4 -> paso 3).
-- No modifica funciones existentes.
-- Requiere 04 y 05.
-- ============================================================================

-- Auditoria de cada reinicio, con la copia de como estaba todo antes.
CREATE TABLE IF NOT EXISTS public.tb_pago_deuda_reversion (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_usuario bigint NOT NULL,
  nombre_usuario character varying,
  ids_deuda bigint[] NOT NULL,
  ids_deposito bigint[] NOT NULL,
  estado_anterior jsonb NOT NULL,
  fecha_registro timestamp with time zone NOT NULL DEFAULT now()
);

-- Solo se accede por las funciones.
ALTER TABLE public.tb_pago_deuda_reversion ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.tb_pago_deuda_reversion FROM PUBLIC, anon, authenticated;

-- Usuario de la sesion, si puede reiniciar: Administrador, Jefe de Tienda,
-- Area de Pagos o super administrador. Devuelve NULL en caso contrario.
CREATE OR REPLACE FUNCTION public.f_private_pago_deuda_reversion_usuario()
RETURNS bigint
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT u.id
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id = u.id_estado
  LEFT JOIN public.tb_rol r ON r.id = u.id_rol
  WHERE auth.uid() IS NOT NULL
    AND UPPER(e.nombre) = 'ACTIVO'
    AND (
      u.auth_user_id = auth.uid()
      OR (u.auth_user_id IS NULL AND LOWER(u.email) = LOWER(auth.jwt() ->> 'email'))
    )
    AND (
      COALESCE(u.flag_super_admin, false)
      OR TRANSLATE(UPPER(BTRIM(COALESCE(r.nombre, ''))), 'Á', 'A')
         IN ('ADMINISTRADOR', 'JEFE DE TIENDA', 'AREA DE PAGOS')
    )
  ORDER BY (u.auth_user_id = auth.uid()) DESC NULLS LAST
  LIMIT 1;
$$;

-- Que se desharia y, si no se puede, por que. No cambia nada.
CREATE OR REPLACE FUNCTION public.f_private_pago_deuda_reversion_analisis(p_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_raiz bigint;
  v_deudas bigint[];
  v_raices bigint[];
  v_depositos bigint[] := '{}';
  v_previas integer;
  v_previos integer;
  v_bloqueo text;
  v_avisos jsonb := '[]'::jsonb;
BEGIN
  SELECT COALESCE(op.id_operacion_padre, op.id) INTO v_raiz
  FROM public.tb_operacion_proceso op
  WHERE op.id = p_id;

  SELECT ARRAY(
    SELECT op.id FROM public.tb_operacion_proceso op
    WHERE op.id_operacion_padre = v_raiz
      AND UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'BANCO'
    ORDER BY op.id
  ) INTO v_deudas;

  IF cardinality(v_deudas) = 0 THEN
    RETURN jsonb_build_object('puede_reiniciar', false,
      'motivo_bloqueo', 'No se encontro la solicitud de Pago Deuda.');
  END IF;

  -- Un deposito puede cubrir varias deudas y una deuda puede tener varios
  -- depositos: se amplia el grupo hasta que no aparezca nada nuevo.
  LOOP
    v_previas := cardinality(v_deudas);
    v_previos := cardinality(v_depositos);

    SELECT ARRAY(
      SELECT r.id FROM public.tb_operacion_proceso r
      WHERE UPPER(BTRIM(COALESCE(r.tipo_flujo_pago_deuda, ''))) = 'RETORNO'
        AND (
          r.id_operacion_match = ANY(v_deudas)
          OR r.id = ANY(ARRAY(
            SELECT d.id_operacion_match FROM public.tb_operacion_proceso d
            WHERE d.id = ANY(v_deudas)
          ))
          OR r.id = ANY(ARRAY(
            SELECT a.id_operacion_retorno FROM public.tb_pago_deuda_match_distribucion a
            WHERE a.id_pago_deuda = ANY(v_deudas)
          ))
        )
      ORDER BY r.id
    ) INTO v_depositos;

    SELECT ARRAY(
      SELECT d.id FROM public.tb_operacion_proceso d
      WHERE UPPER(COALESCE(d.tipo_flujo_pago_deuda, '')) = 'BANCO'
        AND (
          d.id = ANY(v_deudas)
          OR d.id_operacion_match = ANY(v_depositos)
          OR d.id = ANY(ARRAY(
            SELECT r.id_operacion_match FROM public.tb_operacion_proceso r
            WHERE r.id = ANY(v_depositos)
          ))
          OR d.id = ANY(ARRAY(
            SELECT a.id_pago_deuda FROM public.tb_pago_deuda_match_distribucion a
            WHERE a.id_operacion_retorno = ANY(v_depositos)
          ))
        )
      ORDER BY d.id
    ) INTO v_deudas;

    EXIT WHEN cardinality(v_deudas) = v_previas AND cardinality(v_depositos) = v_previos;
  END LOOP;

  SELECT ARRAY(
    SELECT DISTINCT COALESCE(d.id_operacion_padre, d.id)
    FROM public.tb_operacion_proceso d WHERE d.id = ANY(v_deudas)
    ORDER BY 1
  ) INTO v_raices;

  -- Reglas de bloqueo, de la mas importante a la menos.
  IF EXISTS (
    SELECT 1 FROM unnest(v_raices || v_depositos) x(id)
    WHERE public.f_get_tb_pago_deuda_tiene_cierre(x.id)
  ) OR EXISTS (
    SELECT 1 FROM public.tb_operacion_proceso o
    WHERE o.id = ANY(v_deudas || v_raices || v_depositos)
      AND (o.id_caja_cierre IS NOT NULL OR o.id_caja_cierre_ingreso IS NOT NULL
        OR o.id_caja_cierre_salida IS NOT NULL)
  ) THEN
    v_bloqueo := 'Ya pertenece a un cierre de caja.';
  ELSIF cardinality(v_depositos) = 0 AND NOT EXISTS (
    SELECT 1 FROM public.tb_operacion_caja c
    WHERE c.id_operacion_proceso = ANY(v_raices || v_deudas)
      AND c.tipo_origen = 'PAGO_DEUDA_COMISION'
  ) THEN
    v_bloqueo := 'No hay devolucion ni comision que reiniciar.';
  ELSIF EXISTS (
    SELECT 1 FROM public.tb_operacion_proceso d
    WHERE d.id = ANY(v_deudas)
      AND UPPER(BTRIM(COALESCE(d.nombre_estado, ''))) NOT IN ('PROCESADO', 'PAGADO')
  ) THEN
    v_bloqueo := 'La deuda no esta transferida.';
  ELSIF EXISTS (
    SELECT 1 FROM public.tb_operacion_proceso r
    WHERE r.id_operacion_padre = ANY(v_deudas)
      AND UPPER(BTRIM(COALESCE(r.tipo_flujo_pago_deuda, ''))) IN ('RETORNO', 'RETORNO_DIRECTO')
  ) THEN
    v_bloqueo := 'Tiene un retorno con un enlace antiguo que no se puede reiniciar.';
  ELSIF EXISTS (
    SELECT 1 FROM public.tb_operacion_proceso r
    WHERE r.id = ANY(v_depositos)
      AND UPPER(BTRIM(COALESCE(r.nombre_estado, ''))) <> 'PAGADO'
  ) THEN
    v_bloqueo := 'Un deposito enlazado cambio de estado.';
  ELSIF EXISTS (
    -- monto_devuelto es entero: se tolera el redondeo.
    SELECT 1 FROM public.tb_operacion_proceso d
    WHERE d.id = ANY(v_deudas)
      AND ABS(COALESCE(d.monto_devuelto, 0) - (
        COALESCE((SELECT SUM(a.monto) FROM public.tb_pago_deuda_match_distribucion a
          WHERE a.id_pago_deuda = d.id), 0)
        + COALESCE((SELECT SUM(r.monto_deposito_cliente) FROM public.tb_operacion_proceso r
          WHERE r.id = ANY(v_depositos) AND r.id_operacion_match = d.id
            AND NOT EXISTS (SELECT 1 FROM public.tb_pago_deuda_match_distribucion a
              WHERE a.id_operacion_retorno = r.id)), 0)
      )) >= 1
  ) THEN
    v_bloqueo := 'El monto devuelto no coincide con los depositos enlazados.';
  ELSIF EXISTS (
    -- El enlace crea un unico ingreso. Si el movimiento es anterior al enlace,
    -- el enlace lo sobrescribio y borrarlo dejaria la caja con dinero de menos.
    SELECT 1 FROM public.tb_operacion_proceso r
    WHERE r.id = ANY(v_depositos)
      AND (
        (SELECT count(*) FROM public.tb_operacion_caja c WHERE c.id_operacion_proceso = r.id) <> 1
        OR NOT EXISTS (
          SELECT 1 FROM public.tb_operacion_caja c
          WHERE c.id_operacion_proceso = r.id
            AND c.tipo_origen = 'PAGO_DEUDA_DEVOLUCION'
            AND c.tipo_movimiento = 'INGRESO'
            AND c.fecha_registro >= r.fecha_pagado - interval '1 minute'
        )
      )
  ) THEN
    v_bloqueo := 'El ingreso de un deposito es anterior al enlace; no se puede reiniciar.';
  END IF;

  -- Compensaciones solo informa: no detiene la operativa.
  IF to_regclass('public.tb_compensacion_evento_referencia') IS NOT NULL THEN
    IF EXISTS (
      SELECT 1 FROM public.tb_compensacion_evento_referencia x
      WHERE x.id_operacion = ANY(v_raices || v_deudas || v_depositos)
    ) THEN
      v_avisos := v_avisos || to_jsonb('Hay registros de Compensaciones que usan esta operacion.'::text);
    END IF;
  END IF;

  RETURN jsonb_build_object(
    'puede_reiniciar', v_bloqueo IS NULL,
    'motivo_bloqueo', v_bloqueo,
    'avisos', v_avisos,
    'ids_deuda', to_jsonb(v_deudas),
    'ids_raiz', to_jsonb(v_raices),
    'ids_deposito', to_jsonb(v_depositos),
    'deudas', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'id', COALESCE(d.id_operacion_padre, d.id),
        'dni_cliente', d.dni_cliente,
        'nombre_cliente', d.nombre_cliente,
        'monto_solicitado', d.monto_deposito_cliente,
        'monto_devuelto', d.monto_devuelto,
        'estado', d.nombre_estado
      ) ORDER BY d.id), '[]'::jsonb)
      FROM public.tb_operacion_proceso d WHERE d.id = ANY(v_deudas)
    ),
    'depositos', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'id', r.id,
        'codigo_operacion', r.codigo_operacion_deposito_cliente,
        'monto', r.monto_deposito_cliente,
        'empresa', r.nombre_empresa_ingreso,
        'banco', r.nombre_banco_empresa_cuenta_ingreso,
        'retenido', COALESCE(r.flag_retenido, false),
        'comision_servicio', (calc.v ->> 'resultado_comision_servicio')::numeric,
        'monto_transferencia', (calc.v ->> 'monto_transferencia_cliente')::numeric
      ) ORDER BY r.id), '[]'::jsonb)
      FROM public.tb_operacion_proceso r
      CROSS JOIN LATERAL (SELECT public.f_get_tb_operacion_calculo_comision_servicio(
        r.monto_deposito_cliente, r.comision_servicio, r.monto_minimo_deposito_servicio,
        r.comision_minima_servicio, r.comision_monto_extra_servicio) AS v) calc
      WHERE r.id = ANY(v_depositos)
    ),
    'comisiones', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object(
        'monto', c.monto_ingreso, 'empresa', c.nombre_empresa, 'banco', c.nombre_banco
      ) ORDER BY c.id), '[]'::jsonb)
      FROM public.tb_operacion_caja c
      WHERE c.id_operacion_proceso = ANY(v_raices || v_deudas)
        AND c.tipo_origen = 'PAGO_DEUDA_COMISION'
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.f_get_tb_pago_deuda_reversion(p_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF public.f_private_pago_deuda_reversion_usuario() IS NULL THEN
    RETURN jsonb_build_object('puede_reiniciar', false,
      'motivo_bloqueo', 'Tu perfil no puede reiniciar devoluciones.');
  END IF;
  RETURN public.f_private_pago_deuda_reversion_analisis(p_id);
END;
$$;

CREATE OR REPLACE FUNCTION public.f_patch_tb_pago_deuda_reiniciar_devolucion(p_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
SET lock_timeout = '1500ms'
AS $$
DECLARE
  v_id_usuario bigint := public.f_private_pago_deuda_reversion_usuario();
  v_usuario character varying;
  v_plan jsonb;
  v_deudas bigint[];
  v_raices bigint[];
  v_depositos bigint[];
  v_pendiente record;
  v_procesado record;
  v_anterior jsonb;
  v_mov record;
  v_ruta character varying;
BEGIN
  IF v_id_usuario IS NULL THEN
    RETURN jsonb_build_object('error', 'Tu perfil no puede reiniciar devoluciones.');
  END IF;
  SELECT u.username INTO v_usuario FROM public.tb_usuario u WHERE u.id = v_id_usuario;

  v_plan := public.f_private_pago_deuda_reversion_analisis(p_id);
  IF NOT (v_plan ->> 'puede_reiniciar')::boolean THEN
    RETURN jsonb_build_object('error', v_plan ->> 'motivo_bloqueo');
  END IF;

  -- Reservar familias, depositos y cajas, y volver a validar ya bloqueados.
  PERFORM op.id FROM public.tb_operacion_proceso op
  WHERE op.id = ANY(ARRAY(SELECT jsonb_array_elements_text(v_plan -> 'ids_raiz')::bigint))
     OR op.id_operacion_padre = ANY(ARRAY(SELECT jsonb_array_elements_text(v_plan -> 'ids_raiz')::bigint))
     OR op.id = ANY(ARRAY(SELECT jsonb_array_elements_text(v_plan -> 'ids_deposito')::bigint))
  ORDER BY op.id FOR UPDATE;

  v_plan := public.f_private_pago_deuda_reversion_analisis(p_id);
  IF NOT (v_plan ->> 'puede_reiniciar')::boolean THEN
    RETURN jsonb_build_object('error', v_plan ->> 'motivo_bloqueo');
  END IF;
  v_deudas := ARRAY(SELECT jsonb_array_elements_text(v_plan -> 'ids_deuda')::bigint);
  v_raices := ARRAY(SELECT jsonb_array_elements_text(v_plan -> 'ids_raiz')::bigint);
  v_depositos := ARRAY(SELECT jsonb_array_elements_text(v_plan -> 'ids_deposito')::bigint);

  PERFORM public.f_lock_tb_cajas_operativas(ARRAY(
    SELECT DISTINCT c.id_caja FROM public.tb_operacion_caja c
    WHERE c.id_operacion_proceso = ANY(v_raices || v_deudas || v_depositos)
  ));

  SELECT id, nombre INTO v_pendiente FROM public.tb_estado WHERE UPPER(nombre) = 'PENDIENTE' LIMIT 1;
  SELECT id, nombre INTO v_procesado FROM public.tb_estado WHERE UPPER(nombre) = 'PROCESADO' LIMIT 1;

  v_anterior := jsonb_build_object(
    'operaciones', (SELECT COALESCE(jsonb_agg(to_jsonb(o)), '[]'::jsonb)
      FROM public.tb_operacion_proceso o WHERE o.id = ANY(v_raices || v_deudas || v_depositos)),
    'movimientos', (SELECT COALESCE(jsonb_agg(to_jsonb(c)), '[]'::jsonb)
      FROM public.tb_operacion_caja c WHERE c.id_operacion_proceso = ANY(v_raices || v_deudas || v_depositos)),
    'distribucion', (SELECT COALESCE(jsonb_agg(to_jsonb(a)), '[]'::jsonb)
      FROM public.tb_pago_deuda_match_distribucion a
      WHERE a.id_pago_deuda = ANY(v_deudas) OR a.id_operacion_retorno = ANY(v_depositos))
  );

  -- Paso 4 y paso 3: quitar de la caja la comision y los ingresos de devolucion.
  FOR v_mov IN
    SELECT * FROM public.tb_operacion_caja c
    WHERE (c.id_operacion_proceso = ANY(v_raices || v_deudas) AND c.tipo_origen = 'PAGO_DEUDA_COMISION')
       OR (c.id_operacion_proceso = ANY(v_depositos) AND c.tipo_origen = 'PAGO_DEUDA_DEVOLUCION')
    ORDER BY c.id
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
      p_id_usuario := v_id_usuario
    );
    UPDATE public.tb_operacion_caja SET id_operacion_caja_relacionada = NULL
    WHERE id_operacion_caja_relacionada = v_mov.id;
    DELETE FROM public.tb_operacion_caja WHERE id = v_mov.id;
  END LOOP;

  -- Si estaba finalizada, la salida vuelve a Procesado (no se elimina).
  UPDATE public.tb_operacion_caja
  SET id_estado = v_procesado.id, nombre_estado = v_procesado.nombre
  WHERE id_operacion_proceso = ANY(v_deudas)
    AND tipo_origen = 'PAGO_DEUDA' AND tipo_movimiento = 'SALIDA';

  -- Los depositos vuelven a Efectivizacion Pendiente.
  UPDATE public.tb_operacion_proceso r
  SET tipo_servicio = 'Efectivizacion',
      tipo_flujo_pago_deuda = NULL,
      id_operacion_match = NULL,
      id_estado = v_pendiente.id,
      nombre_estado = v_pendiente.nombre,
      fecha_pagado = NULL,
      resultado_comision_servicio = (calc.v ->> 'resultado_comision_servicio')::numeric,
      monto_transferencia_cliente = (calc.v ->> 'monto_transferencia_cliente')::numeric,
      id_usuario_gestor = v_id_usuario,
      nombre_usuario_gestor = v_usuario
  FROM (
    SELECT o.id, public.f_get_tb_operacion_calculo_comision_servicio(
      o.monto_deposito_cliente, o.comision_servicio, o.monto_minimo_deposito_servicio,
      o.comision_minima_servicio, o.comision_monto_extra_servicio) AS v
    FROM public.tb_operacion_proceso o WHERE o.id = ANY(v_depositos)
  ) calc
  WHERE r.id = calc.id;

  DELETE FROM public.tb_pago_deuda_match_distribucion
  WHERE id_pago_deuda = ANY(v_deudas) OR id_operacion_retorno = ANY(v_depositos);

  -- Las deudas quedan en el paso 2.
  UPDATE public.tb_operacion_proceso o
  SET monto_devuelto = 0,
      id_operacion_match = NULL,
      fecha_deposito_cliente = NULL,
      id_estado = v_procesado.id,
      nombre_estado = v_procesado.nombre,
      fecha_pagado = NULL,
      id_usuario_gestor = v_id_usuario,
      nombre_usuario_gestor = v_usuario
  WHERE o.id = ANY(v_deudas || v_raices);

  FOR v_ruta IN
    SELECT DISTINCT COALESCE(o.ruta_destino, o.ruta_origen)
    FROM public.tb_operacion_proceso o
    WHERE o.id = ANY(v_deudas || v_depositos)
      AND COALESCE(o.ruta_destino, o.ruta_origen) IS NOT NULL
  LOOP
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta, v_id_usuario);
  END LOOP;

  INSERT INTO public.tb_pago_deuda_reversion
    (id_usuario, nombre_usuario, ids_deuda, ids_deposito, estado_anterior)
  VALUES (v_id_usuario, v_usuario, v_raices, v_depositos, v_anterior);

  RETURN jsonb_build_object(
    'reiniciadas', cardinality(v_raices),
    'depositos', cardinality(v_depositos),
    'ids_raiz', to_jsonb(v_raices)
  );
END;
$$;

-- Solo el paso 4 -> paso 3: quita la comision para volver a elegir la cuenta.
-- La devolucion y sus depositos no cambian. La usa Atencion al Cliente.
CREATE OR REPLACE FUNCTION public.f_patch_tb_pago_deuda_eliminar_comision(p_id bigint)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
SET lock_timeout = '1500ms'
AS $$
DECLARE
  v_id_usuario bigint;
  v_usuario character varying;
  v_raiz bigint;
  v_familia bigint[];
  v_procesado record;
  v_anterior jsonb;
  v_mov record;
  v_ruta character varying;
BEGIN
  SELECT u.id, u.username INTO v_id_usuario, v_usuario
  FROM public.tb_usuario u
  JOIN public.tb_estado e ON e.id = u.id_estado
  LEFT JOIN public.tb_rol r ON r.id = u.id_rol
  WHERE auth.uid() IS NOT NULL
    AND UPPER(e.nombre) = 'ACTIVO'
    AND (
      u.auth_user_id = auth.uid()
      OR (u.auth_user_id IS NULL AND LOWER(u.email) = LOWER(auth.jwt() ->> 'email'))
    )
    AND (
      COALESCE(u.flag_super_admin, false)
      OR TRANSLATE(UPPER(BTRIM(COALESCE(r.nombre, ''))), 'ÁÓ', 'AO')
         IN ('ADMINISTRADOR', 'JEFE DE TIENDA', 'AREA DE PAGOS', 'ATENCION AL CLIENTE')
    )
  ORDER BY (u.auth_user_id = auth.uid()) DESC NULLS LAST
  LIMIT 1;

  IF v_id_usuario IS NULL THEN
    RETURN jsonb_build_object('error', 'Tu perfil no puede eliminar comisiones.');
  END IF;

  SELECT COALESCE(op.id_operacion_padre, op.id) INTO v_raiz
  FROM public.tb_operacion_proceso op WHERE op.id = p_id;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_operacion_proceso o
    WHERE o.id_operacion_padre = v_raiz
      AND UPPER(COALESCE(o.tipo_flujo_pago_deuda, '')) = 'BANCO'
  ) THEN
    RETURN jsonb_build_object('error', 'No se encontro la solicitud de Pago Deuda.');
  END IF;

  PERFORM public.f_lock_tb_pago_deuda_familia(v_raiz);
  v_familia := ARRAY(
    SELECT o.id FROM public.tb_operacion_proceso o
    WHERE o.id = v_raiz
      OR (o.id_operacion_padre = v_raiz AND UPPER(COALESCE(o.tipo_flujo_pago_deuda, '')) = 'BANCO')
    ORDER BY o.id
  );
  PERFORM o.id FROM public.tb_operacion_proceso o
  WHERE o.id = ANY(v_familia) ORDER BY o.id FOR UPDATE;

  IF public.f_get_tb_pago_deuda_tiene_cierre(v_raiz) OR EXISTS (
    SELECT 1 FROM public.tb_operacion_proceso o
    WHERE o.id = ANY(v_familia)
      AND (o.id_caja_cierre IS NOT NULL OR o.id_caja_cierre_ingreso IS NOT NULL
        OR o.id_caja_cierre_salida IS NOT NULL)
  ) OR EXISTS (
    SELECT 1 FROM public.tb_operacion_caja c
    WHERE c.id_operacion_proceso = ANY(v_familia) AND c.id_caja_cierre IS NOT NULL
  ) THEN
    RETURN jsonb_build_object('error', 'Ya pertenece a un cierre de caja.');
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM public.tb_operacion_caja c
    WHERE c.id_operacion_proceso = ANY(v_familia) AND c.tipo_origen = 'PAGO_DEUDA_COMISION'
  ) AND NOT EXISTS (
    SELECT 1 FROM public.tb_operacion_proceso o
    WHERE o.id = ANY(v_familia) AND UPPER(BTRIM(COALESCE(o.nombre_estado, ''))) = 'PAGADO'
  ) THEN
    RETURN jsonb_build_object('error', 'La solicitud no tiene comision que eliminar.');
  END IF;

  PERFORM public.f_lock_tb_cajas_operativas(ARRAY(
    SELECT DISTINCT c.id_caja FROM public.tb_operacion_caja c
    WHERE c.id_operacion_proceso = ANY(v_familia)
  ));

  SELECT id, nombre INTO v_procesado FROM public.tb_estado WHERE UPPER(nombre) = 'PROCESADO' LIMIT 1;

  v_anterior := jsonb_build_object(
    'accion', 'ELIMINAR_COMISION',
    'operaciones', (SELECT COALESCE(jsonb_agg(to_jsonb(o)), '[]'::jsonb)
      FROM public.tb_operacion_proceso o WHERE o.id = ANY(v_familia)),
    'movimientos', (SELECT COALESCE(jsonb_agg(to_jsonb(c)), '[]'::jsonb)
      FROM public.tb_operacion_caja c WHERE c.id_operacion_proceso = ANY(v_familia))
  );

  FOR v_mov IN
    SELECT * FROM public.tb_operacion_caja c
    WHERE c.id_operacion_proceso = ANY(v_familia) AND c.tipo_origen = 'PAGO_DEUDA_COMISION'
    ORDER BY c.id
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
      p_id_usuario := v_id_usuario
    );
    UPDATE public.tb_operacion_caja SET id_operacion_caja_relacionada = NULL
    WHERE id_operacion_caja_relacionada = v_mov.id;
    DELETE FROM public.tb_operacion_caja WHERE id = v_mov.id;
  END LOOP;

  -- Si se finalizo desde el boton de estado, todo vuelve a Procesado.
  UPDATE public.tb_operacion_caja
  SET id_estado = v_procesado.id, nombre_estado = v_procesado.nombre
  WHERE id_operacion_proceso = ANY(v_familia)
    AND tipo_origen = 'PAGO_DEUDA' AND tipo_movimiento = 'SALIDA';

  UPDATE public.tb_operacion_proceso o
  SET id_estado = v_procesado.id,
      nombre_estado = v_procesado.nombre,
      fecha_pagado = NULL,
      id_usuario_gestor = v_id_usuario,
      nombre_usuario_gestor = v_usuario
  WHERE o.id = ANY(v_familia);

  FOR v_ruta IN
    SELECT DISTINCT COALESCE(o.ruta_destino, o.ruta_origen)
    FROM public.tb_operacion_proceso o
    WHERE o.id = ANY(v_familia) AND o.id <> v_raiz
      AND COALESCE(o.ruta_destino, o.ruta_origen) IS NOT NULL
  LOOP
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta, v_id_usuario);
  END LOOP;

  INSERT INTO public.tb_pago_deuda_reversion
    (id_usuario, nombre_usuario, ids_deuda, ids_deposito, estado_anterior)
  VALUES (v_id_usuario, v_usuario, ARRAY[v_raiz], '{}', v_anterior);

  RETURN jsonb_build_object('id', v_raiz);
END;
$$;

REVOKE ALL ON FUNCTION public.f_private_pago_deuda_reversion_usuario() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.f_private_pago_deuda_reversion_analisis(bigint) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.f_get_tb_pago_deuda_reversion(bigint) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.f_patch_tb_pago_deuda_reiniciar_devolucion(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_get_tb_pago_deuda_reversion(bigint) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.f_patch_tb_pago_deuda_reiniciar_devolucion(bigint) TO authenticated, service_role;

REVOKE ALL ON FUNCTION public.f_patch_tb_pago_deuda_eliminar_comision(bigint) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.f_patch_tb_pago_deuda_eliminar_comision(bigint) TO authenticated, service_role;


-- Consulta generadora de DROP FUNCTION (solo funciones de este archivo):
-- SELECT 'DROP FUNCTION IF EXISTS ' || oid::regprocedure || ';'
-- FROM pg_proc
-- WHERE proname IN ('f_private_pago_deuda_reversion_usuario',
--   'f_private_pago_deuda_reversion_analisis', 'f_get_tb_pago_deuda_reversion',
--   'f_patch_tb_pago_deuda_reiniciar_devolucion', 'f_patch_tb_pago_deuda_eliminar_comision');

NOTIFY pgrst, 'reload schema';
COMMIT;
