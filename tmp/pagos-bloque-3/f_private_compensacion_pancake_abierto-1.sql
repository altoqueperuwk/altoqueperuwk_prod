CREATE OR REPLACE FUNCTION public.f_private_compensacion_pancake_abierto(p_mes date)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE s text; pid bigint; BEGIN
 IF p_mes IS NULL OR p_mes<>date_trunc('month',p_mes)::date THEN RAISE EXCEPTION 'Periodo mensual obligatorio'; END IF;
 SELECT id,estado_periodo INTO pid,s FROM public.tb_compensacion_periodo WHERE periodo=p_mes FOR SHARE;
 IF pid IS NULL OR s NOT IN('ABIERTO','REABIERTO','OBSERVADO') THEN RAISE EXCEPTION 'Periodo ausente, en cálculo o cerrado'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion WHERE id_periodo=pid AND estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN
 RAISE EXCEPTION 'Existe liquidación aprobada; requiere ajuste auditado'; END IF;
END $function$
