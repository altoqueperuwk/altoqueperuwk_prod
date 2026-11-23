CREATE OR REPLACE FUNCTION public.f_get_tb_operacion_bandeja_unificada(p_tab character varying, p_ruta character varying, p_id_empresa bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_bancaria bigint DEFAULT NULL::bigint, p_filtro_estado character varying DEFAULT NULL::character varying, p_codigo_operacion character varying DEFAULT NULL::character varying, p_dni_cliente character varying DEFAULT NULL::character varying, p_fecha_deposito_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_deposito_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $pos_filter$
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
      OR (
        a.filtro_estado = 'PENDIENTE'
        AND (
          UPPER(BTRIM(COALESCE(op.tipo_servicio, ''))) = 'POS'
          OR LOWER(BTRIM(COALESCE(op.ruta_origen, ''))) = 'pos'
        )
        AND (op.id_estado = 7 OR UPPER(BTRIM(COALESCE(op.nombre_estado, ''))) = 'SOLICITADO')
      )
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
$pos_filter$;