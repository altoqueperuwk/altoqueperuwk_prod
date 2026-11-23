CREATE OR REPLACE FUNCTION public.f_get_tb_seguimiento_efectivizacion_bandeja(p_tab character varying DEFAULT 'Efectivizacion'::character varying, p_filtro_estado character varying DEFAULT 'Todos'::character varying, p_dni_cliente character varying DEFAULT NULL::character varying, p_codigo_operacion character varying DEFAULT NULL::character varying)
 RETURNS SETOF jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
AS $function$
  SELECT to_jsonb(op) || jsonb_build_object(
    'seguimiento_tab', p_tab,
    'seguimiento_ruta_origen', op.ruta_origen,
    'seguimiento_transferencia', CASE
      WHEN LOWER(COALESCE(p_tab, '')) = 'efectivizacion'
        AND COALESCE(op.flag_derivado, false) = true
        AND LOWER(COALESCE(op.ruta_origen, '')) IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay')
      THEN 0
      ELSE COALESCE(op.monto_transferencia_cliente, 0)
    END,
    'seguimiento_derivada', (
      COALESCE(op.flag_derivado, false) = true
      AND LOWER(COALESCE(p_tab, '')) = 'efectivizacion'
      AND LOWER(COALESCE(op.ruta_origen, '')) IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay')
    )
  )
  FROM public.tb_operacion_proceso op
  WHERE COALESCE(op.id_estado, 0) <> 10
    AND COALESCE(op.flag_retenido, false) = false
    AND (p_dni_cliente IS NULL OR COALESCE(op.dni_cliente, '') ILIKE '%' || p_dni_cliente || '%')
    AND (p_codigo_operacion IS NULL OR COALESCE(op.codigo_operacion_deposito_cliente, '') ILIKE '%' || p_codigo_operacion || '%')
    AND (
      (
        LOWER(COALESCE(p_tab, '')) = 'efectivizacion'
        AND UPPER(COALESCE(op.tipo_servicio, '')) = 'EFECTIVIZACION'
        AND (
          (
            COALESCE(op.flag_derivado, false) = false
            AND LOWER(COALESCE(op.ruta_destino, '')) IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay')
          )
          OR (
            COALESCE(op.flag_derivado, false) = true
            AND LOWER(COALESCE(op.ruta_origen, '')) IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay')
          )
        )
      )
      OR (
        LOWER(COALESCE(p_tab, '')) = 'derivados'
        AND UPPER(COALESCE(op.tipo_servicio, '')) = 'EFECTIVIZACION'
        AND COALESCE(op.flag_derivado, false) = true
        AND LOWER(COALESCE(op.ruta_destino, '')) IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay')
      )
      OR (
        LOWER(COALESCE(p_tab, '')) = 'pos'
        AND LOWER(COALESCE(op.ruta_origen, '')) = 'pos'
        AND LOWER(COALESCE(op.ruta_destino, '')) IN ('bcp', 'bbva', 'scotiabank', 'banbif', 'interbank', 'safetypay')
      )
    )
    AND (
      UPPER(COALESCE(p_filtro_estado, 'TODOS')) = 'TODOS'
      OR (UPPER(COALESCE(p_filtro_estado, '')) = 'PENDIENTE' AND UPPER(COALESCE(op.nombre_estado, '')) <> 'PAGADO')
      OR (UPPER(COALESCE(p_filtro_estado, '')) = 'PAGADO' AND UPPER(COALESCE(op.nombre_estado, '')) = 'PAGADO')
    )
  ORDER BY op.fecha_registro DESC, op.id DESC;
$function$
