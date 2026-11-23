const fs=require('fs'),dir='tmp/captacion-conceptos/';const read=n=>fs.readFileSync(dir+n+'.sql','utf8').replace(/\r\n/g,'\n');const parts=[];const add=s=>parts.push(s);const change=(s,a,b)=>{if(!s.includes(a))throw Error('Missing '+a.slice(0,70));return s.replace(a,()=>b)};
add(`CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_coincidencias(p_id bigint)
RETURNS SETOF jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public' AS $function$
 SELECT jsonb_build_object('id',op.id,'codigo',op.codigo_operacion_deposito_cliente,'banco',op.nombre_banco_cliente,
 'monto',op.monto_deposito_cliente,'fecha',op.fecha_pagado,'porcentaje',op.comision_servicio)
 FROM public.tb_compensacion_referido r JOIN public.tb_compensacion_evento ev ON ev.id=r.id_evento
 JOIN public.tb_operacion_proceso op ON op.id_cliente=r.id_cliente
 WHERE r.id=p_id AND public.f_private_compensacion_referido_elegible(op,r.id_cliente,r.fecha_referencia,1)
 AND op.fecha_pagado BETWEEN r.fecha_referencia AND r.fecha_referencia+interval '168 hours'
 AND op.monto_deposito_cliente=(ev.datos#>>'{declaracion_referido,monto}')::numeric
 AND op.id_banco_cliente=(ev.datos#>>'{declaracion_referido,id_banco}')::bigint
 AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada el WHERE el.id_operacion_proceso=op.id)
 AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion ro WHERE ro.id_operacion=op.id AND ro.id_evento<>r.id_evento)
 AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_evento_referencia er JOIN public.tb_compensacion_evento e ON e.id=er.id_evento
 JOIN public.tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE er.id_operacion=op.id AND t.categoria='REFERIDO'
 AND er.id_evento<>r.id_evento AND e.estado_evento IN('PENDIENTE','APROBADO','LIQUIDADO'))
 ORDER BY op.fecha_pagado,op.id;
 $function$;
CREATE OR REPLACE FUNCTION public.f_private_compensacion_referido_match(p_id bigint)
RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public' AS $function$
 WITH candidatos AS MATERIALIZED(SELECT j FROM public.f_private_compensacion_referido_coincidencias(p_id) j),
 resumen AS(SELECT count(*) n,coalesce(jsonb_agg(j),'[]') items FROM candidatos)
 SELECT jsonb_build_object('estado',CASE WHEN ev.datos->'declaracion_referido' IS NULL THEN 'REQUIERE_DATOS'
 WHEN n=1 THEN 'ENCONTRADO' WHEN n>1 THEN 'AMBIGUO' WHEN now()>r.fecha_referencia+interval '168 hours' THEN 'VENCIDO' ELSE 'ESPERANDO' END,
 'cantidad',n,'operacion',CASE WHEN n=1 THEN items->0 ELSE NULL END)
 FROM resumen CROSS JOIN public.tb_compensacion_referido r JOIN public.tb_compensacion_evento ev ON ev.id=r.id_evento WHERE r.id=p_id;
 $function$;`);
let s=read('f_post_tb_compensacion_referido');
s=change(s,"  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;", "  v_id_actor := (v_contexto ->> 'id_usuario')::bigint;\n  p_fecha_referencia:=now(); -- El plazo nace al registrar, no de una fecha elegida por el cliente.");
s=change(s,"'id_cliente', v_cliente.id,", "'flujo_referido','MATCH_7_DIAS_V2',\n      'id_cliente', v_cliente.id,");add(s);
s=read('f_post_compensacion_referido_declaracion');
s=change(s,'v_anterior jsonb;','v_anterior jsonb; v_ctx jsonb; v_nuevo boolean:=false; v_cliente bigint;');
s=change(s,"PERFORM public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');","v_ctx:=public.f_private_compensacion_contexto('REFERIDOS','REGISTRAR');\n  IF btrim(coalesce(p_dni,'')) !~ '^[0-9]{8}$' THEN RAISE EXCEPTION 'Ingresa un DNI de 8 digitos'; END IF;");
s=change(s,'  -- La función base serializa',`  -- Serializa altas por documento; un cliente antiguo nunca cambia de captador.
  PERFORM pg_advisory_xact_lock(hashtextextended('CLIENTE:DNI:'||btrim(p_dni),0));
  SELECT id INTO v_cliente FROM public.tb_cliente WHERE tipo_documento=1 AND numero_documento=btrim(p_dni);
  IF v_cliente IS NULL THEN
    BEGIN
      PERFORM public.f_post_tb_cliente(1,btrim(p_dni),btrim(p_nombre),NULL,
       (SELECT id FROM public.tb_comunidad WHERE upper(btrim(nombre))='ATK1' LIMIT 1),
       (SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' LIMIT 1),(v_ctx->>'id_usuario')::bigint);
      v_nuevo:=true;
    EXCEPTION WHEN unique_violation THEN
      IF NOT EXISTS(SELECT 1 FROM public.tb_cliente WHERE tipo_documento=1 AND numero_documento=btrim(p_dni)) THEN RAISE; END IF;
    END;
  END IF;
  -- La función base serializa`);
s=change(s,"jsonb_build_object('declaracion_referido',v_declaracion)","jsonb_build_object('declaracion_referido',v_declaracion,'cliente_creado_en_referido',v_nuevo,'flujo_referido','MATCH_7_DIAS_V2')");add(s);
s=read('f_get_tb_compensacion_referido');s=change(s,'r.*,','r.*,\n      public.f_private_compensacion_referido_match(r.id) AS coincidencia,');add(s);
s=read('f_get_compensacion_referido_operacion');s=change(s,"  IF v_referido.estado_referido NOT IN ('PENDIENTE','VALIDADO') THEN RETURN NULL; END IF;",`  IF v_referido.estado_referido NOT IN ('PENDIENTE','VALIDADO') THEN RETURN NULL; END IF;
  IF v_referido.estado_referido='PENDIENTE' THEN
    RETURN public.f_private_compensacion_referido_match(p_id)->'operacion';
  END IF;`);add(s);
s=read('f_post_tb_compensacion_referido_resolver');s=change(s,"    -- Solo pendientes: la referencia y la tarifa capturada permanecen intactas.",`    PERFORM pg_advisory_xact_lock(hashtextextended('REFERIDO:OPERACION:'||p_id_operacion,0));
    IF NOT EXISTS(SELECT 1 FROM public.f_private_compensacion_referido_coincidencias(p_id) j WHERE (j->>'id')::bigint=p_id_operacion) THEN
      RAISE EXCEPTION 'No coincide: requiere DNI, monto, banco y efectivizacion pagada al 1%% dentro de los siete dias posteriores al registro'; END IF;
    UPDATE public.tb_compensacion_evento SET datos=datos||jsonb_build_object('flujo_referido','MATCH_7_DIAS_V2') WHERE id=v_referido.id_evento;
    -- Solo pendientes: la referencia y la tarifa capturada permanecen intactas.`);add(s);
s=read('f_private_compensacion_referido_validar');s=change(s," IF v_ref.id_evento=p_evento AND EXISTS("," IF v_ev.datos->>'flujo_referido'='MATCH_7_DIAS_V2' OR NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_evento=p_evento) THEN\n   IF NOT EXISTS(SELECT 1 FROM public.f_private_compensacion_referido_coincidencias(v_ref.id) j WHERE (j->>'id')::bigint=v_op.id) THEN RAISE EXCEPTION 'La operacion no coincide con la declaracion dentro de siete dias'; END IF;\n ELSIF v_ref.id_evento=p_evento AND EXISTS(");add(s);
s=read('f_post_compensacion_referido_validar');s=change(s,"  IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'Selecciona una operacion elegible'; END IF;",`  IF p_id_operacion IS NULL THEN p_id_operacion:=(public.f_private_compensacion_referido_match(p_id)#>>'{operacion,id}')::bigint; END IF;
  IF p_id_operacion IS NULL THEN RAISE EXCEPTION 'No hay una coincidencia unica; revisa la declaracion'; END IF;`);
s=change(s,"IF enlace IS NULL OR length(enlace)>250 OR enlace !~ '^https://[^[:space:]]+$' THEN","IF enlace IS NOT NULL AND (length(enlace)>250 OR enlace !~ '^https://[^[:space:]]+$') THEN");s=change(s,'IF existente IS NULL THEN','IF existente IS NULL AND enlace IS NOT NULL THEN');add(s);
s=read('f_private_compensacion_atc_trazabilidad_validar');s=change(s,"  IF tipo.categoria<>'CALIFICACION' AND NOT EXISTS",`  IF tipo.categoria='REFERIDO' AND ev.datos->>'flujo_referido'='MATCH_7_DIAS_V2' THEN
    IF NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido rr
      CROSS JOIN LATERAL public.f_private_compensacion_referido_coincidencias(rr.id) j
      JOIN public.tb_compensacion_evento_referencia er ON er.id_operacion=(j->>'id')::bigint AND er.id_evento=ev.id
      WHERE rr.id_evento=ev.id) THEN RAISE EXCEPTION 'El referido no coincide con su efectivizacion dentro de siete dias'; END IF;
    RETURN;
  END IF;
  IF tipo.categoria<>'CALIFICACION' AND NOT EXISTS`);add(s);
s=read('f_private_compensacion_referido_confirmar');s=change(s,' ON CONFLICT (id_operacion) DO NOTHING;',` ON CONFLICT (id_operacion) DO NOTHING;
 IF NOT FOUND AND NOT EXISTS(SELECT 1 FROM public.tb_compensacion_referido_operacion WHERE id_operacion=v_op.id AND id_evento=p_evento) THEN
  RAISE EXCEPTION 'La operacion ya fue consumida por otro referido'; END IF;`);add(s);
s=read('f_private_compensacion_administracion_revision');s=change(s,"OR e.fuente='CLIENTE' AND t.codigo<>'TIKTOK_LIVE'","OR e.fuente='CLIENTE' AND t.codigo NOT IN('TIKTOK_LIVE','REFERIDO')");add(s);
s=read('f_post_compensacion_referido_efectivizacion');s=s.slice(0,s.indexOf('AS $function$'))+"AS $function$ BEGIN RAISE EXCEPTION 'Registra un nuevo referido para otra visita u operacion; cada declaracion tiene su plazo de siete dias'; END; $function$;";add(s);
fs.writeFileSync(dir+'referidos.sql',parts.join('\n\n'));
const sql=fs.readFileSync(dir+'captacion.sql','utf8')+'\n\n'+parts.map(s=>s.replace(/\$function\$(\s*)$/, '$function$;$1')).join('\n\n');
const names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(m=>m[1]);
const grants=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)\(([^]*?)\)\s*RETURNS/gi)].map(m=>{
 const types=m[2].split(',').map(a=>a.trim().replace(/^\w+\s+/,'').replace(/\s+DEFAULT[\s\S]*$/i,'')).join(',');
 return `REVOKE ALL ON FUNCTION public.${m[1]}(${types}) FROM PUBLIC,anon,authenticated;`+(m[1].startsWith('f_private')?'':`\nGRANT EXECUTE ON FUNCTION public.${m[1]}(${types}) TO authenticated;`);
});
fs.writeFileSync('backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql',sql+'\n\n'+grants.join('\n')+`\nNOTIFY pgrst, 'reload schema';\nCOMMIT;\n\nSELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement\nFROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace\nWHERE p.proname IN (${names.map(n=>"'"+n+"'").join(',')})\nORDER BY n.nspname,p.proname;\n`);

