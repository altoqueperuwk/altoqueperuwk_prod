CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_liquidacion_aprobar(p_id_liquidacion bigint, p_comentario text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.f_private_compensacion_liquidacion_decidir(
    p_id_liquidacion, 'APROBADO', p_comentario
  );
$function$
