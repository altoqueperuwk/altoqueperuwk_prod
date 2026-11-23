CREATE OR REPLACE FUNCTION public.f_private_compensacion_reporte_liquidaciones(p_id_periodo bigint)
 RETURNS TABLE(id_liquidacion bigint, id_colaborador bigint, colaborador_nombre text, colaborador_documento text, id_sucursal bigint, sucursal_nombre text, estado_liquidacion text, total_sueldo numeric, total_bonos numeric, total_comisiones numeric, total_descuentos numeric, total_pagar numeric, total_pagado numeric, total_pendiente numeric, id_cierre bigint, fuente text)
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
      cl.colaborador_snapshot ->> 'nombre_completo',
      cl.colaborador_snapshot ->> 'numero_documento',
      sede.id_sucursal,
      sede.sucursal_nombre,
      cl.detalle_snapshot -> 'liquidacion' ->> 'estado_liquidacion',
      cl.total_sueldo,
      cl.total_bonos,
      cl.total_comisiones,
      cl.total_descuentos,
      cl.total_pagar,
      cl.total_pagado,
      cl.total_pagar - cl.total_pagado,
      cl.id_cierre,
      'CIERRE'::text
    FROM public.tb_compensacion_cierre_liquidacion cl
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
      l.id,
      l.id_colaborador,
      c.nombre_completo::text,
      c.numero_documento::text,
      sede.id_sucursal,
      sede.sucursal_nombre,
      l.estado_liquidacion::text,
      l.total_sueldo,
      l.total_bonos,
      l.total_comisiones,
      l.total_descuentos,
      l.total_pagar,
      l.total_pagado,
      l.total_pagar - l.total_pagado,
      NULL::bigint,
      'VIGENTE'::text
    FROM public.tb_compensacion_liquidacion l
    JOIN public.tb_compensacion_colaborador c ON c.id = l.id_colaborador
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
