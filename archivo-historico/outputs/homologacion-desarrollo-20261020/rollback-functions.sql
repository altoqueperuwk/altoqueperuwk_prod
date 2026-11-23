CREATE OR REPLACE FUNCTION public.f_sync_tb_ruta_operacion_kpi_operacion(p_ruta character varying, p_id_usuario bigint DEFAULT NULL::bigint)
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

  SELECT to_jsonb(x)
  INTO v_result
  FROM public.f_get_tb_ruta_operacion_kpi(p_ruta := p_ruta) AS x
  LIMIT 1;

  RETURN v_result;
END;
$function$

CREATE OR REPLACE FUNCTION public.f_sync_tb_ruta_operacion_kpi_caja(p_ruta character varying, p_id_usuario bigint DEFAULT NULL::bigint)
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

  UPDATE public.tb_caja_operativa c
  SET ingresos_retenido = COALESCE((
    SELECT SUM(op.monto_deposito_cliente)
    FROM public.tb_operacion_proceso op
    WHERE op.flag_retenido = true
      AND COALESCE(op.flag_fuera_horario, false) = false
      AND op.id_empresa_ingreso = c.id_empresa
      AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
      AND COALESCE(op.ruta_destino, op.ruta_origen) = p_ruta
      AND op.id_caja_cierre IS NULL
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_caja oc_hist
        WHERE oc_hist.id_operacion_proceso = op.id
          AND oc_hist.id_caja_cierre IS NOT NULL
          AND UPPER(BTRIM(COALESCE(oc_hist.tipo_movimiento, ''))) = 'INGRESO'
      )
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_ruta_operacion_caja rc_live
        WHERE rc_live.ruta = p_ruta
          AND rc_live.id_estado = v_estado_activo_id
          AND rc_live.id_empresa = c.id_empresa
          AND rc_live.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
          AND op.fecha_registro < c.fecha_apertura
      )
  ), 0)
  WHERE c.id_estado = v_estado_activo_id
    AND EXISTS (
      SELECT 1
      FROM public.tb_ruta_operacion_caja rc
      WHERE rc.ruta = p_ruta
        AND rc.id_estado = v_estado_activo_id
        AND rc.id_empresa = c.id_empresa
        AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
    );

   WITH operaciones_arrastre AS (
     SELECT DISTINCT oc.id_operacion_proceso
     FROM public.tb_operacion_caja oc
     WHERE oc.id_operacion_proceso IS NOT NULL
       AND oc.id_caja_cierre IS NOT NULL
       AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'

     UNION

     SELECT op.id
     FROM public.tb_operacion_proceso op
     WHERE op.id_caja_cierre IS NULL
       AND EXISTS (
         SELECT 1
         FROM public.tb_caja_operativa c
         JOIN public.tb_ruta_operacion_caja rc
           ON rc.id_empresa = c.id_empresa
          AND rc.id_empresa_cuenta_bancaria = c.id_empresa_cuenta_bancaria
          AND rc.id_estado = v_estado_activo_id
         WHERE c.id_estado = v_estado_activo_id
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
       AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
       AND COALESCE(op.ruta_destino, op.ruta_origen) = p_ruta
       AND NOT EXISTS (
         SELECT 1
         FROM operaciones_arrastre oa
         WHERE oa.id_operacion_proceso = op.id
       )
     GROUP BY op.id_empresa_ingreso, op.id_empresa_cuenta_ingreso
   ),
   ganancias_modalidad AS (
     SELECT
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
     WHERE LOWER(BTRIM(COALESCE(op.ruta_destino, op.ruta_origen, ''))) = LOWER(BTRIM(p_ruta))
       AND LOWER(BTRIM(p_ruta)) IN ('scotiabank', 'banbif')
       AND op.id_caja_cierre IS NULL
       AND op.fecha_pagado IS NOT NULL
       AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
       AND (
         (
           UPPER(BTRIM(COALESCE(op.nombre_tipo_deposito, ''))) IN ('MISMO DÍA', 'MISMO DIA')
           AND (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima')::date =
               (op.fecha_pagado AT TIME ZONE 'America/Lima')::date
         )
         OR (
           UPPER(BTRIM(COALESCE(op.nombre_tipo_deposito, ''))) IN ('DÍA SIGUIENTE', 'DIA SIGUIENTE')
           AND (op.fecha_deposito_cliente AT TIME ZONE 'America/Lima')::date =
               ((op.fecha_pagado AT TIME ZONE 'America/Lima')::date - 1)
         )
       )
       AND NOT EXISTS (
         SELECT 1
         FROM public.tb_operacion_caja oc_hist
         WHERE oc_hist.id_operacion_proceso = op.id
           AND oc_hist.id_caja_cierre IS NOT NULL
       )
     GROUP BY op.id_empresa_ingreso, op.id_empresa_cuenta_ingreso
   ),
   cajas_ruta AS (
    SELECT DISTINCT
      c.id,
      c.saldo_inicial,
      c.saldo_actual,
      COALESCE(c.total_recaudado, 0) AS total_recaudado,
      c.ingresos,
      COALESCE((
        SELECT SUM(op.monto_deposito_cliente)
        FROM public.tb_operacion_proceso op
        WHERE op.flag_retenido = true
          AND COALESCE(op.flag_fuera_horario, false) = false
          AND op.id_empresa_ingreso = c.id_empresa
          AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
          AND COALESCE(op.ruta_destino, op.ruta_origen) = p_ruta
          AND op.id_caja_cierre IS NULL
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
          AND NOT EXISTS (
            SELECT 1
            FROM operaciones_arrastre oa
            WHERE oa.id_operacion_proceso = op.id
          )
      ), 0) AS ingresos_retenido,
      COALESCE((
        SELECT SUM(op.monto_deposito_cliente)
        FROM public.tb_operacion_proceso op
        WHERE op.flag_fuera_horario = true
          AND COALESCE(op.flag_retenido, false) = false
          AND op.id_empresa_ingreso = c.id_empresa
          AND op.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
          AND COALESCE(op.ruta_destino, op.ruta_origen) = p_ruta
          AND op.id_caja_cierre IS NULL
          AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
          AND NOT EXISTS (
            SELECT 1
            FROM operaciones_arrastre oa
            WHERE oa.id_operacion_proceso = op.id
          )
      ), 0) AS fuera_horario,
       c.gastos + COALESCE(fh.gastos_operacionales, 0) AS gastos,
       CASE
         WHEN LOWER(BTRIM(p_ruta)) IN ('scotiabank', 'banbif')
           THEN COALESCE(gm.ganancias, 0)
         ELSE c.ganancia + COALESCE(fh.ganancias, 0)
       END AS ganancia,
       CASE
         WHEN LOWER(BTRIM(p_ruta)) IN ('scotiabank', 'banbif') THEN 0
         ELSE c.ganancia_retenido
       END AS ganancia_retenido,
      c.salida
    FROM public.tb_ruta_operacion_caja rc
    JOIN public.tb_caja_operativa c
      ON c.id_empresa = rc.id_empresa
     AND c.id_empresa_cuenta_bancaria = rc.id_empresa_cuenta_bancaria
    LEFT JOIN fuera_horario_financieros fh
      ON fh.id_empresa_ingreso = c.id_empresa
     AND fh.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
    LEFT JOIN ganancias_modalidad gm
      ON gm.id_empresa_ingreso = c.id_empresa
     AND gm.id_empresa_cuenta_ingreso = c.id_empresa_cuenta_bancaria
    WHERE rc.ruta = p_ruta
      AND rc.id_estado = v_estado_activo_id
      AND c.id_estado = v_estado_activo_id
  ),
  ingresos_movimientos AS (
    SELECT COALESCE(SUM(COALESCE(oc.monto_ingreso, 0)), 0) AS ingresos
    FROM cajas_ruta cr
    JOIN public.tb_operacion_caja oc ON oc.id_caja = cr.id
    LEFT JOIN public.tb_operacion_proceso op ON op.id = oc.id_operacion_proceso
    WHERE oc.id_caja_cierre IS NULL
      AND UPPER(BTRIM(COALESCE(oc.tipo_movimiento, ''))) = 'INGRESO'
      AND UPPER(BTRIM(COALESCE(oc.nombre_estado, ''))) <> 'RETENIDO'
      AND COALESCE(op.flag_retenido, false) = false
      AND COALESCE(op.flag_fuera_horario, false) = false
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
  ),
  recaudacion_movimientos AS (
    SELECT
      cr.id,
      COALESCE(SUM(COALESCE(oc.monto_ingreso, 0)), 0) AS total_recaudado
    FROM cajas_ruta cr
    JOIN public.tb_operacion_caja oc ON oc.id_caja = cr.id
    LEFT JOIN public.tb_operacion_proceso op ON op.id = oc.id_operacion_proceso
    WHERE oc.id_caja_cierre IS NULL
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
    GROUP BY cr.id
  ),
  totales AS (
    SELECT
      COALESCE(SUM(cr.saldo_inicial), 0) AS caja_inicial,
      COALESCE(SUM(cr.saldo_actual), 0) AS caja_actual,
      COALESCE(SUM(COALESCE(rm.total_recaudado, 0)), 0) AS total_recaudado,
      COALESCE((SELECT im.ingresos FROM ingresos_movimientos im), 0) AS ingresos,
      COALESCE(SUM(cr.salida), 0) AS salidas,
      COALESCE(SUM(cr.gastos), 0) AS gastos_operacionales,
      -- La ganancia retenida sigue siendo ganancia generada y debe permanecer
      -- visible en el KPI mientras espera su liberacion.
      COALESCE(SUM(COALESCE(cr.ganancia, 0) + COALESCE(cr.ganancia_retenido, 0)), 0) AS ganancias,
      COALESCE(SUM(cr.ingresos_retenido), 0) AS ingresos_retenidos,
      COALESCE(SUM(cr.fuera_horario), 0) AS fuera_horario
    FROM cajas_ruta cr
    LEFT JOIN recaudacion_movimientos rm ON rm.id = cr.id
  )
  UPDATE public.tb_ruta_operacion_kpi k
  SET caja_inicial = t.caja_inicial,
      caja_actual = t.caja_actual,
      total_recaudado = t.total_recaudado,
      ingresos = t.ingresos,
      salidas = t.salidas,
      gastos_operacionales = t.gastos_operacionales,
      ganancias = t.ganancias,
      ingresos_retenidos = t.ingresos_retenidos,
      fuera_horario = t.fuera_horario,
      id_usuario = COALESCE(p_id_usuario, k.id_usuario)
  FROM totales t
  WHERE k.ruta = p_ruta;

  SELECT to_jsonb(x)
  INTO v_result
  FROM public.f_get_tb_ruta_operacion_kpi(p_ruta := p_ruta) AS x
  LIMIT 1;

  RETURN v_result;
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
  FOR UPDATE;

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
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(rc.ruta, p_id_usuario)
    FROM public.tb_ruta_operacion_caja rc
    WHERE rc.id_empresa = v_caja.id_empresa
      AND rc.id_empresa_cuenta_bancaria = v_caja.id_empresa_cuenta_bancaria
      AND rc.id_estado = 1;
  END IF;

  RETURN (
    SELECT x
    FROM public.f_get_tb_operacion_caja(p_id := v_new_id) AS x
    LIMIT 1
  );
END;
$function$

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
  FOR UPDATE;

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
    PERFORM public.f_sync_tb_ruta_operacion_kpi_caja(rc.ruta, p_id_usuario)
    FROM public.tb_ruta_operacion_caja rc
    WHERE rc.id_empresa = v_caja.id_empresa
      AND rc.id_empresa_cuenta_bancaria = v_caja.id_empresa_cuenta_bancaria
      AND rc.id_estado = 1;
  END IF;

  RETURN v_saldo_nuevo;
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
