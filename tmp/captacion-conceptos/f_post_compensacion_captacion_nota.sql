CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_nota(p_cliente bigint, p_colaborador bigint, p_nota text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
BEGIN
 PERFORM public.f_get_compensacion_captacion_revision(p_cliente,p_colaborador);
 IF p_nota IS NULL OR length(btrim(p_nota)) NOT BETWEEN 1 AND 2000 THEN RAISE EXCEPTION 'Escribe una nota de 1 a 2000 caracteres'; END IF;
 INSERT INTO public.tb_compensacion_captacion_nota(id_cliente,id_colaborador,nota,id_usuario)
 VALUES(p_cliente,p_colaborador,btrim(p_nota),(SELECT id FROM public.tb_usuario WHERE auth_user_id=auth.uid()));
 RETURN public.f_get_compensacion_captacion_revision(p_cliente,p_colaborador);
END; $function$
