CREATE OR REPLACE FUNCTION public.f_post_compensacion_marketing_campana(p_valores jsonb, p_clave uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; r public.tb_compensacion_marketing_campana%ROWTYPE; datos jsonb;
BEGIN
 BEGIN ctx:=public.f_private_compensacion_contexto('BONO:VIDEO_VIRAL','REGISTRAR');
 EXCEPTION WHEN raise_exception THEN ctx:=public.f_private_compensacion_contexto('BONO:RECUPERACION_CLIENTE','REGISTRAR'); END;
 IF coalesce((ctx->>'es_super_admin')::boolean,false) OR (ctx->>'id_colaborador') IS NULL THEN RAISE EXCEPTION 'Registra desde tu perfil de Marketing'; END IF;
 IF p_clave IS NULL OR jsonb_typeof(p_valores) IS DISTINCT FROM 'object' OR length(p_valores::text)>8000
 OR coalesce(length(btrim(p_valores->>'nombre')),0) NOT BETWEEN 3 AND 200
 OR coalesce(length(btrim(p_valores->>'descripcion')),0) NOT BETWEEN 3 AND 2000
 OR coalesce(p_valores->>'canal','') NOT IN('TIKTOK','INSTAGRAM','FACEBOOK','YOUTUBE','WHATSAPP','OTRO')
 OR coalesce(p_valores->>'fecha_inicio','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' THEN RAISE EXCEPTION 'Completa nombre, descripcion, canal y fecha de inicio'; END IF;
 IF nullif(btrim(p_valores->>'evidencia'),'') IS NOT NULL AND (length(p_valores->>'evidencia')>2000 OR p_valores->>'evidencia' !~ '^https://[^[:space:]]+$') THEN RAISE EXCEPTION 'Evidencia HTTPS invalida'; END IF;
 PERFORM pg_advisory_xact_lock(hashtextextended('MKT_CAMPANA:'||p_clave,0));
 SELECT * INTO r FROM public.tb_compensacion_marketing_campana WHERE clave=p_clave;
 datos:=jsonb_build_object('nombre',btrim(p_valores->>'nombre'),'descripcion',btrim(p_valores->>'descripcion'),'canal',p_valores->>'canal',
 'fecha_inicio',(p_valores->>'fecha_inicio')::date,'evidencia',nullif(btrim(p_valores->>'evidencia'),''));
 IF r.id IS NOT NULL THEN
  IF r.id_usuario<>(ctx->>'id_usuario')::bigint OR (to_jsonb(r)-ARRAY['id','id_usuario','id_colaborador','clave','fecha_registro']) IS DISTINCT FROM datos THEN RAISE EXCEPTION 'La clave pertenece a otra campana'; END IF;
 ELSE
  INSERT INTO public.tb_compensacion_marketing_campana(id_colaborador,id_usuario,clave,nombre,descripcion,canal,fecha_inicio,evidencia)
  VALUES((ctx->>'id_colaborador')::bigint,(ctx->>'id_usuario')::bigint,p_clave,datos->>'nombre',datos->>'descripcion',datos->>'canal',(datos->>'fecha_inicio')::date,datos->>'evidencia') RETURNING * INTO r;
 END IF;
 RETURN jsonb_build_object('id',r.id,'nombre',r.nombre,'fecha_inicio',r.fecha_inicio,'fecha_registro',r.fecha_registro);
END; $function$
