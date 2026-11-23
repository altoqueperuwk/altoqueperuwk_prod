CREATE OR REPLACE FUNCTION public.f_post_compensacion_tiktok_cuota_resolver(p_id bigint, p_comentario text, p_cuota_cumplida boolean)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
BEGIN
 PERFORM public.f_private_compensacion_evento_validar_alcance(p_id,'APROBAR',true);
 RAISE EXCEPTION 'La cuota manual TikTok fue retirada; la conversion depende del pago real y evidencia al alta';
END;
$function$
