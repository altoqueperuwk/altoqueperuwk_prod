BEGIN;
CREATE OR REPLACE FUNCTION public.f_get_tb_pago_deuda(p_id bigint DEFAULT NULL::bigint, p_dni_cliente character varying DEFAULT NULL::character varying, p_id_estado bigint DEFAULT NULL::bigint, p_codigo_operacion character varying DEFAULT NULL::character varying, p_fecha_desde timestamp with time zone DEFAULT NULL::timestamp with time zone, p_fecha_hasta timestamp with time zone DEFAULT NULL::timestamp with time zone, p_id_usuario_gestor bigint DEFAULT NULL::bigint, p_id_usuario_solicitud bigint DEFAULT NULL::bigint, p_id_usuario_consulta bigint DEFAULT NULL::bigint)
 RETURNS SETOF jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
AS $function$
DECLARE
  v_id_codigo_servicio_pago_deuda bigint;
  v_consulta_id_sucursal bigint;
  v_consulta_es_administrador boolean := false;
  v_consulta_es_jefe_tienda boolean := false;
BEGIN
  IF p_id_usuario_consulta IS NOT NULL THEN
    SELECT
      u.id_sucursal,
      COALESCE(u.flag_super_admin, false)
        OR u.id_rol = 1
        OR UPPER(BTRIM(COALESCE(r.nombre, ''))) = 'ADMINISTRADOR',
      u.id_rol = 3
        OR UPPER(BTRIM(COALESCE(r.nombre, ''))) = 'JEFE DE TIENDA'
    INTO
      v_consulta_id_sucursal,
      v_consulta_es_administrador,
      v_consulta_es_jefe_tienda
    FROM public.tb_usuario u
    LEFT JOIN public.tb_rol r ON r.id = u.id_rol
    WHERE u.id = p_id_usuario_consulta;
  END IF;

  SELECT cs.id
  INTO v_id_codigo_servicio_pago_deuda
  FROM public.tb_codigo_servicio cs
  WHERE UPPER(COALESCE(cs.nombre, '')) LIKE '%PAGO%DEUDA%'
  ORDER BY cs.id
  LIMIT 1;

  IF v_id_codigo_servicio_pago_deuda IS NULL THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT to_jsonb(op) || jsonb_build_object(
    'id_operacion_banco',
    (
      SELECT h.id
      FROM public.tb_operacion_proceso h
      WHERE h.id_operacion_padre = op.id
        AND UPPER(COALESCE(h.tipo_flujo_pago_deuda, '')) = 'BANCO'
      ORDER BY h.id
      LIMIT 1
    ),
    'pd_codigo_operacion_comision',
    NULLIF(BTRIM(COALESCE(op.codigo_operacion_deposito_cliente, '')), ''),
    'flag_cerrada_caja',
    (
      op.id_caja_cierre IS NOT NULL
      OR op.id_caja_cierre_ingreso IS NOT NULL
      OR op.id_caja_cierre_salida IS NOT NULL
      OR EXISTS (
        SELECT 1
        FROM public.tb_operacion_caja c
        WHERE c.id_operacion_proceso = op.id
          AND c.id_caja_cierre IS NOT NULL
      )
      OR EXISTS (
        SELECT 1
        FROM public.tb_operacion_proceso relacionada
        WHERE (
          relacionada.id_operacion_padre = op.id
          OR relacionada.id_operacion_match = op.id
        )
        AND (
          relacionada.id_caja_cierre IS NOT NULL
          OR relacionada.id_caja_cierre_ingreso IS NOT NULL
          OR relacionada.id_caja_cierre_salida IS NOT NULL
        )
      )
      OR EXISTS (
        SELECT 1
        FROM public.tb_operacion_caja c
        JOIN public.tb_operacion_proceso relacionada
          ON relacionada.id = c.id_operacion_proceso
        WHERE c.id_caja_cierre IS NOT NULL
          AND (
            relacionada.id_operacion_padre = op.id
            OR relacionada.id_operacion_match = op.id
          )
      )
    ),
    'flag_comision_registrada',
    EXISTS (
      SELECT 1
      FROM public.tb_operacion_caja c
      WHERE c.id_operacion_proceso = op.id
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
    'pd_retorno_monto_devolucion',
    op_retorno.monto_devolucion,
    'pd_retorno_empresas_cuentas',
    op_retorno.empresas_cuentas
  )
  FROM public.tb_operacion_proceso op
  LEFT JOIN LATERAL (
    SELECT
      (ARRAY_AGG(r.id ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS id,
      (ARRAY_AGG(r.id_empresa_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS id_empresa_ingreso,
      (ARRAY_AGG(r.id_empresa_cuenta_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS id_empresa_cuenta_ingreso,
      (ARRAY_AGG(r.nombre_empresa_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS nombre_empresa_ingreso,
      (ARRAY_AGG(r.nombre_banco_empresa_cuenta_ingreso ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id))[1] AS nombre_banco_empresa_cuenta_ingreso,
      SUM(GREATEST(
        COALESCE(r.monto_deposito_cliente, 0),
        COALESCE(r.monto_transferencia_cliente, 0)
      )) AS monto_devolucion,
      JSONB_AGG(
        jsonb_build_object(
          'empresa', r.nombre_empresa_ingreso,
          'cuenta', r.nombre_banco_empresa_cuenta_ingreso,
          'codigo', r.codigo_operacion_deposito_cliente,
          'monto', GREATEST(
            COALESCE(r.monto_deposito_cliente, 0),
            COALESCE(r.monto_transferencia_cliente, 0)
          )
        )
        ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id
      ) AS empresas_cuentas
    FROM public.tb_operacion_proceso r
    WHERE UPPER(COALESCE(r.tipo_flujo_pago_deuda, '')) IN ('RETORNO', 'RETORNO_DIRECTO')
      AND (
        r.id = op.id_operacion_match
        OR r.id_operacion_match = op.id
        OR r.id_operacion_padre = op.id
        OR r.id_operacion_match IN (
          SELECT h.id
          FROM public.tb_operacion_proceso h
          WHERE h.id_operacion_padre = op.id
            AND UPPER(COALESCE(h.tipo_flujo_pago_deuda, '')) = 'BANCO'
        )
      )
  ) op_retorno ON TRUE
  WHERE op.id_codigo_servicio = v_id_codigo_servicio_pago_deuda
    AND op.id_operacion_padre IS NULL
    AND UPPER(COALESCE(op.tipo_flujo_pago_deuda, 'SOLICITUD')) = 'SOLICITUD'
    AND (p_id IS NULL OR op.id = p_id)
    AND (p_dni_cliente IS NULL OR op.dni_cliente ILIKE '%' || p_dni_cliente || '%')
    AND (p_id_estado IS NULL OR op.id_estado = p_id_estado)
    AND (p_codigo_operacion IS NULL OR op.codigo_operacion_deposito_cliente ILIKE '%' || p_codigo_operacion || '%')
    AND (
      (p_fecha_desde IS NULL AND p_fecha_hasta IS NULL)
      OR (
        (p_fecha_desde IS NULL OR op.fecha_registro >= p_fecha_desde)
        AND (p_fecha_hasta IS NULL OR op.fecha_registro <= p_fecha_hasta)
      )
    )
    AND (p_id_usuario_gestor IS NULL OR op.id_usuario_gestor = p_id_usuario_gestor)
    AND (
      (
        p_id_usuario_consulta IS NULL
        AND (p_id_usuario_solicitud IS NULL OR op.id_usuario_solicitud = p_id_usuario_solicitud)
      )
      OR (
        p_id_usuario_consulta IS NOT NULL
        AND (
          v_consulta_es_administrador
          OR (
            v_consulta_es_jefe_tienda
            AND v_consulta_id_sucursal IS NOT NULL
            AND (
              op.id_usuario_solicitud = p_id_usuario_consulta
              OR EXISTS (
                SELECT 1
                FROM public.tb_usuario creador
                WHERE creador.id = op.id_usuario_solicitud
                  AND creador.id_rol = 4
                  AND creador.id_sucursal = v_consulta_id_sucursal
              )
            )
            AND (p_id_usuario_solicitud IS NULL OR op.id_usuario_solicitud = p_id_usuario_solicitud)
          )
        )
      )
    )
  ORDER BY op.id DESC;
END;
$function$
;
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
      SUM(COALESCE(r.monto_deposito_cliente, r.monto_transferencia_cliente, 0)) AS monto_devolucion,
      STRING_AGG(NULLIF(BTRIM(COALESCE(r.codigo_operacion_deposito_cliente, '')), ''), E'\n' ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id) AS codigos_operacion,
      JSONB_AGG(
        jsonb_build_object(
          'empresa', r.nombre_empresa_ingreso,
          'cuenta', r.nombre_banco_empresa_cuenta_ingreso,
          'codigo', r.codigo_operacion_deposito_cliente,
          'monto', COALESCE(r.monto_deposito_cliente, r.monto_transferencia_cliente, 0)
        )
        ORDER BY r.fecha_deposito_cliente NULLS LAST, r.fecha_registro NULLS LAST, r.id
      ) AS empresas_cuentas
    FROM public.tb_operacion_proceso r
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
;
CREATE OR REPLACE FUNCTION public.f_get_tb_pago_deuda_tiene_cierre(p_id_operacion bigint)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH raiz AS (
    SELECT COALESCE(op.id_operacion_padre, op.id) AS id
    FROM public.tb_operacion_proceso op
    WHERE op.id = p_id_operacion
  ), relacionadas AS (
    SELECT id FROM raiz
    UNION
    SELECT op.id
    FROM public.tb_operacion_proceso op
    JOIN raiz r ON op.id_operacion_padre = r.id
    UNION
    SELECT op.id
    FROM public.tb_operacion_proceso op
    JOIN raiz r ON op.id_operacion_match = r.id
    UNION
    SELECT op.id
    FROM public.tb_operacion_proceso op
    WHERE op.id_operacion_match IN (
      SELECT id
      FROM public.tb_operacion_proceso
      WHERE id_operacion_padre IN (SELECT id FROM raiz)
    )
  )
  SELECT EXISTS (
    SELECT 1
    FROM public.tb_operacion_proceso op
    JOIN relacionadas r ON r.id = op.id
    WHERE op.id_caja_cierre IS NOT NULL
       OR op.id_caja_cierre_ingreso IS NOT NULL
       OR op.id_caja_cierre_salida IS NOT NULL
  )
  OR EXISTS (
    SELECT 1
    FROM public.tb_operacion_caja oc
    JOIN relacionadas r ON r.id = oc.id_operacion_proceso
    WHERE oc.id_caja_cierre IS NOT NULL
  );
$function$
;
COMMIT;
-- New table and RPC intentionally retained: do not discard allocations after use.
