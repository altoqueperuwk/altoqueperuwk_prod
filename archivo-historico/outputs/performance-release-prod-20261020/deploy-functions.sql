CREATE OR REPLACE VIEW public.v_ruta_operacion_metadata AS
SELECT id, ruta, id_estado, id_usuario, fecha_registro FROM public.tb_ruta_operacion_kpi;
REVOKE ALL ON public.v_ruta_operacion_metadata FROM PUBLIC, anon, authenticated;
CREATE OR REPLACE FUNCTION public.f_sync_tb_caja_operativa_despues_movimiento(
  p_id_caja bigint,
  p_id_usuario bigint DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_caja public.tb_caja_operativa%ROWTYPE;
  v_ruta character varying;
BEGIN
  SELECT c.* INTO v_caja FROM public.tb_caja_operativa c
  WHERE c.id = p_id_caja FOR UPDATE OF c NOWAIT;
  IF NOT FOUND THEN RAISE EXCEPTION 'La caja no existe.'; END IF;

  FOR v_ruta IN
    SELECT rc.ruta FROM public.tb_ruta_operacion_caja rc
    WHERE rc.id_empresa = v_caja.id_empresa
      AND rc.id_empresa_cuenta_bancaria = v_caja.id_empresa_cuenta_bancaria
      AND rc.id_estado = 1 ORDER BY rc.ruta
  LOOP
    IF v_ruta IN ('bcp', 'interbank', 'scotiabank', 'bbva', 'banbif') THEN
      UPDATE public.tb_caja_operativa c
      SET ingresos_retenido = COALESCE((
        SELECT SUM(op.monto_deposito_cliente)
        FROM public.tb_operacion_proceso op
        WHERE op.flag_retenido = true
          AND COALESCE(op.flag_fuera_horario, false) = false
          AND op.id_empresa_ingreso = c.id_empresa
          AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
          AND COALESCE(op.ruta_destino, op.ruta_origen) = v_ruta
          AND op.id_caja_cierre IS NULL
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
          AND NOT EXISTS (
            SELECT 1 FROM public.tb_operacion_caja oc
            WHERE oc.id_operacion_proceso = op.id
              AND oc.id_caja_cierre IS NOT NULL
              AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
          )
          AND NOT EXISTS (
            SELECT 1 FROM public.tb_ruta_operacion_caja rc
            WHERE rc.ruta = v_ruta AND rc.id_estado = 1
              AND rc.id_empresa = c.id_empresa
              AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
              AND op.fecha_registro < c.fecha_apertura
          )
      ), 0)
      WHERE c.id = p_id_caja AND c.id_estado = 1;
    ELSE
      PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(v_ruta, p_id_usuario);
    END IF;
  END LOOP;
END;
$$;
REVOKE ALL ON FUNCTION public.f_sync_tb_caja_operativa_despues_movimiento(bigint,bigint) FROM PUBLIC, anon, authenticated;
CREATE OR REPLACE FUNCTION public.f_apply_tb_operacion_caja_delta(p_id_caja bigint, p_tipo_movimiento character varying, p_nombre_estado character varying DEFAULT NULL::character varying, p_monto_ingreso numeric DEFAULT 0, p_monto_gasto numeric DEFAULT 0, p_monto_ganancia numeric DEFAULT 0, p_monto_salida numeric DEFAULT 0, p_flag_contabiliza_operacion boolean DEFAULT true, p_factor integer DEFAULT 1, p_id_usuario bigint DEFAULT NULL::bigint)
 RETURNS numeric
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_caja record;
  v_tipo_movimiento character varying;
  v_nombre_estado character varying;
  v_saldo_delta numeric := 0;
  v_delta_ingresos numeric := 0;
  v_delta_ingresos_retenido numeric := 0;
  v_delta_total_recaudado numeric := 0;
  v_delta_gastos numeric := 0;
  v_delta_ganancia numeric := 0;
  v_delta_ganancia_retenido numeric := 0;
  v_delta_salida numeric := 0;
  v_delta_operaciones integer := 0;
  v_saldo_nuevo numeric;
  v_factor integer;
BEGIN
  SELECT c.id, c.saldo_actual, c.id_empresa, c.id_empresa_cuenta_bancaria
  INTO v_caja
  FROM public.tb_caja_operativa c
  WHERE c.id = p_id_caja
  LIMIT 1
  FOR UPDATE OF c NOWAIT;

  IF v_caja.id IS NULL THEN
    RAISE EXCEPTION 'La caja no existe.';
  END IF;

  v_tipo_movimiento := UPPER(COALESCE(p_tipo_movimiento, ''));
  v_nombre_estado := UPPER(COALESCE(p_nombre_estado, ''));

  IF v_tipo_movimiento = 'INGRESO' THEN
    IF v_nombre_estado = 'RETENIDO' THEN
      v_saldo_delta := 0;
      v_delta_ingresos_retenido := COALESCE(p_monto_ingreso, 0);
      v_delta_ganancia_retenido := COALESCE(p_monto_ganancia, 0);
    ELSE
      v_saldo_delta := COALESCE(p_monto_ingreso, 0);
      v_delta_ingresos := COALESCE(p_monto_ingreso, 0);
      v_delta_total_recaudado := COALESCE(p_monto_ingreso, 0);
      v_delta_ganancia := COALESCE(p_monto_ganancia, 0);
    END IF;
    v_delta_gastos := COALESCE(p_monto_gasto, 0);
  ELSIF v_tipo_movimiento = 'SALIDA' THEN
    v_saldo_delta := -COALESCE(p_monto_salida, 0);
    v_delta_gastos := COALESCE(p_monto_gasto, 0);
    v_delta_salida := COALESCE(p_monto_salida, 0);
  ELSE
    RAISE EXCEPTION 'tipo_movimiento debe ser INGRESO o SALIDA.';
  END IF;

  IF COALESCE(p_flag_contabiliza_operacion, true) THEN
    v_delta_operaciones := 1;
  END IF;

  v_factor := COALESCE(p_factor, 1);
  v_saldo_nuevo := COALESCE(v_caja.saldo_actual, 0) + (v_factor * v_saldo_delta);

  UPDATE public.tb_caja_operativa
  SET saldo_actual = v_saldo_nuevo,
      saldo_total = v_saldo_nuevo,
      total_recaudado = GREATEST(COALESCE(total_recaudado, 0) + (v_factor * v_delta_total_recaudado), 0),
      ingresos = GREATEST(COALESCE(ingresos, 0) + (v_factor * v_delta_ingresos), 0),
      ingresos_retenido = GREATEST(COALESCE(ingresos_retenido, 0) + (v_factor * v_delta_ingresos_retenido), 0),
      gastos = GREATEST(COALESCE(gastos, 0) + (v_factor * v_delta_gastos), 0),
      ganancia = GREATEST(COALESCE(ganancia, 0) + (v_factor * v_delta_ganancia), 0),
      ganancia_retenido = GREATEST(COALESCE(ganancia_retenido, 0) + (v_factor * v_delta_ganancia_retenido), 0),
      salida = GREATEST(COALESCE(salida, 0) + (v_factor * v_delta_salida), 0),
      operaciones = GREATEST(COALESCE(operaciones, 0) + (v_factor * v_delta_operaciones), 0),
      id_usuario = COALESCE(p_id_usuario, id_usuario)
  WHERE id = p_id_caja;

  -- Los lotes de pago sincronizan el KPI una sola vez al finalizar.
  IF current_setting('app.defer_kpi_sync', true) IS DISTINCT FROM 'on' THEN
    PERFORM public.f_sync_tb_caja_operativa_despues_movimiento(v_caja.id, p_id_usuario);
  END IF;

  RETURN v_saldo_nuevo;
END;
$function$

CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_bandeja_unificada(p_tab character varying, p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_filtro_estado character varying DEFAULT NULL::character varying, p_codigo_operacion character varying DEFAULT NULL::character varying, p_dni_cliente character varying DEFAULT NULL::character varying, p_fecha_deposito_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_deposito_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH args AS (
    SELECT
      LOWER(BTRIM(COALESCE(p_ruta, ''))) AS ruta,
      UPPER(BTRIM(COALESCE(p_filtro_estado, 'TODOS'))) AS filtro_estado,
      (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL) AS historico
  )
  -- Ordenar filas antes de expandirlas a JSON evita ordenar el payload JSON completo.
  SELECT to_jsonb(ordered_op)
  FROM (
  SELECT op.*
  FROM public.tb_operacion_proceso op
  CROSS JOIN args a
  WHERE
    (
      (
        NOT a.historico
        AND COALESCE(op.id_estado, 0) <> 10
        AND op.id_caja_cierre IS NULL
      )
      OR (
        a.historico
        AND (
          EXISTS (
            SELECT 1
            FROM public.tb_caja_operativa_cierre ch
            WHERE ch.id = COALESCE(op.id_caja_cierre_salida, op.id_caja_cierre)
              AND (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
          )
        )
        AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN (
          'PENDIENTE', 'RECHAZADO', 'SOLICITADO', 'PROCESADO'
        )
      )
    )
    AND (
      p_codigo_operacion IS NULL
      OR COALESCE(op.codigo_operacion_deposito_cliente, '') ILIKE '%' || p_codigo_operacion || '%'
    )
    AND (
      p_dni_cliente IS NULL
      OR COALESCE(op.dni_cliente, '') ILIKE '%' || p_dni_cliente || '%'
    )
    AND (p_fecha_deposito_desde IS NULL OR op.fecha_deposito_cliente >= p_fecha_deposito_desde)
    AND (p_fecha_deposito_hasta IS NULL OR op.fecha_deposito_cliente <= p_fecha_deposito_hasta)
    AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
    AND (
      a.filtro_estado = 'TODOS'
      OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = a.filtro_estado
    )
    AND (
      (
        UPPER(COALESCE(op.tipo_servicio, '')) = 'EFECTIVIZACION'
        AND COALESCE(op.flag_derivado, false) = false
        AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
        AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )
      OR (
        COALESCE(op.flag_derivado, false) = true
        AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
        AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )
      OR (
        COALESCE(op.flag_derivado, false) = true
        AND LOWER(COALESCE(op.ruta_origen, '')) = a.ruta
        AND (p_id_empresa IS NULL OR COALESCE(op.id_empresa_salida_origen, op.id_empresa_salida) = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR COALESCE(op.id_empresa_cuenta_salida_origen, op.id_empresa_cuenta_salida) = p_id_empresa_cuenta_bancaria)
      )
      OR (
        LOWER(COALESCE(op.ruta_origen, '')) = 'pos'
        AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
        AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )
    )
  ORDER BY
    COALESCE(op.fecha_deposito_cliente, op.fecha_registro) ASC,
    op.fecha_registro ASC,
    op.id ASC
  OFFSET 0
  ) ordered_op;
$function$

CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_retencion_bandeja_badges(p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS TABLE(tab character varying, cantidad integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET statement_timeout TO '10min'
AS $function$
  WITH args AS (
    SELECT LOWER(BTRIM(COALESCE(p_ruta, ''))) AS ruta
  ),
  base AS (
    SELECT op.tipo_servicio, op.flag_derivado, op.id_estado,
      op.id_empresa_salida, op.id_empresa_cuenta_salida, op.nombre_estado,
      op.ruta_origen, op.id_empresa_ingreso, op.id_empresa_cuenta_ingreso,
      op.flag_retenido, op.flag_fuera_horario, op.id_caja_cierre, op.fecha_caja_cierre
    FROM public.tb_operacion_proceso op
    CROSS JOIN args a
    WHERE a.ruta IN ('bcp', 'scotiabank', 'banbif', 'safetypay')
      AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
      AND op.id_estado <> 10
      AND (
        UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) <> 'EFECTIVIZACION'
        OR op.id_estado IN (3, 4)
      )
      AND (
        (p_fecha_caja_cierre_desde IS NULL AND p_fecha_caja_cierre_hasta IS NULL)
        OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN (
          'PENDIENTE', 'RECHAZADO', 'SOLICITADO', 'PROCESADO'
        )
      )
      AND (
        p_fecha_caja_cierre_desde IS NOT NULL
        OR p_fecha_caja_cierre_hasta IS NOT NULL
            OR COALESCE(op.flag_retenido, false) = true
        OR (
          COALESCE(op.flag_retenido, false) = false
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN ('PAGADO', 'ELIMINADO')
        )
      )
      AND (
        (
          p_fecha_caja_cierre_desde IS NULL
          AND p_fecha_caja_cierre_hasta IS NULL
          AND op.id_caja_cierre IS NULL
        )
        OR (
          (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND (
            (
              op.id_caja_cierre IS NOT NULL
              AND (p_fecha_caja_cierre_desde IS NULL OR op.fecha_caja_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR op.fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
            )
            OR (
              COALESCE(op.flag_retenido, false) = true
              AND COALESCE(op.flag_fuera_horario, false) = false
              AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
              AND EXISTS (
                SELECT 1
                FROM public.tb_caja_operativa_cierre ch
                JOIN public.tb_ruta_operacion_caja rc
                  ON rc.id_empresa = ch.id_empresa
                 AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
                 AND LOWER(BTRIM(COALESCE(rc.ruta, ''))) = a.ruta
                WHERE (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
                  AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
                  AND (
                    (
                      ch.id_empresa = op.id_empresa_salida
                      AND ch.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_salida
                    )
                    OR (
                      ch.id_empresa = op.id_empresa_ingreso
                      AND ch.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
                    )
                  )
                  AND (
                    ch.fecha_apertura IS NULL
                    OR COALESCE(op.fecha_pagado, op.fecha_registro) >= ch.fecha_apertura
                  )
                  AND COALESCE(op.fecha_pagado, op.fecha_registro) <= ch.fecha_cierre
              )
            )
          )
        )
      )
  ),
  conteos AS (
    SELECT
      COUNT(*) FILTER (
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'EFECTIVIZACION'
          AND COALESCE(flag_derivado, false) = false
          AND id_estado = 3
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS efectivizacion,
      COUNT(*) FILTER (
        WHERE UPPER(COALESCE(tipo_servicio, '')) = 'PAGO DEUDA'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS pago_deuda,
      COUNT(*) FILTER (
        WHERE COALESCE(flag_derivado, false) = true
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (p_id_empresa IS NULL OR id_empresa_salida = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS derivados,
      COUNT(*) FILTER (
        WHERE LOWER(COALESCE(ruta_origen, '')) = 'pos'
          AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
          AND (p_id_empresa IS NULL OR COALESCE(id_empresa_salida, id_empresa_ingreso) = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      )::integer AS pos,
      COUNT(*) FILTER (
        WHERE COALESCE(flag_retenido, false) = true
          AND COALESCE(flag_fuera_horario, false) = false
          AND (
            (
              p_fecha_caja_cierre_desde IS NULL
              AND p_fecha_caja_cierre_hasta IS NULL
              AND id_caja_cierre IS NULL
            )
            OR (
              (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
              AND id_caja_cierre IS NOT NULL
              AND (p_fecha_caja_cierre_desde IS NULL OR fecha_caja_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
            )
          )
          AND (p_id_empresa IS NULL OR id_empresa_ingreso = p_id_empresa)
          AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
      )::integer AS retenidos
    FROM base
  )
  SELECT 'Efectivizacion'::character varying, efectivizacion FROM conteos
  UNION ALL
  SELECT 'Pago Deuda'::character varying, pago_deuda FROM conteos
  UNION ALL
  SELECT 'Derivados'::character varying, derivados FROM conteos
  UNION ALL
  SELECT 'POS'::character varying, pos FROM conteos
  UNION ALL
  SELECT 'Retenidos'::character varying, retenidos FROM conteos;
$function$

CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_retencion_empresa_badges(p_ruta character varying, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS TABLE(tab character varying, id_empresa bigint, cantidad integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH args AS (
    SELECT LOWER(BTRIM(COALESCE(p_ruta, ''))) AS ruta
  ),
  base AS (
    -- Esta CTE se reutiliza: no materializar columnas ajenas a los conteos.
    SELECT op.tipo_servicio, op.flag_derivado, op.nombre_estado,
      op.id_empresa_salida, op.id_empresa_cuenta_salida, op.ruta_origen,
      op.id_empresa_ingreso, op.id_empresa_cuenta_ingreso, op.flag_retenido,
      op.flag_fuera_horario, op.id_caja_cierre, op.fecha_caja_cierre
    FROM public.tb_operacion_proceso op
    CROSS JOIN args a
    WHERE a.ruta IN ('bcp', 'scotiabank', 'banbif', 'safetypay')
      AND LOWER(COALESCE(op.ruta_destino, '')) = a.ruta
      AND COALESCE(op.id_estado, 0) <> 10
      AND (
        (p_fecha_caja_cierre_desde IS NULL AND p_fecha_caja_cierre_hasta IS NULL)
        OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN (
          'PENDIENTE', 'RECHAZADO', 'SOLICITADO', 'PROCESADO'
        )
      )
      AND (
        p_fecha_caja_cierre_desde IS NOT NULL
        OR p_fecha_caja_cierre_hasta IS NOT NULL
        OR COALESCE(op.flag_retenido, false) = true
        OR (
          COALESCE(op.flag_retenido, false) = false
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN ('PAGADO', 'ELIMINADO')
        )
      )
      AND (
        (
          p_fecha_caja_cierre_desde IS NULL
          AND p_fecha_caja_cierre_hasta IS NULL
          AND op.id_caja_cierre IS NULL
        )
        OR (
          (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND (
            (
              op.id_caja_cierre IS NOT NULL
              AND (p_fecha_caja_cierre_desde IS NULL OR op.fecha_caja_cierre >= p_fecha_caja_cierre_desde)
              AND (p_fecha_caja_cierre_hasta IS NULL OR op.fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
            )
            OR (
              COALESCE(op.flag_retenido, false) = true
              AND COALESCE(op.flag_fuera_horario, false) = false
              AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
              AND EXISTS (
                SELECT 1
                FROM public.tb_caja_operativa_cierre ch
                JOIN public.tb_ruta_operacion_caja rc
                  ON rc.id_empresa = ch.id_empresa
                 AND rc.id_empresa_cuenta_bancaria = ch.id_empresa_cuenta_bancaria
                 AND LOWER(BTRIM(COALESCE(rc.ruta, ''))) = a.ruta
                WHERE (p_fecha_caja_cierre_desde IS NULL OR ch.fecha_cierre >= p_fecha_caja_cierre_desde)
                  AND (p_fecha_caja_cierre_hasta IS NULL OR ch.fecha_cierre <= p_fecha_caja_cierre_hasta)
                  AND (
                    (
                      ch.id_empresa = op.id_empresa_salida
                      AND ch.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_salida
                    )
                    OR (
                      ch.id_empresa = op.id_empresa_ingreso
                      AND ch.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
                    )
                  )
                  AND (
                    ch.fecha_apertura IS NULL
                    OR COALESCE(op.fecha_pagado, op.fecha_registro) >= ch.fecha_apertura
                  )
                  AND COALESCE(op.fecha_pagado, op.fecha_registro) <= ch.fecha_cierre
              )
            )
          )
        )
      )
  ),
  pago_deuda_rows AS (
    SELECT
      'Pago Deuda'::character varying AS tab,
      NULLIF(pago.row_data ->> 'id_empresa_salida', '')::bigint AS id_empresa
    FROM public.f_get_tb_pago_deuda_bandeja(
      p_ruta := LOWER(BTRIM(COALESCE(p_ruta, ''))),
      p_id_empresa_cuenta_salida := p_id_empresa_cuenta_bancaria,
      p_fecha_caja_cierre_desde := p_fecha_caja_cierre_desde,
      p_fecha_caja_cierre_hasta := p_fecha_caja_cierre_hasta
    ) AS pago(row_data)
    WHERE COALESCE(NULLIF(pago.row_data ->> 'id_estado', '')::bigint, 0) <> 10
      AND UPPER(BTRIM(COALESCE(pago.row_data ->> 'nombre_estado', ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND COALESCE((pago.row_data ->> 'flag_retenido')::boolean, false) = false
      AND NULLIF(pago.row_data ->> 'id_empresa_salida', '') IS NOT NULL
  ),
  empresa_rows AS (
    SELECT 'Efectivizacion'::character varying AS tab, id_empresa_salida AS id_empresa
    FROM base
    WHERE UPPER(COALESCE(tipo_servicio, '')) = 'EFECTIVIZACION'
      AND COALESCE(flag_derivado, false) = false
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO', 'RECHAZADO')
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      AND id_empresa_salida IS NOT NULL

    UNION ALL
    SELECT tab, id_empresa
    FROM pago_deuda_rows

    UNION ALL
    SELECT 'Derivados'::character varying AS tab, id_empresa_salida AS id_empresa
    FROM base
    WHERE COALESCE(flag_derivado, false) = true
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      AND id_empresa_salida IS NOT NULL

    UNION ALL
    SELECT 'POS'::character varying AS tab, COALESCE(id_empresa_salida, id_empresa_ingreso) AS id_empresa
    FROM base
    WHERE LOWER(COALESCE(ruta_origen, '')) = 'pos'
      AND UPPER(BTRIM(COALESCE(nombre_estado, ''))) IN ('PENDIENTE', 'SOLICITADO')
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
      AND COALESCE(id_empresa_salida, id_empresa_ingreso) IS NOT NULL

    UNION ALL
    SELECT 'Retenidos'::character varying AS tab, id_empresa_ingreso AS id_empresa
    FROM base
    WHERE COALESCE(flag_retenido, false) = true
      AND COALESCE(flag_fuera_horario, false) = false
      AND (
        (
          p_fecha_caja_cierre_desde IS NULL
          AND p_fecha_caja_cierre_hasta IS NULL
          AND id_caja_cierre IS NULL
        )
        OR (
          (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
          AND id_caja_cierre IS NOT NULL
          AND (p_fecha_caja_cierre_desde IS NULL OR fecha_caja_cierre >= p_fecha_caja_cierre_desde)
          AND (p_fecha_caja_cierre_hasta IS NULL OR fecha_caja_cierre <= p_fecha_caja_cierre_hasta)
        )
      )
      AND (p_id_empresa_cuenta_bancaria IS NULL OR id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
      AND id_empresa_ingreso IS NOT NULL
  )
  SELECT empresa_rows.tab, empresa_rows.id_empresa, COUNT(*)::integer AS cantidad
  FROM empresa_rows
  GROUP BY empresa_rows.tab, empresa_rows.id_empresa
  HAVING COUNT(*) > 0
  ORDER BY empresa_rows.tab, empresa_rows.id_empresa;
$function$

CREATE OR REPLACE FUNCTION public.f_get_tb_ruta_operacion_gastos_salida_v2(p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_id_caja bigint DEFAULT NULL::bigint, p_id_caja_cierre bigint DEFAULT NULL::bigint)
 RETURNS numeric
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  -- Una sola lectura del contexto de cajas, no una por operación candidata.
  WITH caja AS MATERIALIZED (
    SELECT
      c.id,
      c.fecha_apertura
    FROM public.tb_caja_operativa c
    JOIN public.tb_ruta_operacion_caja rc
      ON rc.id_empresa = c.id_empresa
     AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
     AND rc.id_estado = 1
    WHERE LOWER(BTRIM(rc.ruta)) = LOWER(BTRIM(p_ruta))
      AND (p_id_caja IS NULL OR c.id = p_id_caja)
      AND (p_id_empresa IS NULL OR c.id_empresa = p_id_empresa)
      AND (
        p_id_empresa_cuenta_bancaria IS NULL
        OR c.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria
      )
  )
  SELECT COALESCE(SUM(COALESCE(op.resultado_comision_banco_salida, 0)), 0)
  FROM public.tb_operacion_proceso op
  -- Efectivizacion: 3 Pendiente / 4 Pagado; no altera estados de Pago Deuda.
  WHERE op.id_estado <> 10
    AND (
      UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) <> 'EFECTIVIZACION'
      OR op.id_estado IN (3, 4)
    )
    AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
    AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN (
      'DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO'
    )
    AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
    AND (
      p_id_empresa_cuenta_bancaria IS NULL
      OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria
    )
    AND (
      (
        p_id_caja_cierre IS NULL
        AND op.id_caja_cierre IS NULL
        AND op.id_caja_cierre_salida IS NULL
        AND EXISTS (
          SELECT 1
          FROM caja c
          WHERE c.id = COALESCE(p_id_caja, c.id)
            AND (
              (
                op.id_estado = 4
                AND op.fecha_pagado IS NOT NULL
                AND op.fecha_pagado >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
              )
              OR (
                UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
                AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PROCESADO'
                AND EXISTS (
                  SELECT 1
                  FROM public.tb_operacion_caja oc
                  WHERE oc.id_operacion_proceso = op.id
                    AND oc.id_caja = c.id
                    AND oc.id_caja_cierre IS NULL
                    AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA'
                )
              )
            )
        )
      )
      OR (
        p_id_caja_cierre IS NOT NULL
        AND (
          op.id_caja_cierre_salida = p_id_caja_cierre
          OR (
            op.id_caja_cierre_salida IS NULL
            AND op.id_caja_cierre = p_id_caja_cierre
          )
        )
        AND (
          op.id_estado = 4
          OR (
            UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
            AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PROCESADO'
          )
        )
      )
    );
$function$

CREATE OR REPLACE FUNCTION public.f_get_tb_ruta_operacion_kpi(p_id bigint DEFAULT NULL::bigint, p_ruta character varying DEFAULT NULL::character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS TABLE(id bigint, ruta character varying, caja_inicial numeric, caja_actual numeric, total_recaudado numeric, ingresos numeric, salidas numeric, gastos_operacionales numeric, ganancias numeric, ingresos_retenidos numeric, fuera_horario numeric, pendiente_depositar numeric, total_efectivizacion integer, total_pago_deuda integer, id_estado bigint, nombre_estado character varying, id_usuario bigint, nombre_usuario character varying, fecha_registro timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
BEGIN
  -- Compatibilidad: los lectores antiguos de bancos no consumen el cache
  -- comercial, que ya no se recalcula en cada movimiento.
  IF p_ruta IN ('bcp', 'interbank', 'scotiabank', 'bbva', 'banbif')
     AND (p_id_estado IS NULL OR p_id_estado = 1)
     AND EXISTS (SELECT 1 FROM public.v_ruta_operacion_metadata m WHERE m.ruta = p_ruta AND m.id_estado = 1) THEN
    RETURN QUERY
    SELECT v.id, v.ruta, v.caja_inicial, v.caja_actual, v.total_recaudado,
      v.ingresos, v.salidas, v.gastos_operacionales, v.ganancias,
      v.ingresos_retenidos, v.fuera_horario, v.pendiente_depositar,
      v.total_efectivizacion, v.total_pago_deuda, v.id_estado,
      v.nombre_estado, v.id_usuario, v.nombre_usuario, v.fecha_registro
    FROM public.f_get_tb_ruta_operacion_kpi_operaciones_v2(
      p_ruta, p_id_empresa, p_id_empresa_cuenta_bancaria
    ) v
    WHERE (p_id IS NULL OR v.id = p_id)
      AND (p_id_estado IS NULL OR v.id_estado = p_id_estado);
    RETURN;
  ELSIF p_ruta IS NULL THEN
    RETURN QUERY
    SELECT v.*
    FROM public.v_ruta_operacion_metadata m
    CROSS JOIN LATERAL public.f_get_tb_ruta_operacion_kpi(
      p_id := m.id, p_ruta := m.ruta, p_id_empresa := p_id_empresa,
      p_id_empresa_cuenta_bancaria := p_id_empresa_cuenta_bancaria,
      p_id_estado := p_id_estado
    ) v
    WHERE (p_id IS NULL OR m.id = p_id)
    ORDER BY v.ruta, v.id;
    RETURN;
  END IF;

  IF p_id_empresa IS NOT NULL OR p_id_empresa_cuenta_bancaria IS NOT NULL THEN
    RETURN QUERY
    WITH base AS (
      SELECT
        k.id,
        k.ruta,
        k.id_estado,
        est.nombre AS nombre_estado,
        k.id_usuario,
        u.nombre AS nombre_usuario,
        k.fecha_registro
      FROM public.tb_ruta_operacion_kpi k
      JOIN public.tb_estado est ON est.id = k.id_estado
      LEFT JOIN public.tb_usuario u ON u.id = k.id_usuario
      WHERE (p_id IS NULL OR k.id = p_id)
        AND (p_ruta IS NULL OR k.ruta = p_ruta)
        AND (p_id_estado IS NULL OR k.id_estado = p_id_estado)
    ),
    operaciones_arrastre AS (
      SELECT DISTINCT oc.id_operacion_proceso
      FROM public.tb_operacion_caja oc
      WHERE oc.id_operacion_proceso IS NOT NULL
        AND oc.id_caja_cierre IS NOT NULL
        AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'

      UNION

      SELECT op.id
      FROM public.tb_operacion_proceso op
      WHERE op.id_caja_cierre IS NULL
        AND op.id_caja_cierre_ingreso IS NULL
        AND op.id_caja_cierre_salida IS NULL
        AND EXISTS (
          SELECT 1
          FROM public.tb_caja_operativa c
          JOIN public.tb_ruta_operacion_caja rc
            ON rc.id_empresa = c.id_empresa
           AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
           AND rc.id_estado = 1
          WHERE c.id_estado = 1
            AND rc.ruta = COALESCE(op.ruta_destino, op.ruta_origen)
            AND op.fecha_registro < c.fecha_apertura
            AND (
              (
                op.id_empresa_ingreso = c.id_empresa
                AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
              )
              OR (
                op.id_empresa_salida = c.id_empresa
                AND op.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria
              )
            )
        )
    ),
     fuera_horario_financieros AS (
       SELECT
         COALESCE(op.ruta_destino, op.ruta_origen) AS ruta,
         op.id_empresa_ingreso,
         op.id_empresa_cuenta_ingreso,
         COALESCE(SUM(
           GREATEST(
             COALESCE(op.resultado_comision_banco_ingreso, 0)
             + COALESCE(op.resultado_comision_banco_salida, 0)
             - COALESCE(mov.gastos, 0),
             0
           )
         ), 0) AS gastos_operacionales,
         COALESCE(SUM(
           GREATEST(
             CASE
               WHEN UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) IN (
                 'RETORNO', 'RETORNO_DIRECTO', 'DIRECTO_CAJA'
               ) THEN 0
               ELSE GREATEST(
                 COALESCE(op.monto_deposito_cliente, 0)
                 - COALESCE(
                     op.monto_transferencia_cliente,
                     GREATEST(
                       COALESCE(op.monto_deposito_cliente, 0)
                       - COALESCE(op.resultado_comision_servicio, 0),
                       0
                     )
                   )
                 - COALESCE(op.resultado_comision_banco_ingreso, 0)
                 - COALESCE(op.resultado_comision_banco_salida, 0),
                 0
               )
             END
             - COALESCE(mov.ganancias, 0),
             0
           )
         ), 0) AS ganancias
       FROM public.tb_operacion_proceso op
       LEFT JOIN LATERAL (
         SELECT
           COALESCE(SUM(oc.monto_gasto), 0) AS gastos,
           COALESCE(SUM(oc.monto_ganancia), 0) AS ganancias
         FROM public.tb_operacion_caja oc
         WHERE oc.id_operacion_proceso = op.id
           AND oc.id_caja_cierre IS NULL
       ) mov ON true
       WHERE COALESCE(op.flag_fuera_horario, false) = true
         AND COALESCE(op.flag_retenido, false) = false
         AND op.id_caja_cierre IS NULL
         AND op.id_caja_cierre_ingreso IS NULL
         AND op.id_caja_cierre_salida IS NULL
         AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
         AND NOT EXISTS (
           SELECT 1
           FROM operaciones_arrastre oa
           WHERE oa.id_operacion_proceso = op.id
         )
     GROUP BY
         COALESCE(op.ruta_destino, op.ruta_origen),
         op.id_empresa_ingreso,
         op.id_empresa_cuenta_ingreso
     ),
     ganancias_modalidad AS (
       SELECT
         COALESCE(op.ruta_destino, op.ruta_origen) AS ruta,
         op.id_empresa_ingreso,
         op.id_empresa_cuenta_ingreso,
         COALESCE(SUM(
           CASE
             WHEN UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) IN (
               'RETORNO', 'RETORNO_DIRECTO', 'DIRECTO_CAJA'
             ) THEN 0
             ELSE GREATEST(
               COALESCE(op.monto_deposito_cliente, 0)
               - COALESCE(
                   op.monto_transferencia_cliente,
                   GREATEST(
                     COALESCE(op.monto_deposito_cliente, 0)
                     - COALESCE(op.resultado_comision_servicio, 0),
                     0
                   )
                 )
               - COALESCE(op.resultado_comision_banco_ingreso, 0)
               - COALESCE(op.resultado_comision_banco_salida, 0),
               0
             )
           END
         ), 0) AS ganancias
       FROM public.tb_operacion_proceso op
       WHERE LOWER(BTRIM(COALESCE(op.ruta_destino, op.ruta_origen, ''))) IN (
         'scotiabank', 'banbif'
       )
         AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) = 'EFECTIVIZACION'
         AND op.id_caja_cierre IS NULL
         AND op.id_caja_cierre_ingreso IS NULL
         AND op.id_caja_cierre_salida IS NULL
         AND op.fecha_pagado IS NOT NULL
         AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
         AND UPPER(BTRIM(COALESCE(op.nombre_tipo_deposito, ''))) IN (
           'MISMO DÍA', 'MISMO DIA', 'DÍA SIGUIENTE', 'DIA SIGUIENTE'
         )
         AND (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima')::date =
             (now() AT TIME ZONE 'America/Lima')::date
         AND NOT EXISTS (
           SELECT 1
           FROM public.tb_operacion_caja oc_hist
           WHERE oc_hist.id_operacion_proceso = op.id
             AND oc_hist.id_caja_cierre IS NOT NULL
         )
       GROUP BY
         COALESCE(op.ruta_destino, op.ruta_origen),
         op.id_empresa_ingreso,
         op.id_empresa_cuenta_ingreso
     ),
     caja_totales AS (
      SELECT
        rc.ruta,
        COALESCE(SUM(c.saldo_inicial), 0) AS caja_inicial,
        COALESCE(SUM(c.saldo_actual), 0) AS caja_actual,
        COALESCE(SUM((
          SELECT COALESCE(SUM(oc.monto_ingreso), 0)
          FROM public.tb_operacion_caja oc
          LEFT JOIN public.tb_operacion_proceso op
            ON op.id = oc.id_operacion_proceso
          WHERE oc.id_caja = c.id
            AND oc.id_caja_cierre IS NULL
            AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
            AND UPPER(BTRIM(COALESCE(oc.nombre_estado, ''))) <> 'RETENIDO'
            AND COALESCE(op.flag_retenido, false) = false
            AND COALESCE(op.flag_fuera_horario, false) = false
            AND UPPER(BTRIM(COALESCE(oc.tipo_origen, ''))) IN (
              'EFECTIVIZACION',
              'PAGO_DEUDA',
              'PAGO_DEUDA_DEVOLUCION',
              'PAGO_DEUDA_COMISION'
            )
        )), 0) AS total_recaudado,
        COALESCE(SUM(c.salida), 0) AS salidas,
         COALESCE(SUM(c.gastos + COALESCE(fh.gastos_operacionales, 0)), 0) AS gastos_operacionales,
        -- La retencion separa la ganancia en ganancia_retenido, pero no la elimina
        -- del resultado economico de la ruta.
        COALESCE(SUM(
          CASE
            WHEN LOWER(BTRIM(COALESCE(rc.ruta, ''))) IN ('scotiabank', 'banbif')
              THEN COALESCE(gm.ganancias, 0)
            ELSE COALESCE(c.ganancia, 0)
              + COALESCE(c.ganancia_retenido, 0)
              + COALESCE(fh.ganancias, 0)
          END
        ), 0) AS ganancias,
        COALESCE(SUM((
          SELECT COALESCE(SUM(op.monto_deposito_cliente), 0)
          FROM public.tb_operacion_proceso op
          WHERE op.flag_retenido = true
            AND op.id_empresa_ingreso = c.id_empresa
            AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
            AND COALESCE(op.ruta_destino, op.ruta_origen) = rc.ruta
            AND op.id_caja_cierre IS NULL
            AND op.id_caja_cierre_ingreso IS NULL
            AND op.id_caja_cierre_salida IS NULL
            AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
            AND NOT EXISTS (
              SELECT 1
              FROM operaciones_arrastre oa
              WHERE oa.id_operacion_proceso = op.id
            )
        )), 0) AS ingresos_retenidos,
        COALESCE(SUM((
          SELECT COALESCE(SUM(op.monto_deposito_cliente), 0)
          FROM public.tb_operacion_proceso op
          WHERE op.flag_fuera_horario = true
            AND op.flag_retenido = false
            AND op.id_empresa_ingreso = c.id_empresa
            AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
            AND COALESCE(op.ruta_destino, op.ruta_origen) = rc.ruta
            AND op.id_caja_cierre IS NULL
            AND op.id_caja_cierre_ingreso IS NULL
            AND op.id_caja_cierre_salida IS NULL
            AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
            AND NOT EXISTS (
              SELECT 1
              FROM operaciones_arrastre oa
              WHERE oa.id_operacion_proceso = op.id
            )
        )), 0) AS fuera_horario
      FROM base b
      JOIN public.tb_ruta_operacion_caja rc
        ON rc.ruta = b.ruta
       AND rc.id_estado = b.id_estado
      JOIN public.tb_caja_operativa c
        ON c.id_empresa = rc.id_empresa
       AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
       AND c.id_estado = b.id_estado
      LEFT JOIN fuera_horario_financieros fh
         ON fh.ruta = rc.ruta
        AND fh.id_empresa_ingreso = c.id_empresa
        AND fh.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
      LEFT JOIN ganancias_modalidad gm
        ON gm.ruta = rc.ruta
       AND gm.id_empresa_ingreso = c.id_empresa
       AND gm.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
      WHERE (p_id_empresa IS NULL OR rc.id_empresa = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR rc.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
      GROUP BY rc.ruta
    ),
    ingresos_movimientos AS (
      SELECT
        rc.ruta,
        COALESCE(SUM(COALESCE(oc.monto_ingreso, 0)), 0) AS ingresos
      FROM base b
      JOIN public.tb_ruta_operacion_caja rc
        ON rc.ruta = b.ruta
       AND rc.id_estado = b.id_estado
      JOIN public.tb_caja_operativa c
        ON c.id_empresa = rc.id_empresa
       AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
       AND c.id_estado = b.id_estado
       JOIN public.tb_operacion_caja oc ON oc.id_caja = c.id
       LEFT JOIN public.tb_operacion_proceso op ON op.id = oc.id_operacion_proceso
      WHERE (p_id_empresa IS NULL OR rc.id_empresa = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR rc.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
        AND oc.id_caja_cierre IS NULL
        AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
        AND UPPER(BTRIM(COALESCE(oc.nombre_estado, ''))) <> 'RETENIDO'
        AND COALESCE(op.flag_retenido, false) = false
        AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) NOT IN ('EFECTIVIZACION', 'PAGO DEUDA')
        AND UPPER(BTRIM(COALESCE(oc.tipo_origen, ''))) NOT IN (
          'EXCEL',
          'EXCEL_GANANCIA',
          'OPERACION_PROCESO',
          'EDICION SALDO INICIAL CAJA',
          'PAGO_DEUDA',
          'PAGO_DEUDA_RETORNO',
          'PAGO_DEUDA_DIRECTO',
          'PAGO_DEUDA_COMISION'
        )
      GROUP BY rc.ruta
    ),
    operacion_totales AS (
      SELECT
        COALESCE(op.ruta_destino, op.ruta_origen) AS ruta,
        COALESCE(
          SUM(
            CASE
              WHEN public.f_get_tb_operacion_proceso_flag_pendiente_kpi(op.nombre_estado, op.flag_retenido)
                AND NOT EXISTS (
                  SELECT 1
                  FROM operaciones_arrastre oa
                  WHERE oa.id_operacion_proceso = op.id
                )
                AND (
                  (p_id_empresa IS NULL OR op.id_empresa_ingreso = p_id_empresa OR op.id_empresa_salida = p_id_empresa)
                  AND (
                    p_id_empresa_cuenta_bancaria IS NULL
                    OR op.id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria
                    OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria
                  )
                )
              THEN COALESCE(op.monto_transferencia_cliente, 0)
              ELSE 0
            END
          ),
          0
        ) AS pendiente_depositar,
        COUNT(*) FILTER (
          WHERE UPPER(COALESCE(op.tipo_servicio, '')) = 'EFECTIVIZACION'
            AND op.id_empresa_ingreso = p_id_empresa
            AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria)
            AND NOT (
              COALESCE(op.flag_retenido, false) = true
              AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
            )
        )::integer AS total_efectivizacion,
        COUNT(*) FILTER (
          WHERE UPPER(COALESCE(op.tipo_servicio, '')) = 'PAGO DEUDA'
            AND op.id_empresa_salida = p_id_empresa
            AND (p_id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria)
        )::integer AS total_pago_deuda
      FROM public.tb_operacion_proceso op
      JOIN base b ON b.ruta = COALESCE(op.ruta_destino, op.ruta_origen)
      WHERE op.id_caja_cierre IS NULL
        AND op.id_caja_cierre_ingreso IS NULL
        AND op.id_caja_cierre_salida IS NULL
      GROUP BY COALESCE(op.ruta_destino, op.ruta_origen)
    ),
    operaciones_proceso_kpi AS (
      SELECT
        COALESCE(op.ruta_destino, op.ruta_origen) AS ruta,
        COALESCE(SUM(
          CASE
            WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
             AND COALESCE(op.flag_retenido, false) = false
            THEN COALESCE(op.monto_deposito_cliente, 0)
            ELSE 0
          END
        ), 0) AS total_recaudado,
        COALESCE(SUM(
          CASE
            WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
            THEN COALESCE(op.monto_transferencia_cliente, 0)
            ELSE 0
          END
        ), 0) AS salidas,
        COALESCE(SUM(
          CASE
            WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
            THEN COALESCE(op.resultado_comision_banco_ingreso, 0)
            ELSE 0
          END
          + CASE
              WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
              THEN COALESCE(op.resultado_comision_banco_salida, 0)
              ELSE 0
            END
        ), 0) AS gastos_operacionales,
        COALESCE(SUM(
          CASE
            WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
             AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN (
               'RETORNO', 'RETORNO_DIRECTO', 'DIRECTO_CAJA'
             )
            THEN GREATEST(
              COALESCE(op.monto_deposito_cliente, 0)
              - COALESCE(
                  op.monto_transferencia_cliente,
                  GREATEST(
                    COALESCE(op.monto_deposito_cliente, 0)
                    - COALESCE(op.resultado_comision_servicio, 0),
                    0
                  )
                )
              - COALESCE(op.resultado_comision_banco_ingreso, 0)
              - COALESCE(op.resultado_comision_banco_salida, 0),
              0
            )
            ELSE 0
          END
        ), 0) AS ganancias,
        COALESCE(SUM(
          CASE
            WHEN COALESCE(op.flag_retenido, false) = true
            THEN COALESCE(op.monto_deposito_cliente, 0)
            ELSE 0
          END
        ), 0) AS ingresos_retenidos,
        COALESCE(SUM(
          CASE
            WHEN COALESCE(op.flag_fuera_horario, false) = true
             AND COALESCE(op.flag_retenido, false) = false
            THEN COALESCE(op.monto_deposito_cliente, 0)
            ELSE 0
          END
        ), 0) AS fuera_horario
      FROM public.tb_operacion_proceso op
      JOIN base b
        ON b.ruta = COALESCE(op.ruta_destino, op.ruta_origen)
      WHERE op.id_caja_cierre IS NULL
        AND op.id_caja_cierre_ingreso IS NULL
        AND op.id_caja_cierre_salida IS NULL
        AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
        AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) IN (
          'EFECTIVIZACION', 'PAGO DEUDA'
        )
        AND (p_id_empresa IS NULL OR op.id_empresa_ingreso = p_id_empresa OR op.id_empresa_salida = p_id_empresa)
        AND (
          p_id_empresa_cuenta_bancaria IS NULL
          OR op.id_empresa_cuenta_ingreso = p_id_empresa_cuenta_bancaria
          OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_bancaria
        )
        AND NOT EXISTS (
          SELECT 1
          FROM public.tb_operacion_caja oc_hist
          WHERE oc_hist.id_operacion_proceso = op.id
            AND oc_hist.id_caja_cierre IS NOT NULL
        )
        AND NOT EXISTS (
          SELECT 1
          FROM operaciones_arrastre oa
          WHERE oa.id_operacion_proceso = op.id
        )
      GROUP BY COALESCE(op.ruta_destino, op.ruta_origen)
    ),
    movimientos_caja_kpi AS (
      SELECT
        rc.ruta,
        COALESCE(SUM(CASE WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO' THEN COALESCE(oc.monto_ingreso, 0) ELSE 0 END), 0) AS ingresos,
        COALESCE(SUM(CASE WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA' THEN COALESCE(oc.monto_salida, 0) ELSE 0 END), 0) AS salidas,
        COALESCE(SUM(COALESCE(oc.monto_gasto, 0)), 0) AS gastos_operacionales,
        COALESCE(SUM(COALESCE(oc.monto_ganancia, 0)), 0) AS ganancias
      FROM base b
      JOIN public.tb_ruta_operacion_caja rc
        ON rc.ruta = b.ruta
       AND rc.id_estado = b.id_estado
      JOIN public.tb_caja_operativa c
        ON c.id_empresa = rc.id_empresa
       AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
       AND c.id_estado = b.id_estado
      JOIN public.tb_operacion_caja oc ON oc.id_caja = c.id
      LEFT JOIN public.tb_operacion_proceso op ON op.id = oc.id_operacion_proceso
      WHERE (p_id_empresa IS NULL OR rc.id_empresa = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR rc.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
        AND oc.id_caja_cierre IS NULL
        AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) NOT IN (
          'EFECTIVIZACION', 'PAGO DEUDA'
        )
        AND UPPER(BTRIM(COALESCE(oc.tipo_origen, ''))) NOT IN (
          'EXCEL',
          'EXCEL_GANANCIA',
          'OPERACION_PROCESO',
          'EDICION SALDO INICIAL CAJA',
          'EFECTIVIZACION',
          'PAGO_DEUDA',
          'PAGO_DEUDA_RETORNO',
          'PAGO_DEUDA_DIRECTO',
          'PAGO_DEUDA_DEVOLUCION',
          'PAGO_DEUDA_COMISION'
        )
      GROUP BY rc.ruta
    ),
    caja_saldos AS (
      SELECT
        rc.ruta,
        COALESCE(SUM(c.saldo_inicial), 0) AS caja_inicial,
        COALESCE(SUM(c.saldo_actual), 0) AS caja_actual
      FROM base b
      JOIN public.tb_ruta_operacion_caja rc
        ON rc.ruta = b.ruta
       AND rc.id_estado = b.id_estado
      JOIN public.tb_caja_operativa c
        ON c.id_empresa = rc.id_empresa
       AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
       AND c.id_estado = b.id_estado
      WHERE (p_id_empresa IS NULL OR rc.id_empresa = p_id_empresa)
        AND (p_id_empresa_cuenta_bancaria IS NULL OR rc.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
      GROUP BY rc.ruta
    )
    SELECT
      b.id,
      b.ruta,
      COALESCE(ct.caja_inicial, 0),
      COALESCE(ct.caja_actual, 0),
      COALESCE(pk.total_recaudado, 0),
      COALESCE(mk.ingresos, 0),
      COALESCE(pk.salidas, 0) + COALESCE(mk.salidas, 0),
      COALESCE(pk.gastos_operacionales, 0) + COALESCE(mk.gastos_operacionales, 0),
      COALESCE(pk.ganancias, 0) + COALESCE(mk.ganancias, 0),
      COALESCE(pk.ingresos_retenidos, 0),
      COALESCE(pk.fuera_horario, 0),
      COALESCE(ot.pendiente_depositar, 0),
      COALESCE(ot.total_efectivizacion, 0),
      COALESCE(ot.total_pago_deuda, 0),
      b.id_estado,
      b.nombre_estado,
      b.id_usuario,
      b.nombre_usuario,
      b.fecha_registro
    FROM base b
    LEFT JOIN caja_saldos ct ON ct.ruta = b.ruta
    LEFT JOIN operacion_totales ot ON ot.ruta = b.ruta
    LEFT JOIN operaciones_proceso_kpi pk ON pk.ruta = b.ruta
    LEFT JOIN movimientos_caja_kpi mk ON mk.ruta = b.ruta
    ORDER BY b.ruta, b.id;

    RETURN;
  END IF;

  RETURN QUERY
  WITH base AS (
    SELECT
      k.id,
      k.ruta,
      k.id_estado,
      est.nombre AS nombre_estado,
      k.id_usuario,
      u.nombre AS nombre_usuario,
      k.fecha_registro
    FROM public.tb_ruta_operacion_kpi k
    JOIN public.tb_estado est ON est.id = k.id_estado
    LEFT JOIN public.tb_usuario u ON u.id = k.id_usuario
    WHERE (p_id IS NULL OR k.id = p_id)
      AND (p_ruta IS NULL OR k.ruta = p_ruta)
      AND (p_id_estado IS NULL OR k.id_estado = p_id_estado)
  ),
  ganancias_modalidad AS (
    SELECT
      COALESCE(op.ruta_destino, op.ruta_origen) AS ruta,
      COALESCE(SUM(
        CASE
          WHEN UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) IN (
            'RETORNO', 'RETORNO_DIRECTO', 'DIRECTO_CAJA'
          ) THEN 0
          ELSE GREATEST(
            COALESCE(op.monto_deposito_cliente, 0)
            - COALESCE(
                op.monto_transferencia_cliente,
                GREATEST(
                  COALESCE(op.monto_deposito_cliente, 0)
                  - COALESCE(op.resultado_comision_servicio, 0),
                  0
                )
              )
            - COALESCE(op.resultado_comision_banco_ingreso, 0)
            - COALESCE(op.resultado_comision_banco_salida, 0),
            0
          )
        END
      ), 0) AS ganancias
    FROM public.tb_operacion_proceso op
    WHERE LOWER(BTRIM(COALESCE(op.ruta_destino, op.ruta_origen, ''))) IN (
      'scotiabank', 'banbif'
    )
      AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) = 'EFECTIVIZACION'
      AND op.id_caja_cierre IS NULL
      AND op.id_caja_cierre_ingreso IS NULL
      AND op.id_caja_cierre_salida IS NULL
      AND op.fecha_pagado IS NOT NULL
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
      AND UPPER(BTRIM(COALESCE(op.nombre_tipo_deposito, ''))) IN (
        'MISMO DÍA', 'MISMO DIA', 'DÍA SIGUIENTE', 'DIA SIGUIENTE'
      )
      AND (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima')::date =
          (now() AT TIME ZONE 'America/Lima')::date
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_caja oc_hist
        WHERE oc_hist.id_operacion_proceso = op.id
          AND oc_hist.id_caja_cierre IS NOT NULL
      )
    GROUP BY COALESCE(op.ruta_destino, op.ruta_origen)
  ),
  operaciones_proceso_kpi AS (
    SELECT
      COALESCE(op.ruta_destino, op.ruta_origen) AS ruta,
      COALESCE(SUM(
        CASE
          WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
           AND COALESCE(op.flag_retenido, false) = false
          THEN COALESCE(op.monto_deposito_cliente, 0)
          ELSE 0
        END
      ), 0) AS total_recaudado,
      COALESCE(SUM(
        CASE
          WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
          THEN COALESCE(op.monto_transferencia_cliente, 0)
          ELSE 0
        END
      ), 0) AS salidas,
      COALESCE(SUM(
        CASE
          WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
          THEN COALESCE(op.resultado_comision_banco_ingreso, 0)
          ELSE 0
        END
        + CASE
            WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
            THEN COALESCE(op.resultado_comision_banco_salida, 0)
            ELSE 0
          END
      ), 0) AS gastos_operacionales,
      COALESCE(SUM(
        CASE
          WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
           AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN (
             'RETORNO', 'RETORNO_DIRECTO', 'DIRECTO_CAJA'
           )
          THEN GREATEST(
            COALESCE(op.monto_deposito_cliente, 0)
            - COALESCE(
                op.monto_transferencia_cliente,
                GREATEST(
                  COALESCE(op.monto_deposito_cliente, 0)
                  - COALESCE(op.resultado_comision_servicio, 0),
                  0
                )
              )
            - COALESCE(op.resultado_comision_banco_ingreso, 0)
            - COALESCE(op.resultado_comision_banco_salida, 0),
            0
          )
          ELSE 0
        END
      ), 0) AS ganancias,
      COALESCE(SUM(
        CASE
          WHEN COALESCE(op.flag_retenido, false) = true
          THEN COALESCE(op.monto_deposito_cliente, 0)
          ELSE 0
        END
      ), 0) AS ingresos_retenidos,
      COALESCE(SUM(
        CASE
          WHEN COALESCE(op.flag_fuera_horario, false) = true
           AND COALESCE(op.flag_retenido, false) = false
          THEN COALESCE(op.monto_deposito_cliente, 0)
          ELSE 0
        END
      ), 0) AS fuera_horario
    FROM public.tb_operacion_proceso op
    JOIN base b
      ON b.ruta = COALESCE(op.ruta_destino, op.ruta_origen)
    WHERE op.id_caja_cierre IS NULL
      AND op.id_caja_cierre_ingreso IS NULL
      AND op.id_caja_cierre_salida IS NULL
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
      AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) IN (
        'EFECTIVIZACION', 'PAGO DEUDA'
      )
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_caja oc_hist
        WHERE oc_hist.id_operacion_proceso = op.id
          AND oc_hist.id_caja_cierre IS NOT NULL
      )
    GROUP BY COALESCE(op.ruta_destino, op.ruta_origen)
  ),
  movimientos_caja_kpi AS (
    SELECT
      rc.ruta,
      COALESCE(SUM(CASE WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO' THEN COALESCE(oc.monto_ingreso, 0) ELSE 0 END), 0) AS ingresos,
      COALESCE(SUM(CASE WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA' THEN COALESCE(oc.monto_salida, 0) ELSE 0 END), 0) AS salidas,
      COALESCE(SUM(COALESCE(oc.monto_gasto, 0)), 0) AS gastos_operacionales,
      COALESCE(SUM(COALESCE(oc.monto_ganancia, 0)), 0) AS ganancias
    FROM base b
    JOIN public.tb_ruta_operacion_caja rc
      ON rc.ruta = b.ruta
     AND rc.id_estado = b.id_estado
    JOIN public.tb_caja_operativa c
      ON c.id_empresa = rc.id_empresa
     AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
     AND c.id_estado = b.id_estado
    JOIN public.tb_operacion_caja oc ON oc.id_caja = c.id
    LEFT JOIN public.tb_operacion_proceso op ON op.id = oc.id_operacion_proceso
    WHERE oc.id_caja_cierre IS NULL
      AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) NOT IN (
        'EFECTIVIZACION', 'PAGO DEUDA'
      )
      AND UPPER(BTRIM(COALESCE(oc.tipo_origen, ''))) NOT IN (
        'EXCEL',
        'EXCEL_GANANCIA',
        'OPERACION_PROCESO',
        'EDICION SALDO INICIAL CAJA',
        'EFECTIVIZACION',
        'PAGO_DEUDA',
        'PAGO_DEUDA_RETORNO',
        'PAGO_DEUDA_DIRECTO',
        'PAGO_DEUDA_DEVOLUCION',
        'PAGO_DEUDA_COMISION'
      )
    GROUP BY rc.ruta
  ),
  operacion_totales AS (
    SELECT
      COALESCE(op.ruta_destino, op.ruta_origen) AS ruta,
      COALESCE(SUM(
        CASE
          WHEN public.f_get_tb_operacion_proceso_flag_pendiente_kpi(op.nombre_estado, op.flag_retenido)
          THEN COALESCE(op.monto_transferencia_cliente, 0)
          ELSE 0
        END
      ), 0) AS pendiente_depositar,
      COUNT(*) FILTER (
        WHERE UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) = 'EFECTIVIZACION'
          AND NOT (
            COALESCE(op.flag_retenido, false) = true
            AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
          )
      )::integer AS total_efectivizacion,
      COUNT(*) FILTER (
        WHERE UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) = 'PAGO DEUDA'
      )::integer AS total_pago_deuda
    FROM public.tb_operacion_proceso op
    JOIN base b
      ON b.ruta = COALESCE(op.ruta_destino, op.ruta_origen)
    WHERE op.id_caja_cierre IS NULL
      AND op.id_caja_cierre_ingreso IS NULL
      AND op.id_caja_cierre_salida IS NULL
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_caja oc_hist
        WHERE oc_hist.id_operacion_proceso = op.id
          AND oc_hist.id_caja_cierre IS NOT NULL
      )
    GROUP BY COALESCE(op.ruta_destino, op.ruta_origen)
  )
  SELECT
    k.id,
    k.ruta,
    k.caja_inicial,
    k.caja_actual,
    COALESCE(pk.total_recaudado, 0) AS total_recaudado,
    COALESCE(mk.ingresos, 0) AS ingresos,
    COALESCE(pk.salidas, 0) + COALESCE(mk.salidas, 0) AS salidas,
    COALESCE(pk.gastos_operacionales, 0) + COALESCE(mk.gastos_operacionales, 0) AS gastos_operacionales,
    COALESCE(pk.ganancias, 0) + COALESCE(mk.ganancias, 0) AS ganancias,
    COALESCE(pk.ingresos_retenidos, 0) AS ingresos_retenidos,
    COALESCE(pk.fuera_horario, 0) AS fuera_horario,
    COALESCE(ot.pendiente_depositar, 0),
    COALESCE(ot.total_efectivizacion, 0),
    COALESCE(ot.total_pago_deuda, 0),
    k.id_estado,
    est.nombre AS nombre_estado,
    k.id_usuario,
    u.nombre AS nombre_usuario,
    k.fecha_registro
  FROM public.tb_ruta_operacion_kpi k
  JOIN public.tb_estado est ON est.id = k.id_estado
  LEFT JOIN public.tb_usuario u ON u.id = k.id_usuario
  LEFT JOIN ganancias_modalidad gm ON gm.ruta = k.ruta
  LEFT JOIN operaciones_proceso_kpi pk ON pk.ruta = k.ruta
  LEFT JOIN movimientos_caja_kpi mk ON mk.ruta = k.ruta
  LEFT JOIN operacion_totales ot ON ot.ruta = k.ruta
  WHERE (p_id IS NULL OR k.id = p_id)
    AND (p_ruta IS NULL OR k.ruta = p_ruta)
    AND (p_id_estado IS NULL OR k.id_estado = p_id_estado)
  ORDER BY k.ruta, k.id;
END;
$function$

CREATE OR REPLACE FUNCTION public.f_get_tb_ruta_operacion_kpi_operaciones_v2(p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_id_caja bigint DEFAULT NULL::bigint)
 RETURNS TABLE(id bigint, ruta character varying, caja_inicial numeric, caja_actual numeric, total_recaudado numeric, ingresos numeric, salidas numeric, gastos_operacionales numeric, ganancias numeric, ingresos_retenidos numeric, fuera_horario numeric, pendiente_depositar numeric, total_efectivizacion integer, total_pago_deuda integer, id_estado bigint, nombre_estado character varying, id_usuario bigint, nombre_usuario character varying, fecha_registro timestamp with time zone, caja_recaudacion numeric, pendiente_transferencia numeric)
 LANGUAGE sql
 SECURITY DEFINER
AS $function$
WITH cuentas_pago_deuda_salida(
  id_empresa,
  id_empresa_cuenta_bancaria,
  id_banco
) AS (
  VALUES
    (5::bigint, 4::bigint, 2::bigint),
    (6::bigint, 5::bigint, 2::bigint),
    (5::bigint, 33::bigint, 3::bigint),
    (8::bigint, 7::bigint, 3::bigint),
    (7::bigint, 16::bigint, 4::bigint)
),
cajas AS (
  SELECT
    c.id AS id_caja,
    c.id_empresa,
    c.id_empresa_cuenta_bancaria,
    COALESCE(c.saldo_inicial, 0)::numeric AS saldo_inicial,
    COALESCE(c.saldo_actual, 0)::numeric AS saldo_actual,
    c.fecha_apertura,
    rc.ruta,
    c.id_estado,
    c.id_usuario,
    c.fecha_registro AS caja_fecha_registro
  FROM public.tb_ruta_operacion_caja rc
  JOIN public.tb_caja_operativa c
    ON c.id_empresa = rc.id_empresa
   AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
  WHERE rc.ruta = p_ruta
    AND rc.id_estado = 1
    AND c.id_estado = 1
    AND (p_id_empresa IS NULL OR c.id_empresa = p_id_empresa)
    AND (p_id_empresa_cuenta_bancaria IS NULL OR c.id_empresa_cuenta_bancaria = p_id_empresa_cuenta_bancaria)
    AND (p_id_caja IS NULL OR c.id = p_id_caja)
),
por_caja AS (
  SELECT
    c.*,
    COALESCE(a.ingresos, 0)::numeric AS ingresos,
    COALESCE(a.salidas, 0)::numeric AS salidas,
    COALESCE(a.gastos, 0)::numeric AS gastos,
    COALESCE(a.ganancias, 0)::numeric AS ganancias,
    COALESCE(a.recaudacion, 0)::numeric AS recaudacion,
    COALESCE(a.retenidos, 0)::numeric AS retenidos,
    COALESCE(a.pendiente_transferencia, 0)::numeric AS pendiente_transferencia,
    COALESCE(m.manual_ingresos, 0)::numeric AS manual_ingresos,
    COALESCE(m.manual_salidas, 0)::numeric AS manual_salidas,
    COALESCE(m.manual_gastos, 0)::numeric AS manual_gastos,
    COALESCE(pd.salidas, 0)::numeric AS pago_deuda_salidas,
    COALESCE(a.total_efectivizacion, 0)::integer AS total_efectivizacion,
    COALESCE(a.total_pago_deuda, 0)::integer AS total_pago_deuda,
    COALESCE(a.directos, 0)::numeric AS directos
  FROM cajas c
  LEFT JOIN LATERAL (
    SELECT
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
          AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
          AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
        THEN COALESCE(op.monto_deposito_cliente, 0)
        ELSE 0
      END) AS recaudacion,
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
         AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) <> 'POS'
         AND (
           (
             UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) IN ('EFECTIVIZACION', 'PAGO DEUDA')
             AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO_DIRECTO')
             AND op.id_caja_cierre_salida IS NULL
             AND (
               (op.id_empresa_ingreso = 7 AND op.id_empresa_cuenta_ingreso = 16 AND op.id_banco_empresa_cuenta_ingreso = 4)
               OR (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 4 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 6 AND op.id_empresa_cuenta_ingreso = 5 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 4 AND op.id_empresa_cuenta_ingreso = 3 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 11 AND op.id_empresa_cuenta_ingreso = 12 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 12 AND op.id_empresa_cuenta_ingreso = 14 AND op.id_banco_empresa_cuenta_ingreso = 2)
               OR (op.id_empresa_ingreso = 8 AND op.id_empresa_cuenta_ingreso = 7 AND op.id_banco_empresa_cuenta_ingreso = 3)
               OR (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 33 AND op.id_banco_empresa_cuenta_ingreso = 3)
             )
             AND (op.fecha_registro AT TIME ZONE 'America/Lima')::date =
                 (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date
             AND NOT retencion.retenido_hardcodeado
           )
           OR (
             NOT (
               UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) IN ('EFECTIVIZACION', 'PAGO DEUDA')
               AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO_DIRECTO')
               AND (
                 (op.id_empresa_ingreso = 7 AND op.id_empresa_cuenta_ingreso = 16 AND op.id_banco_empresa_cuenta_ingreso = 4)
                 OR (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 4 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 6 AND op.id_empresa_cuenta_ingreso = 5 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 4 AND op.id_empresa_cuenta_ingreso = 3 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 11 AND op.id_empresa_cuenta_ingreso = 12 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 12 AND op.id_empresa_cuenta_ingreso = 14 AND op.id_banco_empresa_cuenta_ingreso = 2)
                 OR (op.id_empresa_ingreso = 8 AND op.id_empresa_cuenta_ingreso = 7 AND op.id_banco_empresa_cuenta_ingreso = 3)
                 OR (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 33 AND op.id_banco_empresa_cuenta_ingreso = 3)
               )
             )
             AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
             AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
             AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
           )
         )
        THEN COALESCE(op.monto_deposito_cliente, 0)
        ELSE 0
      END) AS ingresos,
      SUM(CASE
         WHEN UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) = 'DIRECTO_CAJA'
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
          AND op.id_caja_cierre_ingreso IS NULL
          AND op.id_caja_cierre_salida IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
         AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
        THEN COALESCE(op.monto_deposito_cliente, 0)
        ELSE 0
      END) AS directos,
      SUM(CASE
         WHEN op.id_caja_cierre_salida IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_salida = c.id_empresa
         AND op.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria
         AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO')
         AND (
           (
             UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
             AND op.fecha_pagado IS NOT NULL
             AND op.fecha_pagado >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
           )
           OR (
             UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
             AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PROCESADO'
             AND EXISTS (
               SELECT 1
               FROM public.tb_operacion_caja oc_salida
               WHERE oc_salida.id_operacion_proceso = op.id
                 AND oc_salida.id_caja = c.id_caja
                 AND oc_salida.id_caja_cierre IS NULL
                 AND UPPER(BTRIM(COALESCE(oc_salida.tipo_movimiento, ''))) = 'SALIDA'
             )
           )
         )
         THEN CASE
           -- Para las cuentas configuradas la salida de Pago Deuda se toma
           -- del movimiento bancario real agregado en pago_deuda_salidas.
           WHEN UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) = 'PAGO DEUDA'
            AND EXISTS (
              SELECT 1
              FROM cuentas_pago_deuda_salida cfg
              WHERE cfg.id_empresa = c.id_empresa
                AND cfg.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
            )
           THEN CASE
              WHEN EXISTS (
                SELECT 1
                FROM public.tb_operacion_caja oc_salida
                WHERE oc_salida.id_operacion_proceso = op.id
                  AND oc_salida.id_caja = c.id_caja
                  AND oc_salida.id_caja_cierre IS NULL
                  AND UPPER(BTRIM(COALESCE(oc_salida.tipo_origen, ''))) = 'PAGO_DEUDA'
                  AND UPPER(BTRIM(COALESCE(oc_salida.tipo_movimiento, ''))) = 'SALIDA'
              ) THEN 0
             ELSE COALESCE(op.monto_transferencia_cliente, 0)
           END
           ELSE COALESCE(op.monto_transferencia_cliente, 0)
         END
         ELSE 0
      END) AS salidas,
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
          AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
          AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
        THEN COALESCE(op.resultado_comision_banco_ingreso, 0)
        ELSE 0
      END)
      + SUM(CASE
         WHEN op.id_caja_cierre_salida IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_salida = c.id_empresa
         AND op.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria
         AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO')
         AND (
           (
             UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
             AND op.fecha_pagado IS NOT NULL
             AND op.fecha_pagado >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
           )
           OR (
             UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
             AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PROCESADO'
             AND EXISTS (
               SELECT 1
               FROM public.tb_operacion_caja oc_salida
               WHERE oc_salida.id_operacion_proceso = op.id
                 AND oc_salida.id_caja = c.id_caja
                 AND oc_salida.id_caja_cierre IS NULL
                 AND UPPER(BTRIM(COALESCE(oc_salida.tipo_movimiento, ''))) = 'SALIDA'
             )
           )
         )
         THEN COALESCE(op.resultado_comision_banco_salida, 0)
        ELSE 0
      END) AS gastos,
      SUM(CASE
         WHEN op.id_caja_cierre_ingreso IS NULL
          AND (
            op.id_caja_cierre IS NULL
            OR COALESCE(op.flag_derivado, false) = true
          )
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
         AND op.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
         AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) NOT IN ('DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO')
         AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) IN ('PENDIENTE', 'PAGADO')
        THEN COALESCE(op.monto_deposito_cliente, 0)
           - COALESCE(op.monto_transferencia_cliente, 0)
           - COALESCE(op.resultado_comision_banco_ingreso, 0)
           - COALESCE(op.resultado_comision_banco_salida, 0)
        ELSE 0
      END) AS ganancias,
      SUM(CASE
        WHEN retencion.retenido_hardcodeado
         AND op.id_empresa_ingreso = c.id_empresa
         AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
          AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
         AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN ('ELIMINADO', 'PAGADO', 'DEVUELTO', 'RECHAZADO')
        THEN COALESCE(op.monto_deposito_cliente, 0)
        ELSE 0
      END) AS retenidos,
      SUM(CASE
        WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) NOT IN ('ELIMINADO', 'PAGADO', 'PROCESADO', 'DEVUELTO', 'RECHAZADO')
         AND op.id_empresa_salida = c.id_empresa
         AND op.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria
         AND COALESCE(op.monto_transferencia_cliente, 0) > 0
        THEN COALESCE(op.monto_transferencia_cliente, 0)
        ELSE 0
      END) AS pendiente_transferencia,
      COUNT(*) FILTER (
        WHERE UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) IN ('EFECTIVIZACION', 'POS')
           OR COALESCE(op.flag_derivado, false) = true
      ) AS total_efectivizacion,
      COUNT(*) FILTER (
        WHERE UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'PAGO DEUDA'
      ) AS total_pago_deuda
    FROM public.tb_operacion_proceso op
    LEFT JOIN LATERAL (
      SELECT CASE
        WHEN op.fecha_deposito_cliente IS NULL THEN false
        WHEN (
          (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 4 AND op.id_banco_empresa_cuenta_ingreso = 2)
          OR (op.id_empresa_ingreso = 6 AND op.id_empresa_cuenta_ingreso = 5 AND op.id_banco_empresa_cuenta_ingreso = 2)
          OR (op.id_empresa_ingreso = 4 AND op.id_empresa_cuenta_ingreso = 3 AND op.id_banco_empresa_cuenta_ingreso = 2)
          OR (op.id_empresa_ingreso = 11 AND op.id_empresa_cuenta_ingreso = 12 AND op.id_banco_empresa_cuenta_ingreso = 2)
          OR (op.id_empresa_ingreso = 12 AND op.id_empresa_cuenta_ingreso = 14 AND op.id_banco_empresa_cuenta_ingreso = 2)
        ) THEN
          (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima')::date =
          (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date
        WHEN (
          (op.id_empresa_ingreso = 5 AND op.id_empresa_cuenta_ingreso = 33 AND op.id_banco_empresa_cuenta_ingreso = 3)
          OR (op.id_empresa_ingreso = 7 AND op.id_empresa_cuenta_ingreso = 16 AND op.id_banco_empresa_cuenta_ingreso = 4)
          OR (op.id_empresa_ingreso = 8 AND op.id_empresa_cuenta_ingreso = 7 AND op.id_banco_empresa_cuenta_ingreso = 3)
        ) THEN
          (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima') >= CASE
            WHEN (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::time >= '21:00:00'::time
              THEN (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date + '21:00:00'::time
            ELSE ((CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date - 1) + '21:00:00'::time
          END
          AND (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima') < CASE
            WHEN (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::time >= '21:00:00'::time
              THEN ((CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date + 1) + '21:00:00'::time
            ELSE (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')::date + '21:00:00'::time
          END
          AND (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima') <=
              (CURRENT_TIMESTAMP AT TIME ZONE 'America/Lima')
        ELSE false
      END AS retenido_hardcodeado
    ) retencion ON true
    -- Efectivizacion: 3 Pendiente / 4 Pagado; no altera estados de Pago Deuda.
    WHERE op.id_estado <> 10
      AND (
        UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) <> 'EFECTIVIZACION'
        OR op.id_estado IN (3, 4)
      )
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
      AND (
        (op.id_empresa_ingreso = c.id_empresa AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria)
        OR
        (op.id_empresa_salida = c.id_empresa AND op.id_empresa_cuenta_salida = c.id_empresa_cuenta_bancaria)
      )
      AND (
        op.ruta_origen = c.ruta
        OR op.ruta_destino = c.ruta
        OR (c.ruta = 'safetypay' AND op.ruta_origen = 'interbank')
        OR (c.ruta = 'safetypay' AND op.ruta_destino = 'interbank')
      )
  ) a ON true
  LEFT JOIN LATERAL (
    SELECT
      COALESCE(SUM(COALESCE(oc.monto_salida, 0)), 0) AS salidas
    FROM public.tb_operacion_caja oc
    JOIN cuentas_pago_deuda_salida cfg
      ON cfg.id_empresa = c.id_empresa
     AND cfg.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
     AND cfg.id_empresa = oc.id_empresa
     AND cfg.id_empresa_cuenta_bancaria = oc.id_empresa_cuenta_bancaria
     AND cfg.id_banco = oc.id_banco
    WHERE oc.id_caja = c.id_caja
      AND oc.id_caja_cierre IS NULL
      AND UPPER(BTRIM(COALESCE(oc.tipo_origen, ''))) = 'PAGO_DEUDA'
      AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA'
      AND UPPER(BTRIM(COALESCE(oc.nombre_estado, ''))) <> 'ELIMINADO'
      AND COALESCE(oc.monto_salida, 0) > 0
      AND oc.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
  ) pd ON true
  LEFT JOIN LATERAL (
    SELECT
      COALESCE(SUM(CASE
        WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
        THEN COALESCE(oc.monto_ingreso, 0)
        ELSE 0
      END), 0) AS manual_ingresos,
      COALESCE(SUM(CASE
        WHEN UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'SALIDA'
        THEN COALESCE(oc.monto_salida, 0)
        ELSE 0
      END), 0) AS manual_salidas,
      COALESCE(SUM(COALESCE(oc.monto_gasto, 0)), 0) AS manual_gastos
    FROM public.tb_operacion_caja oc
    WHERE oc.id_caja = c.id_caja
      AND oc.id_caja_cierre IS NULL
      AND oc.id_operacion_proceso IS NULL
      AND UPPER(BTRIM(COALESCE(oc.tipo_origen, ''))) = 'OTROS'
      AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) IN ('INGRESO', 'SALIDA')
      AND oc.fecha_registro >= COALESCE(c.fecha_apertura, '-infinity'::timestamp with time zone)
  ) m ON true
),
ruta_kpi AS (
  SELECT
    k.id,
    k.ruta,
    k.id_estado,
    est.nombre AS nombre_estado,
    k.id_usuario,
    u.nombre AS nombre_usuario,
    k.fecha_registro
  FROM public.v_ruta_operacion_metadata k
  LEFT JOIN public.tb_estado est ON est.id = k.id_estado
  LEFT JOIN public.tb_usuario u ON u.id = k.id_usuario
  WHERE k.ruta = p_ruta
    AND k.id_estado = 1
  ORDER BY k.id
  LIMIT 1
)
SELECT
  COALESCE(rk.id, MAX(pc.id_caja)) AS id,
  p_ruta AS ruta,
  COALESCE(SUM(pc.saldo_inicial), 0) AS caja_inicial,
  COALESCE(SUM(
    -- La Caja Inicial es informativa y no forma parte del saldo operativo.
    -- Los depositos retenidos quedan fuera de pc.ingresos; los directos
    -- mantienen su impacto en Caja Actual sin generar recaudacion ni ganancia.
    pc.ingresos
      + pc.directos
      + pc.manual_ingresos
      - pc.salidas
      - pc.pago_deuda_salidas
      - pc.manual_salidas
  ), 0) AS caja_actual,
  COALESCE(SUM(pc.recaudacion), 0) AS total_recaudado,
  COALESCE(SUM(pc.manual_ingresos + pc.directos), 0) AS ingresos,
  COALESCE(SUM(pc.salidas + pc.pago_deuda_salidas + pc.manual_salidas), 0) AS salidas,
  COALESCE(SUM(pc.gastos + pc.manual_gastos), 0) AS gastos_operacionales,
  COALESCE(SUM(pc.ganancias), 0) AS ganancias,
  COALESCE(SUM(pc.retenidos), 0) AS ingresos_retenidos,
  0::numeric AS fuera_horario,
  COALESCE(SUM(pc.pendiente_transferencia), 0) AS pendiente_depositar,
  COALESCE(SUM(pc.total_efectivizacion), 0)::integer AS total_efectivizacion,
  COALESCE(SUM(pc.total_pago_deuda), 0)::integer AS total_pago_deuda,
  rk.id_estado,
  rk.nombre_estado,
  rk.id_usuario,
  rk.nombre_usuario,
  COALESCE(rk.fecha_registro, MAX(pc.caja_fecha_registro)) AS fecha_registro,
  COALESCE(SUM(pc.recaudacion), 0) AS caja_recaudacion,
  COALESCE(SUM(pc.pendiente_transferencia), 0) AS pendiente_transferencia
FROM por_caja pc
FULL JOIN ruta_kpi rk ON true
GROUP BY rk.id, rk.ruta, rk.id_estado, rk.nombre_estado, rk.id_usuario, rk.nombre_usuario, rk.fecha_registro;
$function$

CREATE OR REPLACE FUNCTION public.f_patch_tb_operacion_proceso_pagado_lote(p_ids_operaciones jsonb, p_id_estado bigint, p_nombre_estado character varying, p_id_usuario_gestor bigint DEFAULT NULL::bigint, p_nombre_usuario_gestor character varying DEFAULT NULL::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_ids bigint[];
  v_id bigint;
  v_actual record;
  v_result jsonb;
  v_actualizadas jsonb := '[]'::jsonb;
  v_detalle jsonb := '[]'::jsonb;
  v_ruta character varying;
  v_rutas character varying[];
  v_ruta_sync character varying;
  v_id_caja_sync bigint;
BEGIN
  IF p_ids_operaciones IS NULL OR jsonb_typeof(p_ids_operaciones) <> 'array' THEN
    RETURN jsonb_build_object(
      'error', 'p_ids_operaciones debe ser un arreglo JSON.'
    );
  END IF;

  SELECT array_agg(DISTINCT value::bigint ORDER BY value::bigint)
  INTO v_ids
  FROM jsonb_array_elements_text(p_ids_operaciones) AS item(value);

  IF COALESCE(array_length(v_ids, 1), 0) = 0 THEN
    RETURN jsonb_build_object(
      'error', 'No se recibieron operaciones para pagar.'
    );
  END IF;

  /* Primero se bloquean y validan todas las filas; todavia no se modifica nada. */
  FOREACH v_id IN ARRAY v_ids LOOP
    SELECT *
    INTO v_actual
    FROM public.tb_operacion_proceso
    WHERE id = v_id
    FOR UPDATE;

    IF NOT FOUND THEN
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id', v_id,
        'motivo', 'La operacion no existe.'
      ));
      CONTINUE;
    END IF;

    v_ruta := LOWER(BTRIM(COALESCE(v_actual.ruta_destino, v_actual.ruta_origen, '')));

    IF UPPER(BTRIM(COALESCE(v_actual.tipo_servicio, ''))) NOT IN ('EFECTIVIZACION', 'POS') THEN
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id', v_id,
        'motivo', 'La operacion no pertenece a un flujo pagable en lote.'
      ));
    ELSIF (
        UPPER(BTRIM(COALESCE(v_actual.tipo_servicio, ''))) = 'POS'
        AND UPPER(BTRIM(COALESCE(v_actual.nombre_estado, ''))) NOT IN ('PENDIENTE', 'SOLICITADO')
      )
      OR (
        UPPER(BTRIM(COALESCE(v_actual.tipo_servicio, ''))) <> 'POS'
        AND UPPER(BTRIM(COALESCE(v_actual.nombre_estado, ''))) <> 'PENDIENTE'
      )
      OR v_actual.id_estado = 10 THEN
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id', v_id,
        'motivo', 'La operacion ya no se encuentra en un estado pagable.'
      ));
    ELSIF v_actual.id_caja_cierre IS NOT NULL THEN
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id', v_id,
        'motivo', 'La operacion ya pertenece a un cierre de caja.'
      ));
    ELSIF v_ruta NOT IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay') THEN
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id', v_id,
        'motivo', 'La ruta de la operacion no es una ruta bancaria valida.'
      ));
    ELSIF v_actual.id_empresa_cuenta_salida IS NULL
       AND v_actual.id_empresa_cuenta_ingreso IS NULL THEN
      v_detalle := v_detalle || jsonb_build_array(jsonb_build_object(
        'id', v_id,
        'motivo', 'La operacion no tiene una cuenta operativa valida.'
      ));
    END IF;
  END LOOP;

  IF jsonb_array_length(v_detalle) > 0 THEN
    RETURN jsonb_build_object(
      'error', 'No se pudo procesar el lote completo.',
      'detalle', v_detalle
    );
  END IF;

  SELECT array_agg(ruta ORDER BY ruta)
  INTO v_rutas
  FROM (
    SELECT DISTINCT LOWER(BTRIM(COALESCE(op.ruta_destino, op.ruta_origen, ''))) AS ruta
    FROM public.tb_operacion_proceso op
    WHERE op.id = ANY(v_ids)
      AND NULLIF(BTRIM(COALESCE(op.ruta_destino, op.ruta_origen, '')), '') IS NOT NULL
  ) rutas;

  -- El lote ya valido todas las operaciones y cajas. Desde aqui se conservan
  -- los movimientos y saldos, pero se difiere el recalculo de KPI.
  PERFORM set_config('app.defer_kpi_sync', 'on', true);

  FOREACH v_id IN ARRAY v_ids LOOP
    v_result := public.f_patch_tb_operacion_proceso_pagado(
      p_id := v_id,
      p_id_estado := p_id_estado,
      p_nombre_estado := p_nombre_estado,
      p_id_usuario_gestor := p_id_usuario_gestor,
      p_nombre_usuario_gestor := p_nombre_usuario_gestor
    );

    IF v_result ? 'error' THEN
      RAISE EXCEPTION 'No se pudo pagar la operacion %: %', v_id, v_result->>'error';
    END IF;

    v_actualizadas := v_actualizadas || jsonb_build_array(v_result);
  END LOOP;

  PERFORM set_config('app.defer_kpi_sync', 'off', true);

  FOREACH v_ruta_sync IN ARRAY COALESCE(v_rutas, ARRAY[]::character varying[]) LOOP
    IF v_ruta_sync IN ('bcp', 'interbank', 'scotiabank', 'bbva', 'banbif') THEN
      FOR v_id_caja_sync IN
        SELECT DISTINCT oc.id_caja FROM public.tb_operacion_caja oc
        WHERE oc.id_operacion_proceso = ANY(v_ids) AND oc.id_caja_cierre IS NULL
        ORDER BY oc.id_caja
      LOOP
        PERFORM public.f_sync_tb_caja_operativa_despues_movimiento(v_id_caja_sync, p_id_usuario_gestor);
      END LOOP;
    ELSE
      PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(v_ruta_sync, p_id_usuario_gestor);
    END IF;
    PERFORM public.f_sync_tb_ruta_operacion_kpi_operacion(v_ruta_sync, p_id_usuario_gestor);
  END LOOP;

  RETURN jsonb_build_object(
    'cantidad_procesada', array_length(v_ids, 1),
    'operaciones_actualizadas', v_actualizadas,
    'detalle', '[]'::jsonb
  );
END;
$function$

CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_caja(p_id_caja bigint, p_tipo_origen character varying, p_tipo_movimiento character varying, p_id_operacion_caja_relacionada bigint DEFAULT NULL::bigint, p_id_operacion_proceso bigint DEFAULT NULL::bigint, p_id_codigo_servicio bigint DEFAULT NULL::bigint, p_nombre_codigo_servicio character varying DEFAULT NULL::character varying, p_dni_cliente character varying DEFAULT NULL::character varying, p_nombre_cliente character varying DEFAULT NULL::character varying, p_codigo_operacion character varying DEFAULT NULL::character varying, p_id_categoria_movimiento bigint DEFAULT NULL::bigint, p_nombre_categoria_movimiento character varying DEFAULT NULL::character varying, p_detalle character varying DEFAULT NULL::character varying, p_id_banco_tercero bigint DEFAULT NULL::bigint, p_nombre_banco_tercero character varying DEFAULT NULL::character varying, p_monto_ingreso numeric DEFAULT 0, p_monto_gasto numeric DEFAULT 0, p_monto_ganancia numeric DEFAULT 0, p_monto_salida numeric DEFAULT 0, p_flag_contabiliza_operacion boolean DEFAULT true, p_id_estado bigint DEFAULT NULL::bigint, p_id_usuario bigint DEFAULT NULL::bigint, p_nombre_usuario character varying DEFAULT NULL::character varying, p_tipo_facturacion character varying DEFAULT 'Boleta'::character varying)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_caja record;
  v_estado_id bigint;
  v_estado_nombre character varying;
  v_estado_retenido_id bigint;
  v_nombre_usuario character varying;
  v_saldo_anterior numeric;
  v_saldo_nuevo numeric;
  v_delta_ingresos numeric := 0;
  v_delta_ingresos_retenido numeric := 0;
  v_delta_total_recaudado numeric := 0;
  v_delta_gastos numeric := 0;
  v_delta_ganancia numeric := 0;
  v_delta_ganancia_retenido numeric := 0;
  v_delta_salida numeric := 0;
  v_delta_operaciones integer := 0;
  v_monto_requerido numeric := 0;
  v_new_id bigint;
BEGIN
  SELECT
    c.id,
    c.id_empresa,
    c.id_empresa_cuenta_bancaria,
    c.saldo_actual,
    e.nombre AS nombre_empresa,
    ecb.id_banco,
    b.nombre AS nombre_banco
  INTO v_caja
  FROM public.tb_caja_operativa c
  JOIN public.tb_empresa e ON e.id = c.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE c.id = p_id_caja
  LIMIT 1
  FOR UPDATE OF c NOWAIT;

  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La caja no existe.');
  END IF;

  IF p_id_estado IS NOT NULL THEN
    SELECT id, nombre INTO v_estado_id, v_estado_nombre
    FROM public.tb_estado
    WHERE id = p_id_estado
    LIMIT 1;
  ELSE
    SELECT id, nombre INTO v_estado_id, v_estado_nombre
    FROM public.tb_estado
    WHERE UPPER(BTRIM(nombre)) IN ('CONFIRMADO', 'PAGADO', 'PROCESADO', 'ACTIVO')
    ORDER BY CASE UPPER(BTRIM(nombre))
      WHEN 'CONFIRMADO' THEN 1
      WHEN 'PAGADO' THEN 2
      WHEN 'PROCESADO' THEN 3
      WHEN 'ACTIVO' THEN 4
      ELSE 5
    END
    LIMIT 1;
  END IF;

  IF v_estado_id IS NULL THEN
    RETURN jsonb_build_object('error', 'No se encontro un estado valido para registrar el movimiento de caja.');
  END IF;

  SELECT id INTO v_estado_retenido_id
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'RETENIDO'
  LIMIT 1;

  IF p_nombre_usuario IS NOT NULL THEN
    v_nombre_usuario := p_nombre_usuario;
  ELSIF p_id_usuario IS NOT NULL THEN
    SELECT nombre INTO v_nombre_usuario
    FROM public.tb_usuario
    WHERE id = p_id_usuario
    LIMIT 1;
  END IF;

  v_saldo_anterior := COALESCE(v_caja.saldo_actual, 0);

  IF UPPER(BTRIM(COALESCE(p_tipo_origen, ''))) = 'GASTO OPERACIONAL CIERRE' THEN
    v_monto_requerido := COALESCE(p_monto_salida, 0);
    v_saldo_nuevo := v_saldo_anterior - v_monto_requerido;
    v_delta_ingresos := 0;
    v_delta_ingresos_retenido := 0;
    v_delta_total_recaudado := 0;
    v_delta_gastos := 0;
    v_delta_ganancia := 0;
    v_delta_ganancia_retenido := 0;
    v_delta_salida := 0;
    ELSIF UPPER(p_tipo_movimiento) = 'INGRESO' THEN
      IF UPPER(BTRIM(COALESCE(p_tipo_origen, ''))) = 'EDICION SALDO INICIAL CAJA' THEN
        v_saldo_nuevo := v_saldo_anterior + COALESCE(p_monto_ingreso, 0);
      ELSIF v_estado_retenido_id IS NOT NULL AND v_estado_id = v_estado_retenido_id THEN
        v_saldo_nuevo := v_saldo_anterior;
        v_delta_ingresos_retenido := COALESCE(p_monto_ingreso, 0);
        v_delta_ganancia_retenido := COALESCE(p_monto_ganancia, 0);
      ELSE
        v_saldo_nuevo := v_saldo_anterior + COALESCE(p_monto_ingreso, 0);
        IF UPPER(BTRIM(COALESCE(p_tipo_origen, ''))) IN (
          'EFECTIVIZACION',
          'PAGO_DEUDA',
          'PAGO_DEUDA_DEVOLUCION',
          'PAGO_DEUDA_COMISION'
        )
        AND UPPER(BTRIM(COALESCE(p_tipo_origen, ''))) <> 'EDICION SALDO INICIAL CAJA' THEN
          v_delta_total_recaudado := COALESCE(p_monto_ingreso, 0);
          v_delta_ingresos := 0;
        ELSE
          v_delta_total_recaudado := 0;
          v_delta_ingresos := COALESCE(p_monto_ingreso, 0);
        END IF;
        v_delta_ganancia := COALESCE(p_monto_ganancia, 0);
      END IF;
    IF UPPER(BTRIM(COALESCE(p_tipo_origen, ''))) NOT IN ('GASTO OPERACIONAL CIERRE', 'EDICION SALDO INICIAL CAJA') THEN
      v_delta_gastos := COALESCE(p_monto_gasto, 0);
    END IF;
  ELSIF UPPER(p_tipo_movimiento) = 'SALIDA' THEN
    v_monto_requerido := COALESCE(p_monto_salida, 0);
    v_saldo_nuevo := v_saldo_anterior - v_monto_requerido;
    IF UPPER(BTRIM(COALESCE(p_tipo_origen, ''))) NOT IN ('GASTO OPERACIONAL CIERRE', 'EDICION SALDO INICIAL CAJA') THEN
      v_delta_gastos := COALESCE(p_monto_gasto, 0);
      v_delta_salida := COALESCE(p_monto_salida, 0);
    END IF;
  ELSE
    RETURN jsonb_build_object('error', 'tipo_movimiento debe ser INGRESO o SALIDA.');
  END IF;

  IF COALESCE(p_flag_contabiliza_operacion, true) THEN
    v_delta_operaciones := 1;
  END IF;

  INSERT INTO public.tb_operacion_caja (
    id_caja,
    id_operacion_caja_relacionada,
    id_operacion_proceso,
    tipo_origen,
    tipo_movimiento,
    id_codigo_servicio,
    nombre_codigo_servicio,
    dni_cliente,
    nombre_cliente,
    codigo_operacion,
    id_categoria_movimiento,
    nombre_categoria_movimiento,
    detalle,
    id_empresa,
    nombre_empresa,
    id_empresa_cuenta_bancaria,
    id_banco,
    nombre_banco,
    id_banco_tercero,
    nombre_banco_tercero,
    monto_ingreso,
    monto_gasto,
    monto_ganancia,
    monto_salida,
    flag_contabiliza_operacion,
    saldo_anterior,
    saldo_actual,
    id_estado,
    nombre_estado,
    id_usuario,
    nombre_usuario,
    tipo_facturacion
  )
  VALUES (
    p_id_caja,
    p_id_operacion_caja_relacionada,
    p_id_operacion_proceso,
    p_tipo_origen,
    UPPER(p_tipo_movimiento),
    p_id_codigo_servicio,
    p_nombre_codigo_servicio,
    p_dni_cliente,
    p_nombre_cliente,
    p_codigo_operacion,
    p_id_categoria_movimiento,
    p_nombre_categoria_movimiento,
    p_detalle,
    v_caja.id_empresa,
    v_caja.nombre_empresa,
    v_caja.id_empresa_cuenta_bancaria,
    v_caja.id_banco,
    v_caja.nombre_banco,
    p_id_banco_tercero,
    p_nombre_banco_tercero,
    COALESCE(p_monto_ingreso, 0),
    COALESCE(p_monto_gasto, 0),
    COALESCE(p_monto_ganancia, 0),
    COALESCE(p_monto_salida, 0),
    COALESCE(p_flag_contabiliza_operacion, true),
    v_saldo_anterior,
    v_saldo_nuevo,
    v_estado_id,
    v_estado_nombre,
    p_id_usuario,
    v_nombre_usuario,
    COALESCE(p_tipo_facturacion, 'Boleta')
  )
  RETURNING id INTO v_new_id;

  UPDATE public.tb_caja_operativa
  SET saldo_actual = v_saldo_nuevo,
      saldo_total = v_saldo_nuevo,
      total_recaudado = COALESCE(total_recaudado, 0) + v_delta_total_recaudado,
      ingresos = COALESCE(ingresos, 0) + v_delta_ingresos,
      ingresos_retenido = COALESCE(ingresos_retenido, 0) + v_delta_ingresos_retenido,
      gastos = COALESCE(gastos, 0) + v_delta_gastos,
      ganancia = COALESCE(ganancia, 0) + v_delta_ganancia,
      ganancia_retenido = COALESCE(ganancia_retenido, 0) + v_delta_ganancia_retenido,
      salida = COALESCE(salida, 0) + v_delta_salida,
      operaciones = COALESCE(operaciones, 0) + v_delta_operaciones,
      id_usuario = COALESCE(p_id_usuario, id_usuario)
  WHERE id = p_id_caja;

  -- Las cargas Excel difieren esta sincronizacion y la ejecutan una vez al final.
  IF current_setting('app.defer_kpi_sync', true) IS DISTINCT FROM 'on' THEN
    PERFORM public.f_sync_tb_caja_operativa_despues_movimiento(v_caja.id, p_id_usuario);
  END IF;

  RETURN (
    SELECT x
    FROM public.f_get_tb_operacion_caja(p_id := v_new_id) AS x
    LIMIT 1
  );
END;
$function$

CREATE OR REPLACE FUNCTION public.f_post_tb_operacion_caja_desde_proceso(p_id_operacion_proceso bigint, p_tipo_origen character varying DEFAULT 'EFECTIVIZACION'::character varying, p_tipo_movimiento character varying DEFAULT NULL::character varying, p_id_usuario bigint DEFAULT NULL::bigint, p_nombre_usuario character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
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
$function$

CREATE OR REPLACE FUNCTION public.f_sync_tb_ruta_operacion_kpi_operacion(p_ruta character varying, p_id_usuario bigint DEFAULT NULL::bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET statement_timeout TO '10min'
AS $function$
BEGIN
  RETURN public.f_sync_tb_ruta_operacion_kpi_operacion(p_ruta, p_id_usuario, true);
END;
$function$

CREATE OR REPLACE FUNCTION public.f_sync_tb_ruta_operacion_kpi_operacion(p_ruta character varying, p_id_usuario bigint, p_incluir_resultado boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_estado_activo_id bigint;
  v_result jsonb;
BEGIN
  IF COALESCE(p_ruta, '') = '' THEN
    RETURN NULL;
  END IF;

  -- Los importes de estos bancos se consultan en vivo. Mantener el camino
  -- antiguo solo para inicializar una ruta sin metadatos y rutas no migradas.
  IF p_ruta IN ('bcp', 'interbank', 'scotiabank', 'bbva', 'banbif')
     AND EXISTS (SELECT 1 FROM public.v_ruta_operacion_metadata m WHERE m.ruta = p_ruta) THEN
    IF p_incluir_resultado THEN
      SELECT to_jsonb(x) INTO v_result
      FROM public.f_get_tb_ruta_operacion_kpi(p_ruta := p_ruta) x LIMIT 1;
      RETURN v_result;
    END IF;
    RETURN NULL;
  END IF;

  -- HOTFIX 2026-10-20: coordinacion transaccional sin espera, compartida por ambos KPI.
  -- Si hay conflicto se aborta; nunca se omite la sincronizacion contable.
  IF NOT pg_catalog.pg_try_advisory_xact_lock(
    1096043344, pg_catalog.hashtext(pg_catalog.lower(pg_catalog.btrim(p_ruta)))
  ) THEN
    RAISE EXCEPTION USING ERRCODE = '55P03',
      MESSAGE = 'Otra operacion esta actualizando las cajas de esta ruta. Reintenta en unos segundos.';
  END IF;

  SELECT id
  INTO v_estado_activo_id
  FROM public.tb_estado
  WHERE UPPER(nombre) = 'ACTIVO'
  LIMIT 1;

  v_estado_activo_id := COALESCE(v_estado_activo_id, 1);

  INSERT INTO public.tb_ruta_operacion_kpi (
    ruta,
    id_estado,
    id_usuario
  )
  VALUES (
    p_ruta,
    v_estado_activo_id,
    p_id_usuario
  )
  ON CONFLICT (ruta) DO NOTHING;

  WITH totales AS (
    SELECT
      COALESCE(
        SUM(
          CASE
            WHEN public.f_get_tb_operacion_proceso_flag_pendiente_kpi(op.nombre_estado, op.flag_retenido)
              AND NOT EXISTS (
                SELECT 1
                FROM public.tb_operacion_caja oc_hist
                WHERE oc_hist.id_operacion_proceso = op.id
                  AND oc_hist.id_caja_cierre IS NOT NULL
                  AND UPPER(BTRIM(COALESCE(oc_hist.tipo_movimiento, ''))) = 'INGRESO'
              )
              AND NOT EXISTS (
                SELECT 1
                FROM public.tb_caja_operativa c_live
                JOIN public.tb_ruta_operacion_caja rc_live
                  ON rc_live.id_empresa = c_live.id_empresa
                 AND rc_live.id_empresa_cuenta_bancaria = c_live.id_empresa_cuenta_bancaria
                 AND rc_live.id_estado = v_estado_activo_id
                WHERE c_live.id_estado = v_estado_activo_id
                  AND rc_live.ruta = p_ruta
                  AND op.fecha_registro < c_live.fecha_apertura
                  AND (
                    (
                      op.id_empresa_ingreso = c_live.id_empresa
                      AND op.id_empresa_cuenta_ingreso = c_live.id_empresa_cuenta_bancaria
                    )
                    OR (
                      op.id_empresa_salida = c_live.id_empresa
                      AND op.id_empresa_cuenta_salida = c_live.id_empresa_cuenta_bancaria
                    )
                  )
              )
            THEN COALESCE(op.monto_transferencia_cliente, 0)
            ELSE 0
          END
        ),
        0
      ) AS pendiente_depositar,
      COUNT(*) FILTER (
        WHERE UPPER(COALESCE(op.tipo_servicio, '')) = 'EFECTIVIZACION'
          AND NOT (
            COALESCE(op.flag_retenido, false) = true
            AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
          )
      )::integer AS total_efectivizacion,
      COUNT(*) FILTER (
        WHERE UPPER(COALESCE(op.tipo_servicio, '')) = 'PAGO DEUDA'
      )::integer AS total_pago_deuda
    FROM public.tb_operacion_proceso op
    WHERE COALESCE(op.ruta_destino, op.ruta_origen) = p_ruta
      AND op.id_caja_cierre IS NULL
      AND COALESCE(op.id_estado, 0) <> 10
  )
  UPDATE public.tb_ruta_operacion_kpi k
  SET pendiente_depositar = t.pendiente_depositar,
      total_efectivizacion = t.total_efectivizacion,
      total_pago_deuda = t.total_pago_deuda,
      id_usuario = COALESCE(p_id_usuario, k.id_usuario)
  FROM totales t
  WHERE k.ruta = p_ruta;

  IF p_incluir_resultado THEN
    SELECT to_jsonb(x)
    INTO v_result
    FROM public.f_get_tb_ruta_operacion_kpi(p_ruta := p_ruta) AS x
    LIMIT 1;
  END IF;

  RETURN v_result;
END;
$function$
