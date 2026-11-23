CREATE OR REPLACE FUNCTION public.f_post_compensacion_pancake_configurar(p_mes date, p_paginas text[], p_identidades jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE actor bigint; r jsonb; BEGIN
 actor:=public.f_private_compensacion_pancake_actor();
 PERFORM pg_advisory_xact_lock(hashtextextended('PANCAKE:'||p_mes::text,0));
 PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
 IF coalesce(cardinality(p_paginas),0)=0 OR cardinality(p_paginas)>100
 OR EXISTS(SELECT 1 FROM unnest(p_paginas) x WHERE x IS NULL OR btrim(x)='' OR length(x)>200)
 OR (SELECT count(DISTINCT x) FROM unnest(p_paginas) x)<>cardinality(p_paginas)
 OR jsonb_typeof(p_identidades) IS DISTINCT FROM 'array' OR jsonb_array_length(p_identidades)>10000 THEN RAISE EXCEPTION 'Páginas e identidades inválidas'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_importacion WHERE periodo=p_mes)
 OR EXISTS(SELECT 1 FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=p_mes) THEN
 RAISE EXCEPTION 'Fuente utilizada: no se cambia el alcance o las identidades'; END IF;
 INSERT INTO public.tb_compensacion_pancake_mes(periodo,paginas,id_usuario) VALUES(p_mes,p_paginas,actor)
 ON CONFLICT(periodo) DO UPDATE SET paginas=excluded.paginas,id_usuario=actor,revision=tb_compensacion_pancake_mes.revision+1,certificacion=NULL;
 DELETE FROM public.tb_compensacion_pancake_identidad WHERE periodo=p_mes;
 FOR r IN SELECT value FROM jsonb_array_elements(p_identidades) LOOP
 IF NOT coalesce(r->>'pagina'=ANY(p_paginas),false) OR length(btrim(coalesce(r->>'usuario_externo','')))=0
 OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_colaborador c
 JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4
 JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
 JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
 WHERE c.id=(r->>'id_colaborador')::bigint AND a.fecha_inicio<(p_mes+interval '1 month')
 AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_mes)) THEN RAISE EXCEPTION 'Identidad sin asignación ATC válida'; END IF;
 INSERT INTO public.tb_compensacion_pancake_identidad VALUES(p_mes,r->>'pagina',r->>'usuario_externo',(r->>'id_colaborador')::bigint);
 END LOOP;
 RETURN jsonb_build_object('periodo',p_mes,'estado','FUENTE_PENDIENTE');
END $function$
