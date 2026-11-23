CREATE OR REPLACE FUNCTION public.f_get_tb_compensacion_cierre_prevalidar(p_id_periodo bigint, p_exigir_pago_total boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.f_private_compensacion_cierre_prevalidar(
    p_id_periodo, p_exigir_pago_total, 'CONSULTAR'
  );
$function$
