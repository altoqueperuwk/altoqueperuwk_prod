CREATE OR REPLACE FUNCTION public.f_private_compensacion_pancake_actor()
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE c jsonb; u bigint; BEGIN
 c:=public.f_private_compensacion_contexto('EVIDENCIAS','CONSULTAR'); u:=(c->>'id_usuario')::bigint;
 IF u IS NULL OR NOT (coalesce((c->>'es_super_admin')::boolean,false)
 OR EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=u AND id_rol=1)) THEN
 RAISE EXCEPTION 'Solo Administración puede importar o adjudicar'; END IF;
 RETURN u;
END $function$
