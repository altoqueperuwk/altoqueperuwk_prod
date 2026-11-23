CREATE OR REPLACE FUNCTION public.f_get_compensacion_marketing(p_tipo text, p_mes date, p_buscar text DEFAULT ''::text, p_estado text DEFAULT ''::text, p_pagina integer DEFAULT 1, p_tamano integer DEFAULT 20)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'public', 'auth'
AS $function$
DECLARE ctx jsonb; admin boolean; actor bigint; col bigint; resultado jsonb;
BEGIN
 IF p_tipo IS NULL OR p_tipo NOT IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') OR p_mes IS NULL OR p_pagina IS NULL OR p_pagina<1 OR p_tamano IS NULL OR p_tamano NOT IN(20,50,100)
 OR coalesce(p_estado,'') NOT IN('','BORRADOR','PENDIENTE','APROBADO','RECHAZADO','ANULADO','LIQUIDADO') THEN RAISE EXCEPTION 'Consulta invalida'; END IF;
 ctx:=public.f_private_compensacion_contexto('BONO:'||p_tipo,'CONSULTAR');admin:=coalesce((ctx->>'es_super_admin')::boolean,false);actor:=(ctx->>'id_usuario')::bigint;col:=(ctx->>'id_colaborador')::bigint;
 WITH casos AS MATERIALIZED(SELECT e.* FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento AND t.codigo=p_tipo
 WHERE (admin OR e.id_colaborador_beneficiario=col) AND e.datos->>'flujo'='MARKETING_CAPTURA_V1' AND e.periodo_imputacion=date_trunc('month',p_mes)::date),
 filtrados AS(SELECT e.* FROM casos e WHERE (coalesce(p_estado,'')='' OR e.estado_evento=p_estado) AND (coalesce(btrim(p_buscar),'')='' OR strpos(lower(e.titulo||' '||coalesce(e.descripcion,'')||' '||coalesce(e.datos#>>'{captura,dni}','')),lower(btrim(p_buscar)))>0)),
 pagina AS(SELECT * FROM filtrados ORDER BY fecha_evento DESC,id DESC LIMIT p_tamano OFFSET (p_pagina::bigint-1)*p_tamano)
 SELECT jsonb_build_object('es_admin',admin,'id_colaborador',col,'total',(SELECT count(*) FROM filtrados),'total_paginas',(SELECT greatest(1,ceil(count(*)::numeric/p_tamano)) FROM filtrados),
 'items',coalesce((SELECT jsonb_agg(jsonb_build_object('id',e.id,'fecha',e.fecha_evento,'titulo',e.titulo,'descripcion',e.descripcion,'estado',e.estado_evento,'importe',e.importe_aprobado,
 'captura',e.datos->'captura','evidencia',e.evidencia->0->>'url','usuario',c.nombre_completo,'responsable',r.nombre_completo,
 'puede_editar',NOT admin AND e.id_usuario_registra=actor AND e.estado_evento='BORRADOR','puede_revisar',admin AND e.id_usuario_registra<>actor AND e.estado_evento='PENDIENTE',
 'resultado',(SELECT comentario FROM public.tb_compensacion_evento_revision WHERE id_evento=e.id AND decision IN('APROBADO','RECHAZADO') ORDER BY numero_paso DESC LIMIT 1)) ORDER BY e.fecha_evento DESC,e.id DESC)
 FROM pagina e LEFT JOIN public.tb_compensacion_colaborador c ON c.id=e.id_colaborador_beneficiario LEFT JOIN public.tb_compensacion_colaborador r ON r.id=e.id_colaborador_responsable),'[]'),
 'campanas',coalesce((SELECT jsonb_agg(jsonb_build_object('id',id,'nombre',nombre,'fecha_inicio',fecha_inicio,'fecha_registro',fecha_registro) ORDER BY id DESC) FROM public.tb_compensacion_marketing_campana WHERE admin OR id_colaborador=col),'[]'),
 'responsables',CASE WHEN p_tipo='ALERTA_TEMPRANA' THEN coalesce((SELECT jsonb_agg(jsonb_build_object('id',c.id,'nombre',c.nombre_completo,'sede',s.nombre) ORDER BY c.nombre_completo)
 FROM public.tb_compensacion_colaborador c JOIN public.tb_usuario u ON u.id=c.id_usuario AND u.id_rol=4 JOIN public.tb_estado ec ON ec.id=c.id_estado AND upper(btrim(ec.nombre))='ACTIVO'
 JOIN public.tb_sucursal s ON s.id=u.id_sucursal WHERE c.id<>col),'[]') ELSE '[]'::jsonb END,
 'kpis',jsonb_build_object('pendientes',(SELECT count(*) FROM casos WHERE estado_evento='PENDIENTE'),'aprobados',(SELECT count(*) FROM casos WHERE estado_evento IN('APROBADO','LIQUIDADO')),'rechazados',(SELECT count(*) FROM casos WHERE estado_evento='RECHAZADO')))
 INTO resultado;
 RETURN resultado;
END; $function$
