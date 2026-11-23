CREATE OR REPLACE FUNCTION public.f_private_compensacion_reporte_detalles(p_id_periodo bigint)
 RETURNS TABLE(id_liquidacion bigint, id_colaborador bigint, id_sucursal bigint, sucursal_nombre text, id_concepto bigint, concepto_codigo text, concepto_nombre text, categoria text, naturaleza text, tipo_origen text, clave_origen text, cantidad numeric, tarifa numeric, importe numeric, fuente text)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
  v_id_cierre bigint;
BEGIN
  SELECT c.id INTO v_id_cierre
  FROM public.tb_compensacion_cierre c
  WHERE c.id_periodo = p_id_periodo
    AND c.estado_cierre = 'VIGENTE';

  IF v_id_cierre IS NOT NULL THEN
    RETURN QUERY
    SELECT
      cl.id_liquidacion,
      cl.id_colaborador,
      sede.id_sucursal,
      sede.sucursal_nombre,
      (d.value ->> 'id_concepto')::bigint,
      d.value ->> 'concepto_codigo_snapshot',
      d.value ->> 'concepto_nombre_snapshot',
      d.value ->> 'categoria_snapshot',
      d.value ->> 'naturaleza_snapshot',
      d.value ->> 'tipo_origen',
      d.value ->> 'clave_origen',
      (d.value ->> 'cantidad')::numeric,
      (d.value ->> 'tarifa')::numeric,
      (d.value ->> 'importe')::numeric,
      'CIERRE'::text
    FROM public.tb_compensacion_cierre_liquidacion cl
    CROSS JOIN LATERAL jsonb_array_elements(cl.detalle_snapshot -> 'detalles') d(value)
    LEFT JOIN LATERAL (
      SELECT
        NULLIF(t.value -> 'asignacion_snapshot' ->> 'id_sucursal', '')::bigint
          AS id_sucursal,
        t.value -> 'asignacion_snapshot' ->> 'sucursal_nombre'
          AS sucursal_nombre
      FROM jsonb_array_elements(cl.detalle_snapshot -> 'tramos') t(value)
      ORDER BY (t.value ->> 'fecha_fin')::date DESC,
               (t.value ->> 'fecha_inicio')::date DESC
      LIMIT 1
    ) sede ON true
    WHERE cl.id_cierre = v_id_cierre;
  ELSE
    RETURN QUERY
    SELECT
      d.id_liquidacion,
      l.id_colaborador,
      sede.id_sucursal,
      sede.sucursal_nombre,
      d.id_concepto,
      d.concepto_codigo_snapshot::text,
      d.concepto_nombre_snapshot::text,
      d.categoria_snapshot::text,
      d.naturaleza_snapshot::text,
      d.tipo_origen::text,
      d.clave_origen::text,
      d.cantidad,
      d.tarifa,
      d.importe,
      'VIGENTE'::text
    FROM public.tb_compensacion_liquidacion_detalle d
    JOIN public.tb_compensacion_liquidacion l ON l.id = d.id_liquidacion
    LEFT JOIN LATERAL (
      SELECT
        (t.asignacion_snapshot ->> 'id_sucursal')::bigint AS id_sucursal,
        t.asignacion_snapshot ->> 'sucursal_nombre' AS sucursal_nombre
      FROM public.tb_compensacion_liquidacion_tramo t
      WHERE t.id_liquidacion = l.id
      ORDER BY t.fecha_fin DESC, t.fecha_inicio DESC, t.id DESC
      LIMIT 1
    ) sede ON true
    WHERE l.id_periodo = p_id_periodo
      AND l.estado_liquidacion NOT IN ('REEMPLAZADA', 'ANULADA');
  END IF;
END;
$function$
