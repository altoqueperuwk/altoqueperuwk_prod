CREATE OR REPLACE FUNCTION public.f_get_tb_seguimiento_pago_deuda_bandeja(p_filtro_estado character varying DEFAULT 'Todos'::character varying, p_dni_cliente character varying DEFAULT NULL::character varying, p_codigo_operacion character varying DEFAULT NULL::character varying)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  WITH solicitudes AS (
    SELECT
      op.*,
      EXISTS (
        SELECT 1
        FROM public.tb_operacion_caja c
        WHERE c.id_operacion_proceso = op.id
          AND c.tipo_origen = 'PAGO_DEUDA_COMISION'
      ) AS flag_comision,
      (
        COALESCE(op.id_operacion_match, 0) <> 0
        OR COALESCE(op.monto_devuelto, 0) >= COALESCE(op.monto_deposito_cliente, 0)
      ) AS flag_devolucion
    FROM public.tb_operacion_proceso op
    WHERE op.id_operacion_padre IS NULL
      AND UPPER(COALESCE(op.tipo_flujo_pago_deuda, '')) = 'SOLICITUD'
      AND COALESCE(op.id_estado, 0) <> 10
      AND (p_dni_cliente IS NULL OR COALESCE(op.dni_cliente, '') ILIKE '%' || p_dni_cliente || '%')
      AND (p_codigo_operacion IS NULL OR COALESCE(op.codigo_operacion_deposito_cliente, '') ILIKE '%' || p_codigo_operacion || '%')
  )
  SELECT COALESCE(pd.payload, to_jsonb(s)) || jsonb_build_object(
    'seguimiento_estado', CASE
      WHEN s.flag_comision THEN 'Pagado'
      WHEN s.flag_devolucion AND (
        UPPER(COALESCE(s.nombre_estado, '')) IN ('PROCESADO', 'PAGADO')
        OR COALESCE(s.id_operacion_match, 0) <> 0
      ) THEN 'Pendiente Comision'
      WHEN UPPER(COALESCE(s.nombre_estado, '')) IN ('PROCESADO', 'PAGADO') THEN 'Pendiente Devolucion'
      ELSE 'Pendiente Transferencia'
    END,
    'flag_comision_registrada', s.flag_comision,
    'seguimiento_flag_devolucion', s.flag_devolucion
  )
  FROM solicitudes s
  LEFT JOIN LATERAL public.f_get_tb_pago_deuda(p_id := s.id) AS pd(payload) ON true
  WHERE UPPER(COALESCE(p_filtro_estado, 'TODOS')) = 'TODOS'
    OR (
      UPPER(COALESCE(p_filtro_estado, '')) = 'PENDIENTE TRANSFERENCIA'
      AND NOT s.flag_comision
      AND NOT s.flag_devolucion
      AND UPPER(COALESCE(s.nombre_estado, '')) NOT IN ('PROCESADO', 'PAGADO')
    )
    OR (
      UPPER(COALESCE(p_filtro_estado, '')) = 'PENDIENTE DEVOLUCION'
      AND NOT s.flag_comision
      AND NOT s.flag_devolucion
      AND UPPER(COALESCE(s.nombre_estado, '')) IN ('PROCESADO', 'PAGADO')
    )
    OR (
      UPPER(COALESCE(p_filtro_estado, '')) = 'PENDIENTE COMISION'
      AND NOT s.flag_comision
      AND s.flag_devolucion
    )
  ORDER BY s.fecha_registro DESC, s.id DESC;
$function$
