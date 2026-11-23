CREATE OR REPLACE FUNCTION public.f_post_compensacion_pancake_importar(p_mes date, p_pagina text, p_archivo text, p_original text, p_mapeo jsonb, p_justificacion text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE actor bigint; doc jsonb; filas jsonb; r jsonb; cid text; uid text; f timestamptz; ef boolean;
 col bigint; imp bigint; previo public.tb_compensacion_pancake_conversacion%ROWTYPE; n integer:=0; h text; k text;
BEGIN
 actor:=public.f_private_compensacion_pancake_actor();
 PERFORM pg_advisory_xact_lock(hashtextextended('PANCAKE:'||p_mes::text,0));
 PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND p_pagina=ANY(paginas)) THEN RAISE EXCEPTION 'Página no configurada'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=p_mes) THEN RAISE EXCEPTION 'Mes adjudicado: fuente congelada'; END IF;
 IF p_original IS NULL OR octet_length(p_original)>10000000 OR length(btrim(coalesce(p_archivo,'')))=0
 OR length(btrim(coalesce(p_justificacion,'')))<10 THEN RAISE EXCEPTION 'Archivo original y revisión obligatorios (máximo 10 MB)'; END IF;
 FOREACH k IN ARRAY ARRAY['conversacion','usuario','fecha','efectiva','valor_efectiva'] LOOP
 IF nullif(btrim(p_mapeo->>k),'') IS NULL THEN RAISE EXCEPTION 'Falta mapeo explícito: %',k; END IF; END LOOP;
 IF coalesce(p_mapeo->>'formato','JSON') NOT IN('JSON','CSV') THEN RAISE EXCEPTION 'Formato de exportación no soportado'; END IF;
 doc:=CASE WHEN p_mapeo->>'formato'='CSV' THEN public.f_private_compensacion_pancake_csv(p_original,coalesce(p_mapeo->>'separador',',')) ELSE p_original::jsonb END;
 filas:=CASE WHEN nullif(p_mapeo->>'raiz','') IS NULL THEN doc ELSE doc->(p_mapeo->>'raiz') END;
 IF jsonb_typeof(filas) IS DISTINCT FROM 'array' OR jsonb_array_length(filas)>20000 THEN RAISE EXCEPTION 'Exportación debe contener array de hasta 20000 conversaciones'; END IF;
 h:=md5(p_original||p_mapeo::text);
 SELECT id INTO imp FROM public.tb_compensacion_pancake_importacion WHERE periodo=p_mes AND pagina=p_pagina AND huella=h;
 IF imp IS NOT NULL THEN RETURN jsonb_build_object('id_importacion',imp,'idempotente',true); END IF;
 INSERT INTO public.tb_compensacion_pancake_importacion(periodo,pagina,archivo,huella,original,mapeo,justificacion,id_usuario)
 VALUES(p_mes,p_pagina,p_archivo,h,p_original,p_mapeo,p_justificacion,actor) RETURNING id INTO imp;
 FOR r IN SELECT value FROM jsonb_array_elements(filas) LOOP
 cid:=nullif(btrim(r->>(p_mapeo->>'conversacion')),''); uid:=nullif(btrim(r->>(p_mapeo->>'usuario')),'');
 IF cid IS NULL OR uid IS NULL OR length(cid)>250 OR length(uid)>250 OR r->>(p_mapeo->>'efectiva') IS NULL
 OR coalesce(r->>(p_mapeo->>'fecha'),'') !~ '(Z|[+-][0-9]{2}:[0-9]{2})$' THEN RAISE EXCEPTION 'Conversación sin identidad, estado o fecha ISO con zona'; END IF;
 f:=(r->>(p_mapeo->>'fecha'))::timestamptz;
 IF date_trunc('month',f AT TIME ZONE 'America/Lima')::date<>p_mes THEN RAISE EXCEPTION 'Conversación fuera del mes Lima'; END IF;
 ef:=r->>(p_mapeo->>'efectiva')=p_mapeo->>'valor_efectiva';
 SELECT id_colaborador INTO col FROM public.tb_compensacion_pancake_identidad WHERE periodo=p_mes AND pagina=p_pagina AND usuario_externo=uid;
 IF col IS NULL THEN RAISE EXCEPTION 'Identidad externa no vinculada; revisar fuente'; END IF;
 -- Serializa IDs globales incluso si dos administradores importan meses distintos.
 PERFORM pg_advisory_xact_lock(hashtextextended('PC:'||p_pagina||':'||cid,0));
 SELECT * INTO previo FROM public.tb_compensacion_pancake_conversacion WHERE pagina=p_pagina AND conversacion=cid;
 IF previo.conversacion IS NOT NULL THEN
 IF previo.periodo<>p_mes OR previo.id_colaborador<>col OR previo.usuario_externo<>uid OR previo.fecha_efectiva<>f OR previo.efectiva<>ef THEN
 RAISE EXCEPTION 'Conversación duplicada con datos distintos: requiere conciliación'; END IF;
 ELSE
 INSERT INTO public.tb_compensacion_pancake_conversacion VALUES(p_pagina,cid,p_mes,col,uid,f,ef,imp); n:=n+1;
 END IF;
 END LOOP;
 UPDATE public.tb_compensacion_pancake_mes SET revision=revision+1,certificacion=NULL WHERE periodo=p_mes;
 RETURN jsonb_build_object('id_importacion',imp,'nuevas',n,'estado','PENDIENTE_CERTIFICACION');
END $function$
