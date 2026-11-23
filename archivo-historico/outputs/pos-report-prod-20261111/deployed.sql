CREATE OR REPLACE FUNCTION public.f_get_reporte_cierre(p_id_caja bigint, p_id_empresa bigint DEFAULT NULL::bigint, p_ruta character varying DEFAULT NULL::character varying, p_id_caja_cierre bigint DEFAULT NULL::bigint, p_fecha_cierre date DEFAULT NULL::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  v_caja record;
  v_ruta character varying;
  v_nombre_empresa character varying;
  v_nombre_banco character varying;
  v_result jsonb;
  v_efectivizacion jsonb;
  v_efectivizacion_todas jsonb;
  v_efectivizacion_pendientes jsonb;
  v_derivados jsonb;
  v_derivados_todos jsonb;
  v_derivados_pendientes jsonb;
  v_pago_deuda jsonb;
  v_pago_deuda_todos jsonb;
  v_pago_deuda_pendientes jsonb;
  v_pos jsonb;
  v_pos_todas jsonb;
  v_pos_pendientes jsonb;
  v_movimientos jsonb;
  v_retenciones jsonb;
  v_retenciones_pagadas jsonb;
  v_retenciones_pendientes jsonb;
  v_kpi jsonb;
  v_safetypay_kpi jsonb;
  v_fecha_cierre_ts timestamp with time zone;
  v_cierre_id bigint;
  v_reporte_desde timestamp with time zone;
  v_reporte_hasta timestamp with time zone;
BEGIN
  SELECT *
  INTO v_caja
  FROM public.tb_caja_operativa
  WHERE id = p_id_caja
  LIMIT 1;

  IF v_caja.id IS NULL THEN
    RETURN jsonb_build_object('error', 'La caja no existe.');
  END IF;

  SELECT rc.ruta, e.nombre, b.nombre
  INTO v_ruta, v_nombre_empresa, v_nombre_banco
  FROM public.tb_ruta_operacion_caja rc
  JOIN public.tb_empresa e ON e.id = v_caja.id_empresa
  JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = v_caja.id_empresa_cuenta_bancaria
  JOIN public.tb_banco b ON b.id = ecb.id_banco
  WHERE rc.id_empresa = v_caja.id_empresa
    AND rc.id_empresa_cuenta_bancaria = v_caja.id_empresa_cuenta_bancaria
  LIMIT 1;

  v_ruta := COALESCE(p_ruta, v_ruta);

  SELECT id, fecha_cierre
  INTO v_cierre_id, v_fecha_cierre_ts
  FROM public.tb_caja_operativa_cierre
  WHERE (p_id_caja_cierre IS NOT NULL AND id = p_id_caja_cierre)
     OR (
       p_id_caja_cierre IS NULL
       AND id_caja = p_id_caja
       AND (fecha_cierre AT TIME ZONE 'America/Lima')::date = p_fecha_cierre
     )
  ORDER BY fecha_cierre DESC
  LIMIT 1;

  IF v_cierre_id IS NOT NULL THEN
    v_reporte_desde := (
      COALESCE(p_fecha_cierre, (v_fecha_cierre_ts AT TIME ZONE 'America/Lima')::date)::timestamp
      AT TIME ZONE 'America/Lima'
    );
    v_reporte_hasta := v_reporte_desde + interval '1 day' - interval '1 microsecond';
  END IF;

  -- EFECTIVIZACION: la bandeja unificada es la fuente de filas para evitar
  -- mezclar operaciones de otros cierres. Se conserva el calculo historico
  -- de gastos y ganancias del reporte.
  SELECT COALESCE(jsonb_agg(x ORDER BY operacion), '[]'::jsonb)
  INTO v_efectivizacion_todas
  FROM (
    SELECT
      op.tipo_facturacion AS facturacion,
      op.codigo_operacion_deposito_cliente AS operacion,
      op.dni_cliente AS dni,
      op.nombre_comunidad AS comunidad,
      COALESCE(op.monto_deposito_cliente, 0) AS deposito,
      COALESCE(op.comision_servicio, 0) AS porcentaje_comision,
      COALESCE(op.resultado_comision_servicio, 0) AS soles_comision,
      CASE
        WHEN COALESCE(caja.movimientos, 0) > 0 THEN COALESCE(caja.monto_gasto, 0)
        WHEN UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) IN ('DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO') THEN 0
        ELSE COALESCE(op.resultado_comision_banco_ingreso, 0)
          + CASE
              WHEN UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'PAGADO'
               AND (
                 v_cierre_id IS NULL
                 OR op.id_caja_cierre_salida = v_cierre_id
                 OR (op.id_caja_cierre = v_cierre_id AND op.id_caja_cierre_ingreso IS NULL)
               )
              THEN COALESCE(op.resultado_comision_banco_salida, 0)
              ELSE 0
            END
      END AS gastos,
      CASE
        WHEN COALESCE(caja.movimientos, 0) > 0 THEN COALESCE(caja.monto_ganancia, 0)
        WHEN UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) IN ('DIRECTO_CAJA', 'RETORNO', 'RETORNO_DIRECTO') THEN 0
        ELSE COALESCE(op.monto_deposito_cliente, 0)
          - COALESCE(op.monto_transferencia_cliente, 0)
          - COALESCE(op.resultado_comision_banco_ingreso, 0)
          - COALESCE(op.resultado_comision_banco_salida, 0)
      END AS ganancia,
      CASE
        WHEN op.flag_derivado = true
         AND op.id_empresa_salida_origen = v_caja.id_empresa
         AND op.id_empresa_cuenta_salida_origen = v_caja.id_empresa_cuenta_bancaria
         AND LOWER(COALESCE(p_ruta, v_ruta)) <> 'safetypay'
        THEN 0
        ELSE COALESCE(op.monto_transferencia_cliente, 0)
      END AS transferencia,
      CASE
        WHEN op.flag_derivado = true
         AND op.id_empresa_salida_origen = v_caja.id_empresa
         AND op.id_empresa_cuenta_salida_origen = v_caja.id_empresa_cuenta_bancaria
        THEN COALESCE(op.nombre_empresa_salida, v_nombre_empresa)
        ELSE COALESCE(op.nombre_empresa_ingreso, v_nombre_empresa)
      END AS empresa,
      CASE
        WHEN op.flag_derivado = true
         AND op.id_empresa_salida_origen = v_caja.id_empresa
         AND op.id_empresa_cuenta_salida_origen = v_caja.id_empresa_cuenta_bancaria
        THEN COALESCE(op.nombre_banco_empresa_cuenta_salida, v_nombre_banco)
        ELSE COALESCE(op.nombre_banco_empresa_cuenta_ingreso, v_nombre_banco)
      END AS cuenta,
      CASE
        WHEN op.flag_derivado = true
         AND op.id_empresa_salida_origen = v_caja.id_empresa
         AND op.id_empresa_cuenta_salida_origen = v_caja.id_empresa_cuenta_bancaria
        THEN COALESCE(op.nombre_empresa_salida_origen, op.nombre_empresa_salida, v_nombre_empresa)
        ELSE NULL
      END AS empresa_derivada,
      CASE
        WHEN op.flag_derivado = true
         AND op.id_empresa_salida_origen = v_caja.id_empresa
         AND op.id_empresa_cuenta_salida_origen = v_caja.id_empresa_cuenta_bancaria
        THEN COALESCE(op.nombre_banco_empresa_cuenta_salida_origen, op.nombre_banco_empresa_cuenta_salida, v_nombre_banco)
        ELSE NULL
      END AS cuenta_derivada,
      (
        op.flag_derivado = true
        AND op.id_empresa_salida_origen = v_caja.id_empresa
        AND op.id_empresa_cuenta_salida_origen = v_caja.id_empresa_cuenta_bancaria
      ) AS derivada_congelada,
      COALESCE(op.flag_fuera_horario, false) AS fuera_horario,
      op.nombre_estado AS estado,
      op.fecha_deposito_cliente AS fecha
    FROM public.f_get_tb_operacion_bandeja_unificada(
      p_tab := 'UNIFICADO',
      p_ruta := COALESCE(p_ruta, v_ruta),
      p_id_empresa := p_id_empresa,
      p_id_empresa_cuenta_bancaria := v_caja.id_empresa_cuenta_bancaria,
      p_filtro_estado := 'TODOS',
      p_fecha_caja_cierre_desde := v_reporte_desde,
      p_fecha_caja_cierre_hasta := v_reporte_hasta
    ) AS unified(operation_json)
    JOIN public.tb_operacion_proceso op
      ON op.id = NULLIF(unified.operation_json->>'id', '')::bigint
    LEFT JOIN LATERAL (
      SELECT
        COUNT(oc.id) AS movimientos,
        SUM(COALESCE(oc.monto_gasto, 0)) AS monto_gasto,
        SUM(COALESCE(oc.monto_ganancia, 0)) AS monto_ganancia
      FROM public.tb_operacion_caja oc
      WHERE oc.id_operacion_proceso = op.id
        AND UPPER(COALESCE(oc.tipo_origen, '')) <> 'PAGO_DEUDA_COMISION'
    ) caja ON true
    WHERE UPPER(COALESCE(op.tipo_servicio, '')) = 'EFECTIVIZACION'
      AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) <> 'DIRECTO_CAJA'
      -- Una derivacion recibida pertenece al bloque de Derivados atendidos.
      -- En rutas compartidas, empresa y cuenta determinan si fue enviada.
      AND (
        COALESCE(op.flag_derivado, false) = false
        OR (
          op.id_empresa_salida_origen = v_caja.id_empresa
          AND op.id_empresa_cuenta_salida_origen = v_caja.id_empresa_cuenta_bancaria
        )
      )
      AND (
        v_cierre_id IS NULL
        OR op.id_caja_cierre = v_cierre_id
        OR op.id_caja_cierre_ingreso = v_cierre_id
        OR op.id_caja_cierre_salida = v_cierre_id
      )
  ) x;

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'operacion'), '[]'::jsonb)
  INTO v_efectivizacion
  FROM jsonb_array_elements(v_efectivizacion_todas) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) = 'PAGADO';

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'operacion'), '[]'::jsonb)
  INTO v_efectivizacion_pendientes
  FROM jsonb_array_elements(v_efectivizacion_todas) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) <> 'PAGADO';

  -- DERIVADOS: operaciones que la ruta actual debe atender
  SELECT COALESCE(jsonb_agg(x ORDER BY operacion), '[]'::jsonb)
  INTO v_derivados_todos
  FROM (
    SELECT
      op.tipo_facturacion AS facturacion,
      op.ruta_origen AS derivo,
      op.codigo_operacion_deposito_cliente AS operacion,
      op.dni_cliente AS dni,
      op.nombre_comunidad AS comunidad,
      op.nombre_banco_empresa_cuenta_salida AS cuenta_cliente,
      COALESCE(
        op.nombre_empresa_salida_origen,
        op.nombre_empresa_ingreso,
        v_nombre_empresa
      ) AS empresa,
      COALESCE(
        op.nombre_banco_empresa_cuenta_salida_origen,
        op.nombre_banco_empresa_cuenta_ingreso,
        op.nombre_banco_empresa_cuenta_salida,
        v_nombre_banco
      ) AS cuenta,
      COALESCE(op.monto_deposito_cliente, 0) AS monto,
      COALESCE(op.resultado_comision_servicio, 0) AS soles_comision,
      COALESCE(op.comision_servicio, 0) AS porcentaje_comision,
      COALESCE(op.monto_transferencia_cliente, 0) AS transferencia,
      COALESCE(op.flag_fuera_horario, false) AS fuera_horario,
      op.nombre_estado AS estado,
      op.fecha_deposito_cliente AS fecha
    FROM public.tb_operacion_proceso op
    WHERE UPPER(COALESCE(op.tipo_servicio, '')) = 'EFECTIVIZACION'
      AND op.id_estado <> 10
      AND op.flag_derivado = true
      AND LOWER(COALESCE(op.ruta_destino, '')) = LOWER(COALESCE(p_ruta, v_ruta))
      AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
      AND (v_caja.id_empresa_cuenta_bancaria IS NULL OR op.id_empresa_cuenta_salida = v_caja.id_empresa_cuenta_bancaria)
      AND (
        (p_fecha_cierre IS NULL
          AND op.id_caja_cierre IS NULL
          AND op.id_caja_cierre_ingreso IS NULL
          AND op.id_caja_cierre_salida IS NULL)
        OR (v_cierre_id IS NOT NULL AND (
          op.id_caja_cierre_ingreso = v_cierre_id
          OR op.id_caja_cierre_salida = v_cierre_id
          OR op.id_caja_cierre = v_cierre_id
          OR op.id_caja_cierre IN (
          SELECT id FROM public.tb_caja_operativa_cierre
          WHERE id_caja = p_id_caja
            AND (fecha_cierre AT TIME ZONE 'America/Lima')::date = p_fecha_cierre
          )
        ))
      )
  ) x;

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'operacion'), '[]'::jsonb)
  INTO v_derivados
  FROM jsonb_array_elements(v_derivados_todos) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) = 'PAGADO';

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'operacion'), '[]'::jsonb)
  INTO v_derivados_pendientes
  FROM jsonb_array_elements(v_derivados_todos) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) <> 'PAGADO';

  -- PAGO DEUDA: operaciones de tipo pago deuda
  SELECT COALESCE(jsonb_agg(x ORDER BY operacion), '[]'::jsonb)
  INTO v_pago_deuda_todos
  FROM (
    SELECT
      op.codigo_operacion_deposito_cliente AS operacion,
      raiz.id AS id_operacion_solicitud,
      CASE WHEN UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'BANCO' THEN op.id END AS id_operacion_banco,
      raiz.codigo_operacion_deposito_cliente AS codigo_operacion_solicitud,
      CASE WHEN UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'BANCO' THEN op.codigo_operacion_deposito_cliente END AS codigo_operacion_banco,
      pago_retorno.ids_operacion_retorno,
      pago_retorno.codigos_operacion_retorno,
      comision.id AS id_movimiento_comision,
      comision.codigo_operacion AS codigo_operacion_comision,
      op.tipo_flujo_pago_deuda AS flujo,
      CASE
        WHEN comision.id IS NOT NULL THEN 4
        WHEN UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'RETORNO_DIRECTO' THEN 3
        WHEN (
          op.id_operacion_match IS NOT NULL
          OR COALESCE(op.monto_devuelto, 0) >= COALESCE(op.monto_deposito_cliente, 0)
          OR pago_retorno.monto_devolucion >= COALESCE(op.monto_deposito_cliente, 0)
        ) AND UPPER(COALESCE(op.nombre_estado, '')) IN ('PROCESADO', 'PAGADO') THEN 3
        WHEN UPPER(COALESCE(op.nombre_estado, '')) IN ('PROCESADO', 'PAGADO') THEN 2
        ELSE 1
      END AS paso_actual,
      raiz.id_caja_cierre_ingreso AS id_caja_cierre_ingreso_solicitud,
      op.id_caja_cierre_salida,
      COALESCE(op.fecha_caja_cierre, raiz.fecha_caja_cierre) AS fecha_caja_cierre,
      op.dni_cliente AS dni,
      op.nombre_empresa_salida AS empresa_salida,
      op.nombre_banco_empresa_cuenta_salida AS cuenta_salida,
      COALESCE(op.monto_transferencia_cliente, op.monto_deposito_cliente, 0) AS monto_transferencia,
      COALESCE(op.monto_transferencia_cliente, op.monto_deposito_cliente, 0) AS transferencia,
      COALESCE(pago_retorno.nombre_empresa_ingreso, op.nombre_empresa_ingreso) AS empresa_ingreso,
      COALESCE(pago_retorno.nombre_banco_empresa_cuenta_ingreso, op.nombre_banco_empresa_cuenta_ingreso) AS cuenta_ingreso,
      COALESCE(pago_retorno.monto_devolucion, op.monto_devuelto, 0) AS deposito,
      COALESCE(op.comision_servicio, 0) AS porcentaje_comision,
      COALESCE(op.resultado_comision_servicio, 0) AS soles_comision,
      COALESCE(op.flag_fuera_horario, false) AS fuera_horario,
      op.nombre_estado AS estado,
      COALESCE(op.fecha_pagado, op.fecha_registro) AS fecha
    FROM public.tb_operacion_proceso op
    LEFT JOIN public.tb_operacion_proceso raiz
      ON raiz.id = COALESCE(op.id_operacion_padre, op.id)
     AND UPPER(COALESCE(raiz.tipo_flujo_pago_deuda, '')) = 'SOLICITUD'
    LEFT JOIN LATERAL (
      SELECT
        (ARRAY_AGG(r.nombre_empresa_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS nombre_empresa_ingreso,
        (ARRAY_AGG(r.nombre_banco_empresa_cuenta_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS nombre_banco_empresa_cuenta_ingreso,
        SUM(COALESCE(r.monto_deposito_cliente, r.monto_transferencia_cliente, 0)) AS monto_devolucion,
        ARRAY_AGG(r.id ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id) AS ids_operacion_retorno,
        STRING_AGG(NULLIF(BTRIM(COALESCE(r.codigo_operacion_deposito_cliente, '')), ''), E'\n' ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id) AS codigos_operacion_retorno
      FROM public.tb_operacion_proceso r
      WHERE UPPER(COALESCE(r.tipo_flujo_pago_deuda, '')) IN ('RETORNO', 'RETORNO_DIRECTO')
        AND (
          r.id = op.id_operacion_match
          OR r.id_operacion_match = op.id
          OR r.id_operacion_padre = op.id
        )
    ) pago_retorno ON true
    LEFT JOIN LATERAL (
      SELECT c.id, c.id_caja_cierre, c.codigo_operacion
      FROM public.tb_operacion_caja c
      WHERE c.id_operacion_proceso = COALESCE(raiz.id, op.id)
        AND UPPER(BTRIM(COALESCE(c.tipo_origen, ''))) = 'PAGO_DEUDA_COMISION'
      ORDER BY c.id DESC
      LIMIT 1
    ) comision ON true
    WHERE UPPER(COALESCE(op.tipo_servicio, '')) = 'PAGO DEUDA'
      AND COALESCE(op.flag_retenido, false) = false
      AND UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) <> 'RETORNO'
      AND (
        UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'BANCO'
        OR UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'RETORNO_DIRECTO'
        OR NOT EXISTS (
          SELECT 1
          FROM public.tb_operacion_proceso banco
          WHERE banco.id_operacion_padre = COALESCE(raiz.id, op.id)
            AND UPPER(COALESCE(banco.tipo_flujo_pago_deuda, '')) = 'BANCO'
        )
      )
      AND (p_fecha_cierre IS NOT NULL OR p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
      AND (
        v_caja.id_empresa_cuenta_bancaria IS NULL
        OR p_fecha_cierre IS NOT NULL
        OR op.id_empresa_cuenta_salida = v_caja.id_empresa_cuenta_bancaria
      )
      AND (p_fecha_cierre IS NOT NULL OR p_ruta IS NULL OR op.ruta_destino = p_ruta)
      AND (
        (p_fecha_cierre IS NULL
          AND op.id_caja_cierre IS NULL
          AND op.id_caja_cierre_ingreso IS NULL
          AND op.id_caja_cierre_salida IS NULL)
        OR (v_cierre_id IS NOT NULL AND (
          op.id_caja_cierre_ingreso = v_cierre_id
          OR op.id_caja_cierre_salida = v_cierre_id
          OR op.id_caja_cierre = v_cierre_id
          OR op.id_caja_cierre IN (
          SELECT id FROM public.tb_caja_operativa_cierre
          WHERE id_caja = p_id_caja
            AND (fecha_cierre AT TIME ZONE 'America/Lima')::date = p_fecha_cierre
          )
          OR raiz.id_caja_cierre_ingreso = v_cierre_id
          OR raiz.id_caja_cierre_salida = v_cierre_id
          OR raiz.id_caja_cierre = v_cierre_id
          OR comision.id_caja_cierre = v_cierre_id
          OR EXISTS (
            SELECT 1
            FROM public.tb_operacion_proceso r
            WHERE UPPER(COALESCE(r.tipo_flujo_pago_deuda, '')) IN ('RETORNO', 'RETORNO_DIRECTO')
              AND (
                r.id = op.id_operacion_match
                OR r.id_operacion_match = op.id
                OR r.id_operacion_padre = op.id
              )
              AND (
                r.id_caja_cierre = v_cierre_id
                OR r.id_caja_cierre_ingreso = v_cierre_id
                OR r.id_caja_cierre_salida = v_cierre_id
              )
          )
        ))
      )
  ) x;

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'operacion'), '[]'::jsonb)
  INTO v_pago_deuda
  FROM jsonb_array_elements(v_pago_deuda_todos) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) = 'PAGADO';

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'operacion'), '[]'::jsonb)
  INTO v_pago_deuda_pendientes
  FROM jsonb_array_elements(v_pago_deuda_todos) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) <> 'PAGADO';

  -- POS: operaciones originadas en POS y atendidas por la caja/ruta bancaria
  SELECT COALESCE(jsonb_agg(x ORDER BY operacion), '[]'::jsonb)
  INTO v_pos_todas
  FROM (
    SELECT
      op.codigo_operacion_deposito_cliente AS operacion,
      op.nombre_pos,
      op.nombre_empresa_pos,
      op.dni_cliente AS dni,
      op.nombre_empresa_salida AS empresa,
      op.nombre_banco_empresa_cuenta_salida AS cuenta,
      COALESCE(op.monto_deposito_cliente, 0) AS deposito,
      COALESCE(op.comision_servicio, 0) AS porcentaje_comision,
      COALESCE(op.resultado_comision_servicio, 0) AS soles_comision,
      COALESCE(op.monto_transferencia_cliente, 0) AS transferencia,
      COALESCE(op.flag_fuera_horario, false) AS fuera_horario,
      op.nombre_estado AS estado,
      COALESCE(op.fecha_deposito_cliente, op.fecha_registro) AS fecha
    FROM public.tb_operacion_proceso op
    WHERE LOWER(COALESCE(op.ruta_origen, '')) = 'pos'
      AND op.id_estado <> 10
      AND (p_ruta IS NULL OR op.ruta_destino = p_ruta)
      AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
      AND (
        v_caja.id_empresa_cuenta_bancaria IS NULL
        OR op.id_empresa_cuenta_salida = v_caja.id_empresa_cuenta_bancaria
      )
      AND (
        (p_fecha_cierre IS NULL AND op.id_caja_cierre IS NULL)
        OR (v_cierre_id IS NOT NULL AND (
          op.id_caja_cierre_ingreso = v_cierre_id
          OR op.id_caja_cierre_salida = v_cierre_id
          OR op.id_caja_cierre IN (
          SELECT id FROM public.tb_caja_operativa_cierre
          WHERE id_caja = p_id_caja
            AND (fecha_cierre AT TIME ZONE 'America/Lima')::date = p_fecha_cierre
          )
        ))
      )
  ) x;

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'operacion'), '[]'::jsonb)
  INTO v_pos
  FROM jsonb_array_elements(v_pos_todas) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) = 'PAGADO';

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'operacion'), '[]'::jsonb)
  INTO v_pos_pendientes
  FROM jsonb_array_elements(v_pos_todas) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) <> 'PAGADO';

  -- MOVIMIENTOS: solo devolucion de pago deuda, otros y movimiento saldo
  SELECT COALESCE(jsonb_agg(x ORDER BY fecha_registro), '[]'::jsonb)
  INTO v_movimientos
  FROM (
    SELECT
      oc.tipo_origen,
      oc.tipo_movimiento,
      oc.dni_cliente,
      oc.codigo_operacion,
      oc.monto_ingreso,
      oc.monto_salida,
      oc.monto_gasto,
      oc.monto_ganancia,
      oc.detalle,
      oc.tipo_facturacion,
      oc.nombre_empresa,
      oc.nombre_banco,
      oc.nombre_empresa_contraparte,
      oc.nombre_banco_contraparte,
      related.nombre_empresa AS nombre_empresa_relacionada,
      related.nombre_banco AS nombre_banco_relacionada,
      oc.fecha_registro
    FROM public.tb_operacion_caja oc
    LEFT JOIN public.tb_operacion_caja related
      ON related.id = oc.id_operacion_caja_relacionada
    WHERE oc.id_caja = p_id_caja
      AND REPLACE(UPPER(COALESCE(oc.tipo_origen, '')), '_', ' ') IN (
        'PAGO DEUDA COMISION',
        'OTROS',
        'TRANSFERENCIA INTERNA',
        'GASTO OPERACIONAL CIERRE'
      )
      AND UPPER(COALESCE(oc.nombre_estado, '')) <> 'RETENIDO'
      AND (
        (p_fecha_cierre IS NULL AND oc.id_caja_cierre IS NULL)
        OR (v_fecha_cierre_ts IS NOT NULL AND oc.id_caja_cierre IN (
          SELECT id FROM public.tb_caja_operativa_cierre
          WHERE id_caja = p_id_caja
            AND (fecha_cierre AT TIME ZONE 'America/Lima')::date = p_fecha_cierre
        ))
      )

    UNION ALL

    SELECT
      'DIRECTO_CAJA'::character varying AS tipo_origen,
      'INGRESO'::character varying AS tipo_movimiento,
      op.dni_cliente,
      op.codigo_operacion_deposito_cliente AS codigo_operacion,
      COALESCE(op.monto_deposito_cliente, 0) AS monto_ingreso,
      0::numeric AS monto_salida,
      0::numeric AS monto_gasto,
      0::numeric AS monto_ganancia,
      'Ingreso directo a caja'::character varying AS detalle,
      op.tipo_facturacion,
      e.nombre AS nombre_empresa,
      b.nombre AS nombre_banco,
      NULL::character varying AS nombre_empresa_contraparte,
      NULL::character varying AS nombre_banco_contraparte,
      NULL::character varying AS nombre_empresa_relacionada,
      NULL::character varying AS nombre_banco_relacionada,
      op.fecha_registro
    FROM public.tb_operacion_proceso op
    JOIN public.tb_caja_operativa c
      ON c.id_empresa = op.id_empresa_ingreso
     AND c.id_empresa_cuenta_bancaria = op.id_empresa_cuenta_ingreso
    JOIN public.tb_empresa e ON e.id = c.id_empresa
    JOIN public.tb_empresa_cuenta_bancaria ecb ON ecb.id = c.id_empresa_cuenta_bancaria
    JOIN public.tb_banco b ON b.id = ecb.id_banco
    WHERE c.id = p_id_caja
      AND UPPER(BTRIM(COALESCE(op.tipo_flujo_pago_deuda, ''))) = 'DIRECTO_CAJA'
      AND UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) <> 'ELIMINADO'
      AND NOT EXISTS (
        SELECT 1
        FROM public.tb_operacion_caja legacy
        WHERE legacy.id_operacion_proceso = op.id
      )
      AND (
        (p_fecha_cierre IS NULL AND p_id_caja_cierre IS NULL AND COALESCE(op.id_caja_cierre, op.id_caja_cierre_ingreso, op.id_caja_cierre_salida) IS NULL)
        OR (
          v_cierre_id IS NOT NULL
          AND COALESCE(op.id_caja_cierre, op.id_caja_cierre_ingreso, op.id_caja_cierre_salida) = v_cierre_id
        )
      )
  ) x;

  -- RETENCIONES: operaciones con flag_retenido = true.
  -- Se conserva el arreglo completo por compatibilidad y se separa por estado
  -- para que los reportes puedan distinguir pagadas de pendientes.
  SELECT COALESCE(jsonb_agg(x ORDER BY codigo_operacion_deposito_cliente), '[]'::jsonb)
  INTO v_retenciones
  FROM (
    SELECT
      op.codigo_operacion_deposito_cliente,
      op.dni_cliente,
      op.nombre_cliente,
      COALESCE(op.monto_transferencia_cliente, op.monto_deposito_cliente, 0) AS monto,
      op.nombre_estado AS estado,
      op.fecha_deposito_cliente,
      rl.fecha_corte AS fecha_corte_recaudacion,
      rl.fecha_estimada_abono,
      rl.fecha_liberacion AS fecha_liberacion_abono,
      false AS flag_liberable_abono,
      op.motivo_retencion,
      op.nombre_usuario_retiene,
      op.fecha_retencion,
      op.fecha_registro
    FROM public.tb_operacion_proceso op
    LEFT JOIN public.tb_recaudacion_lote_operacion rlo ON rlo.id_operacion_proceso = op.id
    LEFT JOIN public.tb_recaudacion_lote rl ON rl.id = rlo.id_lote
    WHERE op.flag_retenido = true
      AND op.id_estado <> 10
      AND (p_id_empresa IS NULL OR op.id_empresa_salida = p_id_empresa)
      AND (p_ruta IS NULL OR op.ruta_destino = p_ruta)
      AND (
        (p_fecha_cierre IS NULL AND op.id_caja_cierre IS NULL)
        OR (v_cierre_id IS NOT NULL AND (
          op.id_caja_cierre_ingreso = v_cierre_id
          OR op.id_caja_cierre_salida = v_cierre_id
          OR op.id_caja_cierre IN (
          SELECT id FROM public.tb_caja_operativa_cierre
          WHERE id_caja = p_id_caja
            AND (fecha_cierre AT TIME ZONE 'America/Lima')::date = p_fecha_cierre
          )
        ))
      )
  ) x;

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'codigo_operacion_deposito_cliente'), '[]'::jsonb)
  INTO v_retenciones_pagadas
  FROM jsonb_array_elements(v_retenciones) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) = 'PAGADO';

  SELECT COALESCE(jsonb_agg(item ORDER BY item->>'codigo_operacion_deposito_cliente'), '[]'::jsonb)
  INTO v_retenciones_pendientes
  FROM jsonb_array_elements(v_retenciones) item
  WHERE UPPER(BTRIM(COALESCE(item->>'estado', ''))) <> 'PAGADO';

  -- KPI: la descarga debe usar la misma via V2 que la pantalla bancaria.
  IF v_cierre_id IS NOT NULL THEN
    SELECT to_jsonb(k)
    INTO v_kpi
    FROM public.f_get_tb_ruta_operacion_kpi_cierre_operaciones_v2(
      p_id_caja_cierre := v_cierre_id,
      p_ruta := COALESCE(p_ruta, v_ruta),
      p_id_empresa := p_id_empresa,
      p_id_empresa_cuenta_bancaria := v_caja.id_empresa_cuenta_bancaria
    ) AS k;
  ELSE
    SELECT to_jsonb(k)
    INTO v_kpi
    FROM public.f_get_tb_ruta_operacion_kpi_operaciones_v2(
      p_ruta := COALESCE(p_ruta, v_ruta),
      p_id_empresa := p_id_empresa,
      p_id_empresa_cuenta_bancaria := v_caja.id_empresa_cuenta_bancaria,
      p_id_caja := p_id_caja
    ) AS k;
  END IF;

  IF LOWER(COALESCE(p_ruta, v_ruta, '')) = 'safetypay' THEN
    SELECT public.f_get_tb_ruta_operacion_kpi_safetypay(
      p_id_caja := p_id_caja,
      p_id_caja_cierre := v_cierre_id,
      p_id_empresa := COALESCE(p_id_empresa, v_caja.id_empresa),
      p_id_empresa_cuenta_bancaria := v_caja.id_empresa_cuenta_bancaria
    )
    INTO v_safetypay_kpi;
  END IF;

  v_result := jsonb_build_object(
    'empresa', v_nombre_empresa,
    'banco', v_nombre_banco,
    'ruta', COALESCE(p_ruta, v_ruta),
    'fecha_cierre', COALESCE(
      v_fecha_cierre_ts,
      (SELECT fecha_cierre FROM public.tb_caja_operativa_cierre WHERE id = p_id_caja_cierre LIMIT 1),
      v_caja.fecha_apertura
    ),
    'kpi', COALESCE(v_kpi, '{}'::jsonb),
    'safetypay_kpi', v_safetypay_kpi,
    'efectivizacion', v_efectivizacion,
    'efectivizacion_pendientes', COALESCE(v_efectivizacion_pendientes, '[]'::jsonb),
    'derivados', v_derivados,
    'derivados_pendientes', COALESCE(v_derivados_pendientes, '[]'::jsonb),
    'pago_deuda', v_pago_deuda,
    'pago_deuda_pendientes', COALESCE(v_pago_deuda_pendientes, '[]'::jsonb),
    'pos', v_pos,
    'pos_pendientes', COALESCE(v_pos_pendientes, '[]'::jsonb),
    'movimientos', v_movimientos,
    'retenciones', v_retenciones,
    'retenciones_pagadas', COALESCE(v_retenciones_pagadas, '[]'::jsonb),
    'retenciones_pendientes', COALESCE(v_retenciones_pendientes, '[]'::jsonb)
  );

  RETURN v_result;
END;
$function$
