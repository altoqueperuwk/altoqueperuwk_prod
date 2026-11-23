CREATE OR REPLACE FUNCTION public.f_private_compensacion_pagos_periodo_editable(p_col bigint, p_mes date)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
BEGIN
 PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=date_trunc('month',p_mes)::date ORDER BY pe.id FOR UPDATE;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_periodo pe WHERE pe.periodo=date_trunc('month',p_mes)::date AND
  (pe.estado_periodo IN('APROBADO','CERRADO') OR EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion l WHERE l.id_periodo=pe.id AND l.id_colaborador=p_col AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')))) THEN
  RAISE EXCEPTION 'Periodo o liquidacion consolidados: corresponde un ajuste autorizado'; END IF;
END; $function$
