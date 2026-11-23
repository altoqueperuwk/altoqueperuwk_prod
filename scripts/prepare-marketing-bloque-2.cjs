const fs=require('node:fs'),path=require('node:path');
const root=path.resolve(__dirname,'..'),dir=path.join(root,'tmp/marketing-bloque-2');
const get=(n,a)=>fs.readFileSync(path.join(dir,`${n}-${a}.sql`),'utf8');
const rep=(s,a,b)=>{if(!s.includes(a))throw Error('Ancla ausente '+a.slice(0,80));return s.replace(a,()=>b);};
const parts=[fs.readFileSync(path.join(root,'scripts/marketing-bloque-2-capturas.sql.txt'),'utf8')];
let s=get('f_private_compensacion_marketing_ruta_permitida',1);
s=rep(s,"'/compensaciones/mis-bonos-descuentos')","'/compensaciones/mis-bonos-descuentos','/compensaciones/referidos','/compensaciones/otros-bonos/tiktok_live','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/otros-bonos/video_viral','/compensaciones/otros-bonos/recuperacion_cliente','/compensaciones/otros-bonos/alerta_temprana')");parts.push(s);
s=get('f_private_compensacion_contexto',2);
s=rep(s,"v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA') OR\n      (v_accion<>'CONSULTAR' AND NOT(v_recurso='ASISTENCIA' AND v_accion='REGISTRAR'))",`v_recurso NOT IN('RESUMEN','MIS_BONOS','ASISTENCIA','CATALOGO_EVIDENCIAS','REFERIDOS','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:VIDEO_VIRAL','BONO:RECUPERACION_CLIENTE','BONO:ALERTA_TEMPRANA') OR v_accion NOT IN('CONSULTAR','REGISTRAR','EDITAR')`);
s=s.replace('Marketing bloque 1: consulta propia y solicitud de correccion, sin gestion administrativa','Marketing: capturas propias con revision independiente');
s=rep(s,"IF v_actor.id_rol IN(2,4) AND v_recurso='CATALOGO_EVIDENCIAS'", "IF v_actor.id_rol IN(2,4,6) AND v_recurso='CATALOGO_EVIDENCIAS'");
s=rep(s,"CASE WHEN v_actor.id_rol=2 THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)","CASE WHEN v_actor.id_rol=6 THEN public.f_private_compensacion_marketing_ruta_permitida(pm.ruta::text) WHEN v_actor.id_rol=2 THEN public.f_private_compensacion_pagos_ruta_permitida(pm.ruta::text)");
s=rep(s,"v_capacidades:=jsonb_build_object('puede_consultar',true,'puede_registrar',v_recurso='ASISTENCIA',\n      'puede_editar',false",`v_capacidades:=jsonb_build_object('puede_consultar',true,'puede_registrar',v_recurso IN('ASISTENCIA','REFERIDOS','BONO:TIKTOK_LIVE','BONO:PROPUESTA_INNOVACION','BONO:VIDEO_VIRAL','BONO:RECUPERACION_CLIENTE','BONO:ALERTA_TEMPRANA'),
      'puede_editar',v_recurso IN('REFERIDOS','BONO:PROPUESTA_INNOVACION','BONO:VIDEO_VIRAL','BONO:RECUPERACION_CLIENTE','BONO:ALERTA_TEMPRANA')`);parts.push(s);
s=get('f_private_compensacion_evento_contexto',2);
s=rep(s,'  -- La bandeja conjunta',`  IF v_tipo.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') AND upper(p_accion) IN('REGISTRAR','EDITAR') THEN
    RAISE EXCEPTION 'Utiliza la captura especializada de Marketing'; END IF;
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=6 AND NOT coalesce(flag_super_admin,false)) AND v_tipo.codigo NOT IN('PROPUESTA_INNOVACION','TIKTOK_LIVE','REFERIDO','VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') THEN
    RAISE EXCEPTION 'El concepto no corresponde a Marketing'; END IF;
  -- La bandeja conjunta`);parts.push(s);
s=get('f_get_tb_compensacion_evento_tipo',4);
s=rep(s,'    AND (p_id IS NULL OR t.id = p_id)',`    AND (NOT EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=6)
      OR t.codigo IN('PROPUESTA_INNOVACION','TIKTOK_LIVE','REFERIDO','VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA'))
    AND (p_id IS NULL OR t.id = p_id)`);parts.push(s);
s=get('f_post_compensacion_atc_innovacion_registrar',5).replace('id_rol IN(2,3,4,5)','id_rol IN(2,3,4,5,6)');
s=rep(s,'  SELECT t.id INTO STRICT tipo',`  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=actor AND id_rol=6) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_asignacion a JOIN public.tb_compensacion_cargo ca ON ca.id=a.id_cargo AND ca.codigo='DISENO_MARKETING'
    JOIN public.tb_estado es ON es.id=a.id_estado AND upper(btrim(es.nombre))='ACTIVO' WHERE a.id_colaborador=colaborador AND p_fecha BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'infinity'::date)) THEN
    RAISE EXCEPTION 'Requiere cargo de Marketing para la fecha'; END IF;
  SELECT t.id INTO STRICT tipo`);parts.push(s);
s=get('f_private_compensacion_cliente_nuevo_usuario',0);
s=rep(s,"  ctx:=public.f_private_compensacion_atencion_contexto();",`  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=6 AND NOT coalesce(flag_super_admin,false)) THEN
    ctx:=public.f_private_compensacion_contexto('BONO:TIKTOK_LIVE','REGISTRAR');
    RETURN (ctx->>'id_usuario')::bigint;
  END IF;
  ctx:=public.f_private_compensacion_atencion_contexto();`);parts.push(s);
// La copia privada conserva validacion y locks compartidos; no habilita alta general a Marketing.
s=get('f_post_compensacion_cliente_nuevo',5).replace('f_post_compensacion_cliente_nuevo','f_private_compensacion_marketing_cliente_crear');parts.push(s);
parts.push('REVOKE ALL ON FUNCTION public.f_private_compensacion_marketing_cliente_crear(text,text,bigint,text,bigint) FROM PUBLIC,anon,authenticated;');
s=get('f_post_compensacion_cliente_nuevo',5);
s=rep(s,'  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();',`  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE auth_user_id=auth.uid() AND id_rol=6 AND NOT coalesce(flag_super_admin,false)) THEN RAISE EXCEPTION 'Marketing registra clientes mediante TikTok Live con evidencia'; END IF;
  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();`);parts.push(s);
s=get('f_post_compensacion_tiktok_cliente',6);
s=rep(s,' cliente:=public.f_post_compensacion_cliente_nuevo(p_documento,p_nombre,p_tipo_documento,p_celular,p_id_comunidad);',` IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=usuario AND id_rol=6) THEN
  cliente:=public.f_private_compensacion_marketing_cliente_crear(p_documento,p_nombre,p_tipo_documento,p_celular,p_id_comunidad);
 ELSE cliente:=public.f_post_compensacion_cliente_nuevo(p_documento,p_nombre,p_tipo_documento,p_celular,p_id_comunidad); END IF;`);parts.push(s);
s=get('f_patch_compensacion_cliente_nuevo',6);
s=rep(s,'  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();',`  usuario:=public.f_private_compensacion_cliente_nuevo_usuario();
  IF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=usuario AND id_rol=6) AND NOT EXISTS(
    SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_referencia r ON r.id_evento=e.id AND r.id_cliente=p_id
    WHERE e.id_usuario_registra=usuario AND e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS') THEN RAISE EXCEPTION 'Solo puedes editar tu cliente TikTok elegible'; END IF;`);parts.push(s);
s=get('f_post_tb_compensacion_evento_resolver',5);
s=rep(s,"  IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_decision='APROBADO' THEN",`  IF v_tipo.codigo IN('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA') THEN
    IF NOT coalesce((v_contexto->>'es_super_admin')::boolean,false) OR coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Requiere revision administrativa independiente con motivo'; END IF;
    IF coalesce(p_cantidad,1)<>1 OR coalesce(p_base_calculo,0)<>0 THEN RAISE EXCEPTION 'El caso reconoce una sola unidad'; END IF;
    PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_beneficiario,v_evento.periodo_imputacion);
    IF v_decision='APROBADO' THEN
      PERFORM public.f_private_compensacion_marketing_validar(p_id);
    END IF;
  END IF;
  IF v_tipo.codigo='PROPUESTA_INNOVACION' AND v_decision='APROBADO' THEN`);parts.push(s);
const names=[...parts.join('\n').matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(x=>x[1]);
fs.writeFileSync(path.join(root,'backend/backend_implementacion/92.compensaciones_marketing_campanas_capturas.sql'),`-- Marketing bloque 2. Requiere SQL91; tarifas y permisos asignados se conservan.
${parts.map(x=>x.trim().endsWith(';')?x:x.trim()+';').join('\n\n')}
NOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE p.proname IN(${names.map(n=>"'"+n+"'").join(',')}) ORDER BY n.nspname,p.proname;
`);console.log(names.length+' funciones');
