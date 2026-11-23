const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..'),dir=path.join(root,'tmp/marketing-bloque-3');
const get=(n,a)=>fs.readFileSync(path.join(dir,`${n}-${a}.sql`),'utf8');
const rep=(s,a,b)=>{if(!s.includes(a))throw Error('Ancla ausente '+a.slice(0,85));return s.replace(a,()=>b);};
const parts=[fs.readFileSync(path.join(root,'scripts/marketing-bloque-3-economia.sql.txt'),'utf8')];
let s=get('f_private_compensacion_marketing_validar',1);
s=rep(s,"  pago:=(op->>'fecha_pago')::timestamptz;",`  pago:=(op->>'fecha_pago')::timestamptz;
  IF date_trunc('month',e.fecha_evento AT TIME ZONE 'America/Lima') IS DISTINCT FROM date_trunc('month',pago AT TIME ZONE 'America/Lima') THEN RAISE EXCEPTION 'La recuperacion debe imputarse al mes del pago'; END IF;`);parts.push(s);
s=get('f_private_compensacion_facturacion_descuento_incidente',1).replaceAll('f_private_compensacion_facturacion_descuento_incidente','f_private_compensacion_marketing_descuento_incidente').replaceAll('FAC_UNIFORME','MKT_UNIFORME').replaceAll('FAC_INDISCIPLINA','MKT_INDISCIPLINA').replaceAll('FACTURACION','DISENO_MARKETING').replaceAll('Facturacion','Marketing');parts.push(s);
parts.push('REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_descuento_incidente(bigint) FROM PUBLIC,anon,authenticated;');
s=get('f_post_tb_compensacion_incidencia_resolver',3);
s=rep(s,"    IF v_penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN",`    IF v_penalidad.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN
      PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
      v_importe_descuento:=public.f_private_compensacion_marketing_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','MARKETING_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo IN('ATC_ERROR_DATOS','ATC_ABANDONO_CHAT') AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x
      WHERE x.datos->>'flujo'='MARKETING_CAPTURA_V1' AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_colaborador_responsable=v_evento.id_colaborador_responsable
        AND x.datos#>>'{revision_marketing,codigo_penalidad}'=v_penalidad.codigo
        AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND lower(btrim(x.datos#>>'{captura,conversacion}'))=lower(btrim(coalesce(v_evento.datos->>'conversacion',v_evento.datos->>'pancake_conversacion_id',v_evento.datos#>>'{captura,conversacion}',v_evento.datos#>>'{operacion,conversacion}')))) THEN
      PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
    END IF;
    IF v_penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN`);parts.push(s);
s=get('f_private_compensacion_jefatura_ruta_permitida',1);s=rep(s,"'/compensaciones/otros-bonos/bono_puntualidad'","'/compensaciones/otros-bonos/alerta_temprana','/compensaciones/otros-bonos/bono_puntualidad'");parts.push(s);
s=get('f_private_compensacion_evento_validar_alcance',3);
s=rep(s,'BEGIN\n',`BEGIN
  IF coalesce(p_bloquear,false) AND upper(p_accion) IN('APROBAR','REVISAR') AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento WHERE id=p_id_evento AND datos->>'flujo'='MARKETING_CAPTURA_V1')
    AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_periodo p ON p.periodo=e.periodo_imputacion WHERE e.id=p_id_evento) THEN
    RAISE EXCEPTION 'Abre el periodo en Sueldos antes de revisar'; END IF;
`);
s=rep(s,'  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev',`  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev JOIN public.tb_compensacion_evento_tipo t ON t.id=ev.id_tipo_evento
    WHERE ev.id=p_id_evento AND t.codigo='ALERTA_TEMPRANA' AND ev.datos->>'flujo'='MARKETING_CAPTURA_V1')
    AND upper(p_accion) IN('APROBAR','REVISAR','CONSULTAR')
    AND EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=3 AND NOT coalesce(flag_super_admin,false)) THEN
    v_contexto:=public.f_private_compensacion_marketing_revisor(p_id_evento,upper(p_accion));
    IF p_bloquear THEN
      SELECT periodo_imputacion INTO v_periodo_bloqueado FROM public.tb_compensacion_evento WHERE id=p_id_evento;
      PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=v_periodo_bloqueado ORDER BY pe.id FOR UPDATE;
      PERFORM id FROM public.tb_compensacion_evento WHERE id=p_id_evento FOR UPDATE;
    END IF;
    RETURN v_contexto;
  END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento ev`);parts.push(s);
s=get('f_post_tb_compensacion_evento_resolver',5);
s=rep(s,"IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Requiere revision administrativa independiente con motivo'; END IF;",`PERFORM public.f_private_compensacion_marketing_revisor(p_id,'REVISAR');
    IF coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Requiere revision independiente con motivo'; END IF;`);
s=rep(s,"      PERFORM public.f_private_compensacion_marketing_validar(p_id);",`      PERFORM public.f_private_compensacion_marketing_validar(p_id);
      IF v_tipo.codigo='VIDEO_VIRAL' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>p_id AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_tipo_evento=v_tipo.id
        AND public.f_private_compensacion_marketing_publicacion(x.datos#>>'{captura,publicacion}')=public.f_private_compensacion_marketing_publicacion(v_evento.datos#>>'{captura,publicacion}')) THEN RAISE EXCEPTION 'La publicacion ya obtuvo este bono'; END IF;
      IF v_tipo.codigo='ALERTA_TEMPRANA' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento x WHERE x.id<>p_id AND x.estado_evento IN('APROBADO','LIQUIDADO') AND x.id_tipo_evento=v_tipo.id
        AND x.id_colaborador_responsable=v_evento.id_colaborador_responsable AND (x.fecha_evento AT TIME ZONE 'America/Lima')::date=(v_evento.fecha_evento AT TIME ZONE 'America/Lima')::date
        AND lower(btrim(x.datos#>>'{captura,conversacion}'))=lower(btrim(v_evento.datos#>>'{captura,conversacion}'))) THEN RAISE EXCEPTION 'La conversacion ya tiene una alerta reconocida para ese asesor y dia'; END IF;
      IF v_evento.id_colaborador_responsable IS NOT NULL THEN PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion); END IF;`);
s=rep(s,"  IF v_tipo.categoria='REFERIDO' THEN\n    PERFORM public.f_private_compensacion_referido_confirmar",`  IF v_tipo.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') AND v_decision='APROBADO' THEN
    PERFORM public.f_private_compensacion_marketing_confirmar(p_id);
  END IF;
  IF v_tipo.categoria='REFERIDO' THEN
    PERFORM public.f_private_compensacion_referido_confirmar`);parts.push(s);
// Aviso interno atomico con la captura; no envios de correo ni notificaciones externas.
s=get('f_post_compensacion_marketing_captura',5).replaceAll('f_post_compensacion_marketing_captura','f_private_compensacion_marketing_captura_base');
s=rep(s,"hecho:='VIDEO:'||regexp_replace", "hecho:='VIDEO:'||regexp_replace");
// Canonicalizar el campo antes de deduplicar, preservando el enlace presentado.
s=s.replace(/hecho:='VIDEO:'\|\|[^;]+;/,()=>"hecho:='VIDEO:'||public.f_private_compensacion_marketing_publicacion(p_valores->>'publicacion');");
s=s.replace(/hecho:='ALERTA:'\|\|[^;]+;/,()=>"hecho:='ALERTA:'||responsable||':'||lower(btrim(p_valores->>'conversacion'))||':'||(p_valores->>'fecha');");
s=rep(s,"  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.datos->>'hecho_clave'=hecho",`  IF p_tipo='ALERTA_TEMPRANA' AND EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.id IS DISTINCT FROM r.id AND e.id_tipo_evento=tipo AND e.id_colaborador_responsable=responsable AND e.estado_evento NOT IN('RECHAZADO','ANULADO')
    AND (e.fecha_evento AT TIME ZONE 'America/Lima')::date=(p_valores->>'fecha')::date AND lower(btrim(e.datos#>>'{captura,conversacion}'))=lower(btrim(p_valores->>'conversacion'))) THEN RAISE EXCEPTION 'La conversacion ya tiene un expediente para ese asesor y dia'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e WHERE e.datos->>'hecho_clave'=hecho`);
parts.push(s,'REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_captura_base(text,jsonb,uuid,boolean,bigint) FROM PUBLIC,anon,authenticated;');
parts.push(`CREATE OR REPLACE FUNCTION public.f_post_compensacion_marketing_captura(p_tipo text,p_valores jsonb,p_clave uuid,p_enviar boolean DEFAULT true,p_id bigint DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog,public,auth AS $$ DECLARE r jsonb; BEGIN
 r:=public.f_private_compensacion_marketing_captura_base(p_tipo,p_valores,p_clave,p_enviar,p_id);
 IF p_tipo='ALERTA_TEMPRANA' AND p_enviar THEN PERFORM public.f_private_compensacion_marketing_avisar((r->>'id')::bigint); END IF;
 RETURN r; END; $$;
REVOKE ALL ON FUNCTION public.f_post_compensacion_marketing_captura(text,jsonb,uuid,boolean,bigint) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.f_post_compensacion_marketing_captura(text,jsonb,uuid,boolean,bigint) TO authenticated;`);
s=get('f_get_compensacion_marketing',6);
s=rep(s,'WHERE (admin OR e.id_colaborador_beneficiario=col)',"WHERE public.f_private_compensacion_marketing_visible(e.id,ctx)");
s=rep(s,"'es_admin',admin,","'es_admin',admin,'es_revisor',admin OR ctx->>'alcance'='SEDE','puede_registrar',NOT admin AND ctx->>'alcance'='PROPIO',");
s=rep(s,"'puede_revisar',admin AND e.id_usuario_registra<>actor AND e.estado_evento='PENDIENTE',",`'puede_revisar',(admin OR ctx->>'alcance'='SEDE') AND e.id_usuario_registra<>actor AND e.estado_evento='PENDIENTE' AND col IS DISTINCT FROM e.id_colaborador_responsable AND col IS DISTINCT FROM e.id_colaborador_beneficiario,
 'puede_anular',admin AND e.id_usuario_registra<>actor AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_marketing_consolidado(e.id),
 'estado_calculo',CASE WHEN public.f_private_compensacion_marketing_consolidado(e.id) THEN 'CONSOLIDADO' WHEN e.estado_evento IN('APROBADO','LIQUIDADO') THEN CASE WHEN public.f_private_compensacion_marketing_evento_vigente(e.id) THEN 'HABILITADO' ELSE 'EN_REVISION' END ELSE 'PENDIENTE' END,
 'motivo_calculo',CASE WHEN public.f_private_compensacion_marketing_consolidado(e.id) THEN 'Importe historico conservado; correcciones mediante ajuste autorizado' WHEN e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_marketing_evento_vigente(e.id) THEN 'La fuente cambio o no cumple las reglas; se requiere revision antes de consolidar' ELSE 'Sujeto a la revision y al estado de Sueldos' END,
 'aviso_fecha',(SELECT min((rv.datos_decision->>'fecha')::timestamptz) FROM public.tb_compensacion_evento_revision rv WHERE rv.id_evento=e.id AND rv.etapa='AVISO_JEFATURA'),`);
s=rep(s,"WHERE admin OR id_colaborador=col)","WHERE admin OR (ctx->>'alcance'='PROPIO' AND id_colaborador=col))");
s=rep(s,"CASE WHEN p_tipo='ALERTA_TEMPRANA' THEN", "CASE WHEN p_tipo='ALERTA_TEMPRANA' AND NOT admin AND ctx->>'alcance'='PROPIO' THEN");parts.push(s);
s=get('f_private_compensacion_liquidacion_simular',2);
const eventStart=s.indexOf('), detalle_eventos AS ('),eventEnd=s.indexOf('), detalle_incidencia_descuento AS (');
let eventPart=s.slice(eventStart,eventEnd);
eventPart=rep(eventPart,"'id_operacion', NULL,",`'id_operacion', CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' OR EXISTS(SELECT 1 FROM public.tb_compensacion_asignacion ma JOIN public.tb_compensacion_cargo mc ON mc.id=ma.id_cargo AND mc.codigo='DISENO_MARKETING'
      WHERE ma.id_colaborador=ev.id_colaborador_beneficiario AND (ev.fecha_evento AT TIME ZONE 'America/Lima')::date BETWEEN ma.fecha_inicio AND coalesce(ma.fecha_fin,'infinity'::date))
      THEN (SELECT min(mr.id_operacion) FROM public.tb_compensacion_evento_referencia mr WHERE mr.id_evento=ev.id AND mr.id_operacion IS NOT NULL) END,`);
eventPart=rep(eventPart,"'evidencia', ev.evidencia",`'evidencia', ev.evidencia,
      'referencias_marketing',CASE WHEN ev.datos->>'flujo'='MARKETING_CAPTURA_V1' THEN ev.datos->'fuente_operacion' ELSE NULL END`);
s=s.slice(0,eventStart)+eventPart+s.slice(eventEnd);
s=rep(s,"WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')",`WHERE te.categoria NOT IN ('PENALIDAD', 'AUDITORIA_PAGO')
    AND public.f_private_compensacion_marketing_evento_vigente(ev.id)`);
s=rep(s,"WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')", "WHEN penalidad.codigo IN('MKT_UNIFORME','MKT_INDISCIPLINA') THEN public.f_private_compensacion_marketing_descuento_incidente(ev.id)\n      WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')");
s=rep(s,"penalidad.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA','FAC_UNIFORME','FAC_INDISCIPLINA') AS cronologico", "penalidad.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA','FAC_UNIFORME','FAC_INDISCIPLINA','MKT_UNIFORME','MKT_INDISCIPLINA') AS cronologico");
s=rep(s,'  UNION ALL SELECT linea FROM detalle_eventos',`  UNION ALL SELECT linea FROM detalle_eventos
  UNION ALL SELECT j FROM public.f_private_compensacion_marketing_descuentos(p_id_periodo,p_id_colaborador) j`);
s=rep(s,'  ), bloqueos AS (',`  ), bloqueos AS (
  SELECT jsonb_build_object('codigo','MARKETING_FUENTE_EN_REVISION','mensaje','Fuente de Marketing aprobada requiere revision o ajuste autorizado','id_evento',e.id) bloqueo
  FROM public.tb_compensacion_evento e JOIN periodo pe ON pe.periodo=e.periodo_imputacion
  WHERE (e.id_colaborador_beneficiario=p_id_colaborador OR e.id_colaborador_responsable=p_id_colaborador) AND e.estado_evento='APROBADO' AND NOT public.f_private_compensacion_marketing_evento_vigente(e.id)
  UNION ALL`);parts.push(s);
s=get('f_private_compensacion_mis_bonos_datos',2);
s=rep(s,"OR (rol=2 AND NOT public.f_private_compensacion_pagos_evento_vigente(ev.id)))", "OR (rol=2 AND NOT public.f_private_compensacion_pagos_evento_vigente(ev.id)) OR (rol=6 AND NOT public.f_private_compensacion_marketing_evento_vigente(ev.id)))");
s=rep(s,"AND rol IN(2,3,4)\n     AND t->>'estado'", "AND rol IN(2,3,4,6)\n     AND t->>'estado'");parts.push(s);
s=get('f_post_tb_compensacion_incidencia_descargo',3);
s=rep(s,"AND id_rol=2 AND NOT", "AND id_rol IN(2,6) AND NOT");
s=rep(s,"    PERFORM public.f_private_compensacion_pagos_perfil((v_contexto->>'id_colaborador')::bigint);",`    IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=6) THEN
      PERFORM public.f_private_compensacion_marketing_perfil((v_contexto->>'id_colaborador')::bigint);
    ELSE PERFORM public.f_private_compensacion_pagos_perfil((v_contexto->>'id_colaborador')::bigint); END IF;`);parts.push(s);
const all=parts.map(x=>x.trim().endsWith(';')?x:x.trim()+';').join('\n\n'),names=[...all.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(x=>x[1]);
fs.writeFileSync(path.join(root,'backend/backend_implementacion/93.compensaciones_marketing_economia_revision.sql'),`-- Marketing bloque 3; requiere SQL92. Sin cambios a tarifas ni permisos asignados.\n${all}\nNOTIFY pgrst,'reload schema';\nSELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement\nFROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE p.proname IN(${names.map(x=>"'"+x+"'").join(',')}) ORDER BY n.nspname,p.proname;\n`);console.log(names.length+' funciones');
