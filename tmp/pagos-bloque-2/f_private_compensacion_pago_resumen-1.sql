CREATE OR REPLACE FUNCTION public.f_private_compensacion_pago_resumen(p_id_liquidacion bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  WITH liquidacion AS (
    SELECT
      l.id,
      l.total_sueldo,
      l.total_bonos,
      l.total_comisiones,
      l.total_descuentos,
      l.total_pagar,
      GREATEST(l.total_sueldo - l.total_descuentos, 0)::numeric(14, 2)
        AS objetivo_sueldo
    FROM public.tb_compensacion_liquidacion l
    WHERE l.id = p_id_liquidacion
  ), movimientos AS (
    SELECT
      p.componente,
      SUM(
        CASE p.tipo_movimiento
          WHEN 'PAGO' THEN p.monto
          WHEN 'REVERSA' THEN -p.monto
        END
      )::numeric(14, 2) AS pagado
    FROM public.tb_compensacion_pago p
    WHERE p.id_liquidacion = p_id_liquidacion
    GROUP BY p.componente
  ), resumen AS (
    SELECT
      l.*,
      (l.total_pagar - l.objetivo_sueldo)::numeric(14, 2)
        AS objetivo_comisiones,
      COALESCE((SELECT m.pagado FROM movimientos m WHERE m.componente = 'TOTAL'), 0)
        ::numeric(14, 2) AS pagado_total,
      COALESCE((SELECT m.pagado FROM movimientos m WHERE m.componente = 'SUELDO'), 0)
        ::numeric(14, 2) AS pagado_sueldo,
      COALESCE((SELECT m.pagado FROM movimientos m WHERE m.componente = 'COMISIONES'), 0)
        ::numeric(14, 2) AS pagado_comisiones
    FROM liquidacion l
  )
  SELECT jsonb_build_object(
    'id_liquidacion', r.id,
    'objetivo_total', r.total_pagar,
    'objetivo_sueldo', r.objetivo_sueldo,
    'objetivo_comisiones', r.objetivo_comisiones,
    'pagado_total', r.pagado_total,
    'pagado_sueldo', r.pagado_sueldo,
    'pagado_comisiones', r.pagado_comisiones,
    'pagado_acumulado',
      r.pagado_total + r.pagado_sueldo + r.pagado_comisiones,
    'saldo_total',
      r.total_pagar - r.pagado_total - r.pagado_sueldo - r.pagado_comisiones,
    'saldo_sueldo', r.objetivo_sueldo - r.pagado_sueldo,
    'saldo_comisiones', r.objetivo_comisiones - r.pagado_comisiones,
    'modalidad', CASE
      WHEN r.pagado_total > 0 THEN 'TOTAL'
      WHEN r.pagado_sueldo > 0 OR r.pagado_comisiones > 0 THEN 'COMPONENTES'
      ELSE NULL
    END
  )
  FROM resumen r;
$function$
