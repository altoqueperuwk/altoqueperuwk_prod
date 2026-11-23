CREATE OR REPLACE FUNCTION public.f_get_tb_pago_deuda_bandeja(p_ruta character varying, p_id_empresa_salida bigint DEFAULT NULL::bigint, p_id_empresa_cuenta_salida bigint DEFAULT NULL::bigint, p_dni_cliente character varying DEFAULT NULL::character varying, p_codigo_operacion character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint, p_fecha_caja_cierre_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_caja_cierre_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  SELECT to_jsonb(op) || jsonb_build_object(
    'id_usuario_atencion_cliente',
    COALESCE(op_solicitud.id_usuario_solicitud, op_solicitud.id_usuario),
    'nombre_atencion_cliente',
    usuario_atencion_cliente.username,
    'id_sucursal_atencion_cliente',
    usuario_atencion_cliente.id_sucursal,
    'nombre_sucursal_atencion_cliente',
    sucursal_atencion_cliente.nombre,
    'pd_codigo_operacion_transferencia',
    NULLIF(BTRIM(COALESCE(op.codigo_operacion_deposito_cliente, '')), ''),
    'flag_comision_registrada',
    EXISTS (
      SELECT 1
      FROM public.tb_operacion_caja c
      WHERE c.id_operacion_proceso = op.id_operacion_padre
        AND c.tipo_origen = 'PAGO_DEUDA_COMISION'
    ),
    'pd_retorno_id',
    op_retorno.id,
    'pd_retorno_id_empresa_ingreso',
    op_retorno.id_empresa_ingreso,
    'pd_retorno_id_empresa_cuenta_ingreso',
    op_retorno.id_empresa_cuenta_ingreso,
    'pd_retorno_nombre_empresa_ingreso',
    op_retorno.nombre_empresa_ingreso,
    'pd_retorno_nombre_banco_empresa_cuenta_ingreso',
    op_retorno.nombre_banco_empresa_cuenta_ingreso,
    'pd_match_multiple',
    EXISTS (SELECT 1 FROM public.tb_pago_deuda_match_distribucion a WHERE a.id_pago_deuda=op.id),
    'pd_retorno_monto_devolucion',
    op_retorno.monto_devolucion,
    'pd_retorno_codigos_operacion',
    op_retorno.codigos_operacion,
    'pd_retorno_empresas_cuentas',
    op_retorno.empresas_cuentas
  )
  FROM public.tb_operacion_proceso op
  LEFT JOIN public.tb_operacion_proceso op_solicitud
    ON op_solicitud.id = op.id_operacion_padre
   AND UPPER(COALESCE(op_solicitud.tipo_flujo_pago_deuda, '')) = 'SOLICITUD'
  LEFT JOIN public.tb_usuario usuario_atencion_cliente
    ON usuario_atencion_cliente.id = COALESCE(op_solicitud.id_usuario_solicitud, op_solicitud.id_usuario)
  LEFT JOIN public.tb_sucursal sucursal_atencion_cliente
    ON sucursal_atencion_cliente.id = usuario_atencion_cliente.id_sucursal
  LEFT JOIN LATERAL (
    SELECT
      (ARRAY_AGG(r.id ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS id,
      (ARRAY_AGG(r.id_empresa_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS id_empresa_ingreso,
      (ARRAY_AGG(r.id_empresa_cuenta_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS id_empresa_cuenta_ingreso,
      (ARRAY_AGG(r.nombre_empresa_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS nombre_empresa_ingreso,
      (ARRAY_AGG(r.nombre_banco_empresa_cuenta_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS nombre_banco_empresa_cuenta_ingreso,
      SUM(COALESCE(reparto.monto, r.monto_deposito_cliente, r.monto_transferencia_cliente, 0)) AS monto_devolucion,
      STRING_AGG(NULLIF(BTRIM(COALESCE(r.codigo_operacion_deposito_cliente, '')), ''), E'\n' ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id) AS codigos_operacion,
      JSONB_AGG(
        jsonb_build_object(
          'empresa', r.nombre_empresa_ingreso,
          'cuenta', r.nombre_banco_empresa_cuenta_ingreso,
          'codigo', r.codigo_operacion_deposito_cliente,
          'monto', COALESCE(reparto.monto, r.monto_deposito_cliente, r.monto_transferencia_cliente, 0)
        )
        ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id
      ) AS empresas_cuentas
    FROM public.tb_operacion_proceso r
    LEFT JOIN public.tb_pago_deuda_match_distribucion reparto
      ON reparto.id_operacion_retorno=r.id AND reparto.id_pago_deuda=op.id
    WHERE UPPER(COALESCE(r.tipo_flujo_pago_deuda, '')) IN ('RETORNO', 'RETORNO_DIRECTO')
      AND (
        r.id = op.id_operacion_match
        OR r.id_operacion_match = op.id
        OR r.id_operacion_padre = op.id
      )
  ) op_retorno ON true
  WHERE UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'BANCO'
    AND op.ruta_destino = p_ruta
    AND (p_id_empresa_salida IS NULL OR op.id_empresa_salida = p_id_empresa_salida)
    AND (p_id_empresa_cuenta_salida IS NULL OR op.id_empresa_cuenta_salida = p_id_empresa_cuenta_salida)
    AND (
      (
        p_fecha_caja_cierre_desde IS NULL
        AND p_fecha_caja_cierre_hasta IS NULL
        AND op.id_caja_cierre IS NULL
        AND op.id_caja_cierre_ingreso IS NULL
        AND op.id_caja_cierre_salida IS NULL
      )
      OR (
        (p_fecha_caja_cierre_desde IS NOT NULL OR p_fecha_caja_cierre_hasta IS NOT NULL)
        AND (
          op.id_caja_cierre IS NOT NULL
          OR op.id_caja_cierre_ingreso IS NOT NULL
          OR op.id_caja_cierre_salida IS NOT NULL
        )
        AND (p_fecha_caja_cierre_desde IS NULL OR COALESCE(op.fecha_caja_cierre, op.fecha_registro) >= p_fecha_caja_cierre_desde)
        AND (p_fecha_caja_cierre_hasta IS NULL OR COALESCE(op.fecha_caja_cierre, op.fecha_registro) <= p_fecha_caja_cierre_hasta)
      )
    )
    AND (p_dni_cliente IS NULL OR op.dni_cliente ILIKE '%' || p_dni_cliente || '%')
    AND (
      p_codigo_operacion IS NULL
      OR op.codigo_operacion_deposito_cliente ILIKE '%' || p_codigo_operacion || '%'
      OR op_solicitud.codigo_operacion_deposito_cliente ILIKE '%' || p_codigo_operacion || '%'
      OR op_retorno.codigos_operacion ILIKE '%' || p_codigo_operacion || '%'
    )
    AND (p_id_estado IS NULL OR op.id_estado = p_id_estado)
  ORDER BY op.id DESC;
$function$
