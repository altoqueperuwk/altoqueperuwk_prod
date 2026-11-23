CREATE OR REPLACE FUNCTION public.f_private_compensacion_importes_tramos(p_id_colaborador bigint, p_desde date, p_hasta date)
 RETURNS TABLE(fecha_inicio date, fecha_fin date)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT d,COALESCE(lead(d) OVER(ORDER BY d)-1,p_hasta) FROM (
    SELECT p_desde d UNION SELECT fecha_desde FROM public.tb_compensacion_colaborador_importe
    WHERE id_colaborador=p_id_colaborador AND fecha_desde>p_desde AND fecha_desde<=p_hasta
  ) fechas;
$function$
