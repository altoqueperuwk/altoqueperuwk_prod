CREATE OR REPLACE FUNCTION public.f_private_compensacion_marketing_consolidado(p_id bigint)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public'
AS $function$
 SELECT EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion_detalle d JOIN public.tb_compensacion_liquidacion l ON l.id=d.id_liquidacion
 WHERE d.id_evento=p_id AND l.estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA'));
$function$
