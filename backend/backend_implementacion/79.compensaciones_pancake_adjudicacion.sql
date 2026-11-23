-- R08: exportación original revisada; no se presume un contrato API de Pancake.
-- Dependencias: 17-20, 23, 27, 46, 57, 62. No ejecutar sobre producción sin ensayo.
BEGIN;
CREATE TABLE IF NOT EXISTS public.tb_compensacion_pancake_mes (
 periodo date PRIMARY KEY CHECK(periodo=date_trunc('month',periodo)::date),
 paginas text[] NOT NULL CHECK(cardinality(paginas)>0),
 id_usuario bigint NOT NULL REFERENCES public.tb_usuario(id),
 revision bigint NOT NULL DEFAULT 1,
 certificacion jsonb,
 fecha timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS public.tb_compensacion_pancake_identidad (
 periodo date NOT NULL REFERENCES public.tb_compensacion_pancake_mes(periodo),
 pagina text NOT NULL, usuario_externo text NOT NULL,
 id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
 PRIMARY KEY(periodo,pagina,usuario_externo)
);
CREATE TABLE IF NOT EXISTS public.tb_compensacion_pancake_importacion (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 periodo date NOT NULL REFERENCES public.tb_compensacion_pancake_mes(periodo),
 pagina text NOT NULL, archivo text NOT NULL, huella text NOT NULL,
 original text NOT NULL, mapeo jsonb NOT NULL, justificacion text NOT NULL,
 id_usuario bigint NOT NULL REFERENCES public.tb_usuario(id),
 fecha timestamptz NOT NULL DEFAULT now(), UNIQUE(periodo,pagina,huella)
);
CREATE TABLE IF NOT EXISTS public.tb_compensacion_pancake_conversacion (
 pagina text NOT NULL, conversacion text NOT NULL,
 periodo date NOT NULL REFERENCES public.tb_compensacion_pancake_mes(periodo),
 id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
 usuario_externo text NOT NULL, fecha_efectiva timestamptz NOT NULL, efectiva boolean NOT NULL,
 id_importacion bigint NOT NULL REFERENCES public.tb_compensacion_pancake_importacion(id),
 PRIMARY KEY(pagina,conversacion)
);
CREATE INDEX IF NOT EXISTS idx_pancake_conversacion_mes ON public.tb_compensacion_pancake_conversacion(periodo,id_colaborador);
CREATE TABLE IF NOT EXISTS public.tb_compensacion_mes_adjudicacion (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 periodo date NOT NULL, criterio text NOT NULL CHECK(criterio IN('ATENCIONES','CALIFICACIONES')),
 version text NOT NULL, snapshot jsonb NOT NULL, justificacion text NOT NULL,
 id_usuario bigint NOT NULL REFERENCES public.tb_usuario(id),
 fecha timestamptz NOT NULL DEFAULT now(), UNIQUE(periodo,criterio)
);
CREATE TABLE IF NOT EXISTS public.tb_compensacion_mes_premio (
 id_adjudicacion bigint NOT NULL REFERENCES public.tb_compensacion_mes_adjudicacion(id),
 id_colaborador bigint NOT NULL REFERENCES public.tb_compensacion_colaborador(id),
 centimos integer NOT NULL CHECK(centimos>0 AND centimos<=10000),
 PRIMARY KEY(id_adjudicacion,id_colaborador)
);
DO $$ DECLARE t text; BEGIN
 FOREACH t IN ARRAY ARRAY['tb_compensacion_pancake_mes','tb_compensacion_pancake_identidad',
 'tb_compensacion_pancake_importacion','tb_compensacion_pancake_conversacion',
 'tb_compensacion_mes_adjudicacion','tb_compensacion_mes_premio'] LOOP
 EXECUTE format('ALTER TABLE public.%I ENABLE ROW LEVEL SECURITY',t);
 EXECUTE format('REVOKE ALL ON public.%I FROM PUBLIC,anon,authenticated',t);
 END LOOP;
END $$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_pancake_actor()
RETURNS bigint LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE c jsonb; u bigint; BEGIN
 c:=public.f_private_compensacion_contexto('EVIDENCIAS','CONSULTAR'); u:=(c->>'id_usuario')::bigint;
 IF u IS NULL OR NOT (coalesce((c->>'es_super_admin')::boolean,false)
 OR EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=u AND id_rol=1)) THEN
 RAISE EXCEPTION 'Solo Administración puede importar o adjudicar'; END IF;
 RETURN u;
END $$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_pancake_abierto(p_mes date)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE s text; pid bigint; BEGIN
 IF p_mes IS NULL OR p_mes<>date_trunc('month',p_mes)::date THEN RAISE EXCEPTION 'Periodo mensual obligatorio'; END IF;
 SELECT id,estado_periodo INTO pid,s FROM public.tb_compensacion_periodo WHERE periodo=p_mes FOR SHARE;
 IF pid IS NULL OR s NOT IN('ABIERTO','REABIERTO','OBSERVADO') THEN RAISE EXCEPTION 'Periodo ausente, en cálculo o cerrado'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_liquidacion WHERE id_periodo=pid AND estado_liquidacion IN('APROBADA','PAGO_PARCIAL','PAGADA')) THEN
 RAISE EXCEPTION 'Existe liquidación aprobada; requiere ajuste auditado'; END IF;
END $$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_pancake_configurar(p_mes date,p_paginas text[],p_identidades jsonb)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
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
END $$;

-- RFC4180 acotado: conserva originales, IDs con ceros y texto entrecomillado.
-- Separador explícito; no transforma fechas locales ambiguas en fechas válidas.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_pancake_csv(p_original text,p_separador text)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SET search_path=pg_catalog,public AS $$
DECLARE s text:=p_original; i integer:=1; n integer; ch text; token text:=''; quoted boolean:=false;
 closed boolean:=false; row_data text[]:='{}'; headers text[]; result jsonb:='[]'; obj jsonb; j integer;
BEGIN
 IF p_separador IS NULL OR p_separador NOT IN(',', ';',E'\t') THEN RAISE EXCEPTION 'Separador CSV inválido'; END IF;
 IF left(s,1)=chr(65279) THEN s:=substr(s,2); END IF; n:=length(s);
 WHILE i<=n+1 LOOP
 ch:=CASE WHEN i=n+1 THEN E'\n' ELSE substr(s,i,1) END;
 IF quoted THEN
 IF i>n THEN RAISE EXCEPTION 'CSV con comillas sin cerrar'; END IF;
 IF ch='"' THEN
 IF substr(s,i+1,1)='"' THEN token:=token||'"'; i:=i+1;
 ELSE quoted:=false; closed:=true; END IF;
 ELSE token:=token||ch; END IF;
 ELSE
 IF ch='"' AND token='' AND NOT closed THEN quoted:=true;
 ELSIF ch=p_separador OR ch IN(E'\n',E'\r') THEN
 row_data:=array_append(row_data,token); token:=''; closed:=false;
 IF cardinality(row_data)>100 THEN RAISE EXCEPTION 'CSV supera 100 columnas'; END IF;
 IF ch<>p_separador THEN
 IF NOT(cardinality(row_data)=1 AND row_data[1]='') THEN
 IF headers IS NULL THEN
 headers:=row_data;
 IF EXISTS(SELECT 1 FROM unnest(headers) h WHERE btrim(h)='') OR (SELECT count(DISTINCT h) FROM unnest(headers) h)<>cardinality(headers) THEN
 RAISE EXCEPTION 'Cabeceras CSV vacías o repetidas'; END IF;
 ELSE
 IF cardinality(row_data)<>cardinality(headers) THEN RAISE EXCEPTION 'Fila CSV con columnas distintas'; END IF;
 obj:='{}'; FOR j IN 1..cardinality(headers) LOOP obj:=obj||jsonb_build_object(headers[j],row_data[j]); END LOOP;
 result:=result||jsonb_build_array(obj);
 IF jsonb_array_length(result)>20000 THEN RAISE EXCEPTION 'CSV supera 20000 conversaciones'; END IF;
 END IF;
 END IF;
 row_data:='{}';
 IF ch=E'\r' AND substr(s,i+1,1)=E'\n' THEN i:=i+1; END IF;
 END IF;
 ELSIF closed OR ch='"' THEN RAISE EXCEPTION 'Comillas CSV mal ubicadas';
 ELSE token:=token||ch; END IF;
 END IF;
 IF length(token)>100000 THEN RAISE EXCEPTION 'Campo CSV demasiado largo'; END IF;
 i:=i+1;
 END LOOP;
 IF headers IS NULL THEN RAISE EXCEPTION 'CSV sin cabeceras'; END IF;
 RETURN result;
END $$;

-- JSON original: array o una propiedad raíz, con nombres de campos explícitos.
-- No se infiere "efectiva" de una etiqueta desconocida o de un alta del ERP.
CREATE OR REPLACE FUNCTION public.f_post_compensacion_pancake_importar(
 p_mes date,p_pagina text,p_archivo text,p_original text,p_mapeo jsonb,p_justificacion text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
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
END $$;

CREATE OR REPLACE FUNCTION public.f_private_compensacion_mes_ranking(p_mes date,p_criterio text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE resultado jsonb; BEGIN
 IF p_mes IS NULL OR p_mes<>date_trunc('month',p_mes)::date OR p_criterio NOT IN('ATENCIONES','CALIFICACIONES') OR p_criterio IS NULL THEN RAISE EXCEPTION 'Criterio o mes inválido'; END IF;
 WITH equipo AS (
 SELECT DISTINCT ON(c.id) c.id,c.nombre_completo,a.id_sucursal,
 public.f_private_compensacion_puntualidad_mes(p_mes,c.id) puntualidad
 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4
 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id
 JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='ATENCION_CLIENTE'
 JOIN public.tb_estado ea ON ea.id=a.id_estado AND upper(btrim(ea.nombre))='ACTIVO'
 WHERE a.fecha_inicio<p_mes+interval '1 month' AND (a.fecha_fin IS NULL OR a.fecha_fin>=p_mes)
 AND c.fecha_ingreso<p_mes+interval '1 month' AND (c.fecha_cese IS NULL OR c.fecha_cese>=p_mes)
 ORDER BY c.id,a.fecha_inicio DESC,a.id DESC
 ), fuente AS (
 SELECT eq.*,
 (SELECT count(*) FROM public.tb_compensacion_pancake_conversacion pc WHERE pc.periodo=p_mes AND pc.id_colaborador=eq.id AND pc.efectiva) atenciones,
 (SELECT count(*) FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
 WHERE te.codigo='CALIFICACION_PRESENCIAL' AND ev.id_colaborador_beneficiario=eq.id AND ev.periodo_imputacion=p_mes
 AND ev.estado_evento IN('APROBADO','LIQUIDADO')
 AND public.f_private_compensacion_calificacion_valida(ev.datos,ev.descripcion,eq.id,ev.criterios_validacion_snapshot->'validez_calificacion')
 AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia ref
 CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) op
 WHERE ref.id_evento=ev.id AND ref.tipo_referencia='OPERACION' AND (op->>'pagada')::boolean)) estrellas,
 (SELECT count(DISTINCT coalesce(op->>'raiz',op->>'id')) FROM public.tb_compensacion_evento ev
 JOIN public.tb_compensacion_evento_tipo te ON te.id=ev.id_tipo_evento
 JOIN public.tb_compensacion_evento_referencia ref ON ref.id_evento=ev.id AND ref.tipo_referencia='OPERACION'
 CROSS JOIN LATERAL public.f_private_compensacion_calificacion_operacion(ref.id_operacion) op
 WHERE te.codigo='CALIFICACION_PRESENCIAL' AND ev.id_colaborador_beneficiario=eq.id AND ev.periodo_imputacion=p_mes
 AND ev.estado_evento IN('APROBADO','LIQUIDADO') AND (op->>'pagada')::boolean
 AND public.f_private_compensacion_calificacion_valida(ev.datos,ev.descripcion,eq.id,ev.criterios_validacion_snapshot->'validez_calificacion')) presenciales,
 EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_identidad pi WHERE pi.periodo=p_mes AND pi.id_colaborador=eq.id) vinculada
 FROM equipo eq
 ), orden AS (
 SELECT id,dense_rank() OVER(ORDER BY CASE WHEN p_criterio='ATENCIONES' THEN atenciones ELSE estrellas END DESC,
 CASE WHEN p_criterio='CALIFICACIONES' THEN presenciales ELSE 0 END DESC) puesto
 FROM fuente WHERE puntualidad->>'estado'='CONSERVA' AND CASE WHEN p_criterio='ATENCIONES' THEN atenciones ELSE estrellas END>0
 ) SELECT jsonb_build_object('periodo',p_mes,'criterio',p_criterio,'bolsa_centimos',10000,
 'revision_fuente',(SELECT revision FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes),
 'certificada',EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND certificacion IS NOT NULL),
 'estado',CASE WHEN p_criterio='ATENCIONES' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes) THEN 'SIN_FUENTE'
 WHEN count(*)=0 OR bool_or((p_criterio='ATENCIONES' AND NOT vinculada) OR coalesce(puntualidad->>'estado','SIN_DATOS') NOT IN('CONSERVA','PERDIDO'))
 OR (p_criterio='ATENCIONES' AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND certificacion IS NOT NULL)) THEN 'EN_REVISION'
 WHEN count(*) FILTER(WHERE o.puesto=1)=0 THEN 'SIN_CANDIDATOS' ELSE 'LISTO' END,
 'candidatos',coalesce(jsonb_agg(jsonb_build_object('id_colaborador',f.id,'nombre',f.nombre_completo,'id_sucursal',f.id_sucursal,
 'atenciones',atenciones,'calificaciones',estrellas,'presenciales',presenciales,'puntualidad',puntualidad,'puesto',o.puesto)
 ORDER BY f.id),'[]')) INTO resultado FROM fuente f LEFT JOIN orden o ON o.id=f.id;
 RETURN resultado||jsonb_build_object('version',md5(resultado::text));
END $$;

CREATE OR REPLACE FUNCTION public.f_post_compensacion_pancake_certificar(p_mes date,p_justificacion text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE actor bigint; r public.tb_compensacion_pancake_mes%ROWTYPE; BEGIN
 actor:=public.f_private_compensacion_pancake_actor();
 PERFORM pg_advisory_xact_lock(hashtextextended('PANCAKE:'||p_mes::text,0));
 PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
 IF (now() AT TIME ZONE 'America/Lima')::date<p_mes+interval '1 month' OR length(btrim(coalesce(p_justificacion,'')))<20 THEN
 RAISE EXCEPTION 'Certifica después del fin del mes y sustenta cobertura completa'; END IF;
 SELECT * INTO r FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes FOR UPDATE;
 IF r.periodo IS NULL OR EXISTS(SELECT 1 FROM unnest(r.paginas) pg WHERE NOT EXISTS(
 SELECT 1 FROM public.tb_compensacion_pancake_importacion i WHERE i.periodo=p_mes AND i.pagina=pg)) THEN
 RAISE EXCEPTION 'Falta exportación original de alguna página'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=p_mes) THEN RAISE EXCEPTION 'Mes adjudicado'; END IF;
 UPDATE public.tb_compensacion_pancake_mes SET certificacion=jsonb_build_object('actor',actor,'fecha',now(),
 'justificacion',p_justificacion,'revision',revision),revision=revision+1 WHERE periodo=p_mes;
 RETURN jsonb_build_object('periodo',p_mes,'estado','CERTIFICADO_POR_ADMINISTRACION');
END $$;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_mes_ranking(p_mes date,p_criterio text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN PERFORM public.f_private_compensacion_pancake_actor();
 RETURN public.f_private_compensacion_mes_ranking(p_mes,p_criterio); END $$;

-- Todo premio nuevo debe proceder de una distribución sellada por SQL79.
CREATE OR REPLACE FUNCTION public.f_private_compensacion_mes_premio_guard()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public AS $$
DECLARE ev record; codigo text; BEGIN
 IF TG_OP='UPDATE' AND OLD.id_tipo_evento IS DISTINCT FROM NEW.id_tipo_evento AND EXISTS(
 SELECT 1 FROM public.tb_compensacion_evento_tipo t WHERE t.id=OLD.id_tipo_evento AND t.codigo IN('COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES')) THEN
 RAISE EXCEPTION 'No se cambia el tipo de un premio mensual'; END IF;
 IF TG_OP='DELETE' THEN ev:=OLD; ELSE ev:=NEW; END IF;
 SELECT codigo_tipo.codigo INTO codigo FROM public.tb_compensacion_evento_tipo codigo_tipo WHERE id=ev.id_tipo_evento;
 IF codigo NOT IN('COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES') THEN
 IF TG_OP='DELETE' THEN RETURN OLD; ELSE RETURN NEW; END IF; END IF;
 IF TG_OP='DELETE' THEN RAISE EXCEPTION 'Premio mensual inmutable'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_mes_premio p JOIN public.tb_compensacion_mes_adjudicacion a ON a.id=p.id_adjudicacion
 WHERE a.id=nullif(ev.datos->>'id_adjudicacion','')::bigint AND a.periodo=ev.periodo_imputacion
 AND p.id_colaborador=ev.id_colaborador_beneficiario AND ev.importe_aprobado=p.centimos/100.0
 AND codigo=CASE a.criterio WHEN 'ATENCIONES' THEN 'COLABORADOR_MES_ATENCIONES' ELSE 'COLABORADOR_MES_CALIFICACIONES' END
 AND ev.clave_origen='COLABORADOR_MES_79:'||a.id||':'||p.id_colaborador) THEN
 RAISE EXCEPTION 'Usa adjudicación mensual certificada; no premio manual'; END IF;
 IF TG_OP='UPDATE' AND ((to_jsonb(OLD)-'estado_evento'-'fecha_actualizacion') IS DISTINCT FROM (to_jsonb(NEW)-'estado_evento'-'fecha_actualizacion')
 OR (OLD.estado_evento IS DISTINCT FROM NEW.estado_evento AND NOT(OLD.estado_evento='APROBADO' AND NEW.estado_evento='LIQUIDADO'))) THEN
 RAISE EXCEPTION 'Premio sellado; corrección mediante ajuste auditado'; END IF;
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS trg_compensacion_mes_premio_79 ON public.tb_compensacion_evento;
CREATE TRIGGER trg_compensacion_mes_premio_79 BEFORE INSERT OR UPDATE OR DELETE ON public.tb_compensacion_evento
FOR EACH ROW EXECUTE FUNCTION public.f_private_compensacion_mes_premio_guard();
CREATE UNIQUE INDEX IF NOT EXISTS idx_compensacion_mes_premio_79 ON public.tb_compensacion_evento(clave_origen)
WHERE clave_origen LIKE 'COLABORADOR_MES_79:%';

CREATE OR REPLACE FUNCTION public.f_post_compensacion_mes_adjudicar(p_mes date,p_criterio text,p_version text,p_justificacion text)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
DECLARE actor bigint; r jsonb; a public.tb_compensacion_mes_adjudicacion%ROWTYPE; c jsonb; n integer; i integer:=0;
 cent integer; tipo bigint; concepto bigint; eid bigint; BEGIN
 actor:=public.f_private_compensacion_pancake_actor();
 PERFORM pg_advisory_xact_lock(hashtextextended('PANCAKE:'||p_mes::text,0));
 SELECT * INTO a FROM public.tb_compensacion_mes_adjudicacion WHERE periodo=p_mes AND criterio=p_criterio;
 IF a.id IS NOT NULL THEN
 IF a.version IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'Ya existe otra decisión mensual'; END IF;
 RETURN jsonb_build_object('id_adjudicacion',a.id,'idempotente',true,'snapshot',a.snapshot); END IF;
 PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
 IF (now() AT TIME ZONE 'America/Lima')::date<p_mes+interval '1 month' OR length(btrim(coalesce(p_justificacion,'')))<10 THEN RAISE EXCEPTION 'Mes en curso o falta justificación'; END IF;
 -- Mantener las fuentes SQL estables hasta publicar la bolsa de diez mil céntimos.
 -- SHARE bloquea mutaciones concurrentes durante este corto cierre administrativo.
 LOCK TABLE public.tb_compensacion_evento,public.tb_compensacion_evento_referencia,
 public.tb_compensacion_asignacion,public.tb_asistencia_jornada,public.tb_compensacion_liquidacion IN SHARE ROW EXCLUSIVE MODE;
 PERFORM public.f_private_compensacion_pancake_abierto(p_mes);
 r:=public.f_private_compensacion_mes_ranking(p_mes,p_criterio);
 IF r->>'estado'<>'LISTO' OR r->>'version' IS DISTINCT FROM p_version THEN RAISE EXCEPTION 'Fuentes pendientes o versión cambió; actualizar ranking'; END IF;
 SELECT t.id,t.id_concepto INTO tipo,concepto FROM public.tb_compensacion_evento_tipo t
 JOIN public.tb_compensacion_concepto co ON co.id=t.id_concepto
 WHERE t.codigo=CASE p_criterio WHEN 'ATENCIONES' THEN 'COLABORADOR_MES_ATENCIONES' ELSE 'COLABORADOR_MES_CALIFICACIONES' END
 AND co.codigo=CASE p_criterio WHEN 'ATENCIONES' THEN 'BONO_COLABORADOR_ATENCIONES' ELSE 'BONO_COLABORADOR_CALIFICACIONES' END;
 IF tipo IS NULL THEN RAISE EXCEPTION 'Falta catálogo del premio'; END IF;
 IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento WHERE periodo_imputacion=p_mes AND id_tipo_evento=tipo) THEN
 RAISE EXCEPTION 'Hay premio previo, incluso anulado: conciliar antes de adjudicar'; END IF;
 SELECT count(*) INTO n FROM jsonb_array_elements(r->'candidatos') x WHERE x->>'puesto'='1';
 IF n<1 OR n>10000 THEN RAISE EXCEPTION 'Cantidad de ganadores inválida'; END IF;
 INSERT INTO public.tb_compensacion_mes_adjudicacion(periodo,criterio,version,snapshot,justificacion,id_usuario)
 VALUES(p_mes,p_criterio,p_version,r,p_justificacion,actor) RETURNING * INTO a;
 FOR c IN SELECT value FROM jsonb_array_elements(r->'candidatos') WHERE value->>'puesto'='1' ORDER BY (value->>'id_colaborador')::bigint LOOP
 cent:=10000/n+CASE WHEN i<10000%n THEN 1 ELSE 0 END; i:=i+1;
 INSERT INTO public.tb_compensacion_mes_premio VALUES(a.id,(c->>'id_colaborador')::bigint,cent);
 INSERT INTO public.tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,
 fecha_evento,periodo_imputacion,fuente,clave_origen,titulo,descripcion,datos,evidencia,criterios_validacion_snapshot,
 estado_evento,base_calculo,cantidad,tarifa_aplicada,importe_aprobado,id_usuario_registra)
 VALUES(tipo,(c->>'id_colaborador')::bigint,(c->>'id_sucursal')::bigint,
 ((p_mes+interval '1 month - 1 day')::timestamp+interval '12 hours') AT TIME ZONE 'America/Lima',p_mes,'IMPORTACION',
 'COLABORADOR_MES_79:'||a.id||':'||(c->>'id_colaborador'),'Colaborador del Mes',p_justificacion,
 jsonb_build_object('id_adjudicacion',a.id,'criterio',p_criterio),jsonb_build_array(jsonb_build_object('tipo','ADJUDICACION_MENSUAL','id',a.id)),r,
 'APROBADO',1,1,cent/100.0,cent/100.0,actor) RETURNING id INTO eid;
 INSERT INTO public.tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision)
 VALUES(eid,1,'ADJUDICACION_MENSUAL','APROBADO',p_justificacion,actor,jsonb_build_object('id_adjudicacion',a.id,'centimos',cent));
 END LOOP;
 RETURN jsonb_build_object('id_adjudicacion',a.id,'ganadores',n,'total_centimos',10000,'estado','ADJUDICADO_NO_PAGADO');
END $$;

REVOKE ALL ON FUNCTION public.f_private_compensacion_pancake_actor(),public.f_private_compensacion_pancake_abierto(date),
public.f_private_compensacion_mes_ranking(date,text),public.f_private_compensacion_mes_premio_guard() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.f_private_compensacion_pancake_csv(text,text) FROM PUBLIC,anon,authenticated;

CREATE OR REPLACE FUNCTION public.f_get_compensacion_pancake_estado(p_mes date)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$
BEGIN
 PERFORM public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');
 IF p_mes IS NULL OR p_mes<>date_trunc('month',p_mes)::date THEN RAISE EXCEPTION 'Periodo mensual obligatorio'; END IF;
 RETURN jsonb_build_object('periodo',p_mes,'estado',CASE
 WHEN NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes) THEN 'SIN_FUENTE'
 WHEN NOT EXISTS(SELECT 1 FROM public.tb_compensacion_pancake_mes WHERE periodo=p_mes AND certificacion IS NOT NULL) THEN 'EN_REVISION'
 ELSE 'CERTIFICADA' END);
END $$;
REVOKE ALL ON FUNCTION public.f_get_compensacion_pancake_estado(date) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_get_compensacion_pancake_estado(date) TO authenticated;
REVOKE ALL ON FUNCTION public.f_post_compensacion_pancake_configurar(date,text[],jsonb),
public.f_post_compensacion_pancake_importar(date,text,text,text,jsonb,text),public.f_post_compensacion_pancake_certificar(date,text),
public.f_get_compensacion_mes_ranking(date,text),public.f_post_compensacion_mes_adjudicar(date,text,text,text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_pancake_configurar(date,text[],jsonb),
public.f_post_compensacion_pancake_importar(date,text,text,text,jsonb,text),public.f_post_compensacion_pancake_certificar(date,text),
public.f_get_compensacion_mes_ranking(date,text),public.f_post_compensacion_mes_adjudicar(date,text,text,text) TO authenticated;
COMMIT;

SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_private_compensacion_pancake_actor','f_private_compensacion_pancake_abierto',
'f_post_compensacion_pancake_configurar','f_post_compensacion_pancake_importar','f_private_compensacion_mes_ranking',
'f_post_compensacion_pancake_certificar','f_get_compensacion_mes_ranking','f_private_compensacion_mes_premio_guard','f_post_compensacion_mes_adjudicar',
'f_private_compensacion_pancake_csv','f_get_compensacion_pancake_estado')
ORDER BY n.nspname,p.proname;
