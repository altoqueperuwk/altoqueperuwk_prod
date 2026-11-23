CREATE OR REPLACE FUNCTION public.f_patch_tb_compensacion_liquidacion_observar(p_id_liquidacion bigint, p_comentario text)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
  SELECT public.f_private_compensacion_liquidacion_decidir(
    p_id_liquidacion, 'OBSERVADO', p_comentario
  );
$function$
