CREATE OR REPLACE FUNCTION public.f_private_compensacion_facturacion_auditoria_bloquear(p_id bigint)
 RETURNS tb_compensacion_evento
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE ev public.tb_compensacion_evento%ROWTYPE; mes date;
BEGIN
  SELECT periodo_imputacion INTO mes FROM public.tb_compensacion_evento WHERE id=p_id;
  PERFORM id FROM public.tb_compensacion_periodo WHERE periodo=mes ORDER BY id FOR UPDATE;
  SELECT e.* INTO ev FROM public.tb_compensacion_evento e
  JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento
  WHERE e.id=p_id AND e.datos->>'flujo'='FACTURACION_AUDITORIA_V1'
    AND t.categoria='AUDITORIA_PAGO' AND t.codigo IN('DETECCION_ERROR_PAGO','OPERACION_EXTRA') FOR UPDATE OF e;
  IF ev.id IS NULL THEN RAISE EXCEPTION 'Reporte inexistente'; END IF;
  IF ev.periodo_imputacion IS DISTINCT FROM mes THEN RAISE EXCEPTION 'El periodo cambio; vuelve a intentar'; END IF;
  IF ev.estado_evento<>'PENDIENTE' THEN RAISE EXCEPTION 'Solo se modifican reportes pendientes'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo WHERE periodo=mes AND estado_periodo='CERRADO') THEN
    RAISE EXCEPTION 'El periodo esta cerrado';
  END IF;
  RETURN ev;
END;
$function$
