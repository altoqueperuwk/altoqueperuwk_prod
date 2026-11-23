const fs=require('node:fs'),path=require('node:path'),root=path.resolve(__dirname,'..');
const read=n=>fs.readFileSync(path.join(root,'tmp/administracion-bloque-4',n+'.sql'),'utf8').replaceAll('\r\n','\n');
const replace=(s,a,b)=>{if(!s.includes(a))throw Error('Ancla ausente: '+a.slice(0,100));return s.replace(a,()=>b)};
const output=new Map(); const add=(n,s)=>output.set(n,s);
let s=read('f_private_compensacion_contexto');
s=replace(s,"'CALIFICACIONES','TARJETAS','AUDITORIA') OR v_recurso LIKE 'BONO:%') THEN","'CALIFICACIONES','TARJETAS','AUDITORIA','INCIDENCIAS') OR v_recurso LIKE 'BONO:%') THEN");
s=replace(s,"WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia' WHEN 'LLAMADAS'", "WHEN 'INCIDENCIAS' THEN '/compensaciones/incidencias' WHEN 'ASISTENCIA' THEN '/compensaciones/asistencia' WHEN 'LLAMADAS'");add('f_private_compensacion_contexto',s);
s=replace(s,"    IF v_recurso='BONO:RECUPERACION_CLIENTE'", "    IF v_recurso='BONO:CUADRE_PERFECTO' THEN v_ruta:='/compensaciones/auditoria-activa'; END IF;\n    IF v_recurso='BONO:RECUPERACION_CLIENTE'");add('f_private_compensacion_contexto',s);
s=read('f_private_compensacion_administracion_revision');s=replace(s,"t.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL')", "t.codigo IN('AUDITORIA_ACTIVA','DETECCION_ERROR_PAGO','OPERACION_EXTRA','DETECCION_ERROR_MANUAL','CUADRE_PERFECTO')");add('f_private_compensacion_administracion_revision',s);
s=read('f_private_compensacion_incidencia_validar_alcance');
s=replace(s,"  IF COALESCE(p_bloquear, false) THEN",`  IF COALESCE(p_bloquear,false) THEN
    PERFORM pe.id FROM public.tb_compensacion_periodo pe WHERE pe.periodo=(SELECT periodo_imputacion FROM public.tb_compensacion_evento WHERE id=p_id_evento) ORDER BY pe.id FOR UPDATE;
  END IF;
  IF COALESCE(p_bloquear, false) THEN`);
s=replace(s,"  IF v_accion IN ('REVISAR', 'APROBAR') THEN",`  IF v_accion<>'CONSULTAR' THEN
    PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);
    IF v_evento.id_colaborador_beneficiario IS NOT NULL THEN PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_beneficiario,v_evento.periodo_imputacion); END IF;
  END IF;
  IF v_accion IN('REVISAR','APROBAR') AND ((v_contexto->>'id_usuario')::bigint=v_evento.id_usuario_registra OR v_id_colaborador_actor IN(v_evento.id_colaborador_beneficiario,v_evento.id_colaborador_responsable)) THEN
    RAISE EXCEPTION 'La incidencia requiere un revisor independiente del autor, reportante y responsable'; END IF;
  IF v_accion IN ('REVISAR', 'APROBAR') THEN`);add('f_private_compensacion_incidencia_validar_alcance',s);
// ATC recibe la misma condicion cronologica expresamente acordada para uniforme/indisciplina.
s=read('f_private_compensacion_facturacion_descuento_incidente').replaceAll('f_private_compensacion_facturacion_descuento_incidente','f_private_compensacion_atc_descuento_incidente').replaceAll('FAC_UNIFORME','ATC_UNIFORME').replaceAll('FAC_INDISCIPLINA','ATC_INDISCIPLINA').replaceAll('FACTURACION','ATENCION_CLIENTE').replaceAll('Facturacion','ATC');
add('f_private_compensacion_atc_descuento_incidente',s+`;\nREVOKE ALL ON FUNCTION public.f_private_compensacion_atc_descuento_incidente(bigint) FROM PUBLIC,anon,authenticated;`);
s=read('f_post_tb_compensacion_incidencia_resolver');
s=replace(s,"  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL THEN", "  IF coalesce(length(btrim(p_comentario)),0)<10 THEN RAISE EXCEPTION 'Explica el motivo de la decision (minimo diez caracteres)'; END IF;\n  IF v_decision = 'RECHAZADO' AND NULLIF(TRIM(p_comentario), '') IS NULL THEN");
s=replace(s,"  IF v_decision = 'APROBADO' THEN\n    -- Orden fijo:",`  IF v_decision='APROBADO' AND NOT EXISTS(SELECT 1 FROM jsonb_array_elements(v_evento.evidencia) x WHERE x->>'url' ~ '^https://[^[:space:]]+$') THEN RAISE EXCEPTION 'Adjunta evidencia HTTPS verificable antes de aprobar'; END IF;
  IF v_decision = 'APROBADO' THEN
    -- Orden fijo:`);
s=replace(s,"    IF v_penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN",`    IF v_penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA') THEN
      v_importe_descuento:=public.f_private_compensacion_atc_descuento_incidente(p_id);
      v_snapshot:=v_snapshot||jsonb_build_object('importe_descuento',v_importe_descuento,'politica_descuento','ATC_CRONOLOGICO_V1','recalcular_en_preliquidacion',true);
    END IF;
    IF v_penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA') THEN`);add('f_post_tb_compensacion_incidencia_resolver',s);
s=read('f_private_compensacion_liquidacion_simular');
s=replace(s,"      WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')", "      WHEN penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA') THEN public.f_private_compensacion_atc_descuento_incidente(ev.id)\n      WHEN penalidad.codigo IN('FAC_UNIFORME','FAC_INDISCIPLINA')");
s=replace(s,"penalidad.codigo IN('JEFE_UNIFORME','JEFE_INDISCIPLINA','FAC_UNIFORME','FAC_INDISCIPLINA','MKT_UNIFORME','MKT_INDISCIPLINA') AS cronologico", "penalidad.codigo IN('ATC_UNIFORME','ATC_INDISCIPLINA','JEFE_UNIFORME','JEFE_INDISCIPLINA','FAC_UNIFORME','FAC_INDISCIPLINA','MKT_UNIFORME','MKT_INDISCIPLINA') AS cronologico");add('f_private_compensacion_liquidacion_simular',s);
s=read('f_post_tb_compensacion_incidencia_descargo');
s=replace(s,'id_rol IN(2,6)','id_rol IN(2,4,5,6)');
s=replace(s,"    ELSE PERFORM public.f_private_compensacion_pagos_perfil((v_contexto->>'id_colaborador')::bigint); END IF;", "    ELSIF EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=(v_contexto->>'id_usuario')::bigint AND id_rol=2) THEN PERFORM public.f_private_compensacion_pagos_perfil((v_contexto->>'id_colaborador')::bigint); END IF;");
s=replace(s,"  IF v_evento.estado_evento <> 'PENDIENTE' THEN", "  PERFORM public.f_private_compensacion_pagos_periodo_editable(v_evento.id_colaborador_responsable,v_evento.periodo_imputacion);\n  IF v_evento.estado_evento <> 'PENDIENTE' THEN");add('f_post_tb_compensacion_incidencia_descargo',s);
s=read('f_post_tb_compensacion_incidencia_enviar');s=replace(s,"  IF v_evento.estado_evento <> 'BORRADOR' THEN", "  IF v_evento.estado_evento='PENDIENTE' AND v_evento.id_usuario_registra=v_id_actor THEN RETURN jsonb_build_object('id',p_id,'estado_evento','PENDIENTE'); END IF;\n  IF v_evento.estado_evento <> 'BORRADOR' THEN");add('f_post_tb_compensacion_incidencia_enviar',s);
s=read('f_post_tb_compensacion_incidencia');
s=replace(s,'  v_ref jsonb;','  v_ref jsonb;\n  v_solicitud jsonb; v_previo public.tb_compensacion_evento%ROWTYPE;');
s=replace(s,"  IF EXISTS (\n    SELECT 1 FROM public.tb_compensacion_periodo pe",`  PERFORM public.f_private_compensacion_pagos_periodo_editable(p_id_colaborador_responsable,date_trunc('month',v_fecha)::date);
  IF nullif(btrim(p_clave_origen),'') IS NOT NULL THEN
    v_solicitud:=jsonb_build_object('tipo',p_id_tipo_evento,'penalidad',p_id_penalidad_tipo,'responsable',p_id_colaborador_responsable,'reportante',v_id_reportante,'fecha',p_fecha_evento,'motivo',p_motivo,'titulo',p_titulo,'evidencia',p_evidencia,'referencias',p_referencias);
    PERFORM pg_advisory_xact_lock(hashtextextended('incidencia:captura:'||v_id_actor||':'||p_clave_origen,0));
    SELECT * INTO v_previo FROM public.tb_compensacion_evento WHERE fuente=p_fuente AND clave_origen=p_clave_origen FOR UPDATE;
    IF v_previo.id IS NOT NULL THEN
      IF v_previo.id_usuario_registra IS DISTINCT FROM v_id_actor OR v_previo.datos->'solicitud_admin_b4' IS DISTINCT FROM v_solicitud THEN RAISE EXCEPTION 'La clave ya pertenece a otra captura'; END IF;
      RETURN jsonb_build_object('id',v_previo.id,'estado_evento',v_previo.estado_evento);
    END IF;
  END IF;
  FOR v_ref IN SELECT value FROM jsonb_array_elements(p_referencias) WHERE value->>'tipo_referencia'='OPERACION' ORDER BY (value->>'id_operacion')::bigint LOOP
    PERFORM pg_advisory_xact_lock(hashtextextended('incidencia:hecho:'||v_penalidad.codigo||':'||p_id_colaborador_responsable||':'||(v_ref->>'id_operacion'),0));
    IF EXISTS(SELECT 1 FROM public.tb_compensacion_evento e JOIN public.tb_compensacion_evento_referencia r ON r.id_evento=e.id
      LEFT JOIN public.tb_compensacion_penalidad_tipo pt ON pt.id=e.id_penalidad_tipo
      WHERE r.id_operacion=(v_ref->>'id_operacion')::bigint AND e.id_colaborador_responsable=p_id_colaborador_responsable
        AND coalesce(e.datos#>>'{penalidad_tipo_snapshot,codigo}',pt.codigo)=v_penalidad.codigo AND e.estado_evento IN('BORRADOR','PENDIENTE','APROBADO','LIQUIDADO')) THEN RAISE EXCEPTION 'Ya existe un expediente de este concepto, responsable y operacion'; END IF;
  END LOOP;
  IF EXISTS (
    SELECT 1 FROM public.tb_compensacion_periodo pe`);
s=replace(s,"  RETURN jsonb_build_object(\n    'id', v_id,","  IF v_solicitud IS NOT NULL THEN UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('solicitud_admin_b4',v_solicitud) WHERE id=v_id; END IF;\n  RETURN jsonb_build_object(\n    'id', v_id,");add('f_post_tb_compensacion_incidencia',s);
s=read('f_private_compensacion_facturacion_auditoria_bloquear');s=replace(s,"  IF ev.estado_evento<>'PENDIENTE' THEN", "  PERFORM public.f_private_compensacion_pagos_periodo_editable(ev.id_colaborador_beneficiario,mes);\n  IF ev.estado_evento<>'PENDIENTE' THEN");add('f_private_compensacion_facturacion_auditoria_bloquear',s);
s=read('f_post_compensacion_facturacion_auditoria_resolver');s=replace(s,"OR nullif(btrim(p_comentario),'') IS NULL THEN", "OR coalesce(length(btrim(p_comentario)),0)<10 THEN");s=replace(s,"OR ev.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint THEN", "OR ev.id_colaborador_beneficiario=(ctx->>'id_colaborador')::bigint OR ev.id_colaborador_responsable=(ctx->>'id_colaborador')::bigint THEN");add('f_post_compensacion_facturacion_auditoria_resolver',s);
for(const name of ['f_get_compensacion_pagos_control','f_post_compensacion_pagos_cuadre']){s=read(name);s=replace(s,"ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');", "ctx:=public.f_private_compensacion_contexto('RESUMEN','CONSULTAR');\n IF coalesce((ctx->>'es_super_admin')::boolean,false) THEN PERFORM public.f_private_compensacion_contexto('AUDITORIA','CONSULTAR'); END IF;");add(name,s)}
s=read('f_post_compensacion_pagos_voucher_revisar');s=replace(s," UPDATE public.tb_compensacion_pagos_entrega SET historial=", " IF r.estado=p_estado AND r.id_usuario_revisa=(ctx->>'id_usuario')::bigint AND r.motivo_revision=btrim(p_motivo) THEN RETURN jsonb_build_object('id',r.id,'estado',r.estado); END IF;\n UPDATE public.tb_compensacion_pagos_entrega SET historial=");add('f_post_compensacion_pagos_voucher_revisar',s);
const extra=fs.readFileSync(path.join(root,'scripts/administracion-bloque-4-revision.sql.txt'),'utf8');
const names=[...output.keys(),'f_private_compensacion_incidencia_revision_admin','f_get_compensacion_incidencia_revision_admin','f_post_compensacion_incidencia_revision_admin','f_post_compensacion_auditoria_revision'];
const sql='-- Administracion bloque 4. Requiere SQL96. Sin tablas nuevas ni tarifas modificadas.\n'+[...output.values()].join(';\n')+';\n'+extra+`\nNOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE p.proname IN(${names.map(n=>"'"+n+"'").join(',')}) ORDER BY n.nspname,p.proname;
`;
fs.writeFileSync(path.join(root,'backend/backend_implementacion/97.compensaciones_administracion_incidencias_auditoria.sql'),sql); console.log(names.length+' funciones preparadas');
