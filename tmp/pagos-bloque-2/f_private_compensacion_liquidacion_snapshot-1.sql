CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_snapshot(p_id_liquidacion bigint)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'liquidacion', jsonb_build_object(
      'id', l.id,
      'id_periodo', l.id_periodo,
      'id_colaborador', l.id_colaborador,
      'numero_calculo', l.numero_calculo,
      'estado_liquidacion', l.estado_liquidacion,
      'colaborador_snapshot', l.colaborador_snapshot,
      'total_sueldo', l.total_sueldo,
      'total_bonos', l.total_bonos,
      'total_comisiones', l.total_comisiones,
      'total_descuentos', l.total_descuentos,
      'total_pagar', l.total_pagar,
      'total_pagado', l.total_pagado,
      'fecha_calculo', l.fecha_calculo,
      'fecha_aprobacion', l.fecha_aprobacion
    ),
    'tramos', COALESCE((
      SELECT jsonb_agg(to_jsonb(t) ORDER BY t.fecha_inicio, t.id)
      FROM public.tb_compensacion_liquidacion_tramo t
      WHERE t.id_liquidacion = l.id
    ), '[]'::jsonb),
    'detalles', COALESCE((
      SELECT jsonb_agg(to_jsonb(d) ORDER BY d.clave_origen, d.id)
      FROM public.tb_compensacion_liquidacion_detalle d
      WHERE d.id_liquidacion = l.id
    ), '[]'::jsonb),
    'aprobaciones', COALESCE((
      SELECT jsonb_agg(to_jsonb(a) ORDER BY a.numero_paso, a.id)
      FROM public.tb_compensacion_aprobacion a
      WHERE a.id_liquidacion = l.id
    ), '[]'::jsonb),
    'pagos', COALESCE((
      SELECT jsonb_agg(to_jsonb(p) ORDER BY p.fecha_pago, p.id)
      FROM public.tb_compensacion_pago p
      WHERE p.id_liquidacion = l.id
    ), '[]'::jsonb)
  )
  FROM public.tb_compensacion_liquidacion l
  WHERE l.id = p_id_liquidacion;
$function$
