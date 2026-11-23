const fs=require('fs');
const dir='tmp/captacion-conceptos/';
const read=n=>fs.readFileSync(dir+n+'.sql','utf8').replace(/\r\n/g,'\n');
const parts=[];const add=s=>parts.push(s);const change=(s,a,b)=>{if(!s.includes(a))throw Error('Missing '+a.slice(0,80));return s.replace(a,()=>b)};
add('-- Comisiones separadas por concepto. Instalar despues de 99 y de la evolucion de tablas 18/99.\nBEGIN;');
const separate=s=>{
 s=change(s,"CASE WHEN canal.es_live AND live.j IS NULL THEN 'EN_REVISION'\n        WHEN live.j IS NOT NULL THEN live.j->>'estado'\n        WHEN pagada.id IS NOT NULL",'CASE WHEN pagada.id IS NOT NULL');
 s=change(s,"CASE WHEN live.j IS NOT NULL THEN (live.j->>'ganancia')::numeric\n        WHEN canal.es_live THEN NULL WHEN pagada.id IS NULL THEN 0::numeric ELSE bono.ganancia END ganancia,","CASE WHEN pagada.id IS NULL THEN 0::numeric ELSE bono.ganancia END ganancia,");
 s=change(s,"CASE WHEN canal.es_live THEN (live.j->>'id_regla')::bigint ELSE bono.id_regla END id_regla","bono.id_regla, 'COMISION_REGISTRO_EFECTIVIZACION'::text concepto_codigo");
 s=change(s,"CASE WHEN canal.es_live THEN 'TIKTOK_LIVE' ELSE 'GENERAL' END canal",`CASE WHEN canal.es_live THEN 'TIKTOK_LIVE' WHEN EXISTS(
 SELECT 1 FROM public.tb_compensacion_referido r JOIN public.tb_compensacion_evento e ON e.id=r.id_evento
 WHERE r.id_cliente=c.id AND e.datos->>'cliente_creado_en_referido'='true'
 AND e.id_usuario_registra=c.id_usuario) THEN 'REFERIDO' ELSE 'GENERAL' END canal`);
 // Registro no necesita cargar ni calcular la comision LIVE para mostrar su propio concepto.
 s=s.replace(/WITH live AS MATERIALIZED \([\s\S]*?\), clientes AS MATERIALIZED \(/,'WITH clientes AS MATERIALIZED (').replace(/    LEFT JOIN live ON .*\n/,'');
 return s;
};
add(separate(read('f_private_compensacion_captacion_fuente')));
let fingerprint=read('f_private_compensacion_captacion_huella');
fingerprint=change(fingerprint,"'evidencias',(SELECT", "'evidencias',CASE WHEN j->>'concepto_codigo'='COMISION_TIKTOK_LIVE' THEN (SELECT");
fingerprint=change(fingerprint,"e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS'))::text);", "e.datos->>'flujo'='TIKTOK_CLIENTE_NUEVO_7_DIAS') ELSE NULL END)::text);");
add(fingerprint);
add(`CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_fuente_concepto(p_cliente bigint,p_colaborador bigint,p_concepto text)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth' AS $function$
DECLARE j jsonb;
BEGIN
 IF p_concepto='COMISION_REGISTRO_EFECTIVIZACION' THEN RETURN public.f_private_compensacion_captacion_fuente(p_cliente,p_colaborador); END IF;
 IF p_concepto IS DISTINCT FROM 'COMISION_TIKTOK_LIVE' THEN RAISE EXCEPTION 'Concepto de captacion invalido'; END IF;
 SELECT x INTO j FROM public.f_private_compensacion_tiktok_clientes(p_colaborador) x WHERE (x->>'id')::bigint=p_cliente;
 RETURN j||jsonb_build_object('concepto_codigo',p_concepto,'canal','TIKTOK_LIVE');
END; $function$;`);
let s=read('f_private_compensacion_captacion_revision');
s=change(s,'AND id_colaborador=(j->>\'id_colaborador\')::bigint ORDER BY',"AND id_colaborador=(j->>'id_colaborador')::bigint AND concepto_codigo=coalesce(j->>'concepto_codigo','COMISION_REGISTRO_EFECTIVIZACION') ORDER BY");
s=s.replace("j->>'canal'='TIKTOK_LIVE'","j->>'concepto_codigo'='COMISION_TIKTOK_LIVE'");
s=change(s,"RETURN jsonb_build_object('estado_aprobacion',estado,","RETURN jsonb_build_object('concepto_codigo',coalesce(j->>'concepto_codigo','COMISION_REGISTRO_EFECTIVIZACION'),'estado_aprobacion',estado,");add(s);
s=read('f_get_compensacion_captacion_revision').replace('f_get_compensacion_captacion_revision(p_cliente bigint, p_colaborador bigint)','f_get_compensacion_captacion_revision_concepto(p_cliente bigint, p_colaborador bigint,p_concepto text)').replace('f_private_compensacion_captacion_fuente(p_cliente,p_colaborador)','f_private_compensacion_captacion_fuente_concepto(p_cliente,p_colaborador,p_concepto)').replace("j->>'canal'='TIKTOK_LIVE'","p_concepto='COMISION_TIKTOK_LIVE'");
s=change(s,'r.id_colaborador=p_colaborador),','r.id_colaborador=p_colaborador AND r.concepto_codigo=p_concepto),');add(s);
s=read('f_post_compensacion_captacion_resolver').replace('p_colaborador bigint, p_version','p_colaborador bigint, p_concepto text, p_version').replace('FUNCTION public.f_post_compensacion_captacion_resolver(','FUNCTION public.f_post_compensacion_captacion_resolver_concepto(').replaceAll('f_get_compensacion_captacion_revision(p_cliente,p_colaborador)','f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto)').replace('f_private_compensacion_captacion_fuente(p_cliente,p_colaborador)','f_private_compensacion_captacion_fuente_concepto(p_cliente,p_colaborador,p_concepto)');
s=change(s,'revision(id_cliente,id_colaborador,decision','revision(id_cliente,id_colaborador,concepto_codigo,decision');s=change(s,'VALUES(p_cliente,p_colaborador,p_decision','VALUES(p_cliente,p_colaborador,p_concepto,p_decision');add(s);
s=read('f_post_compensacion_captacion_nota').replace('FUNCTION public.f_post_compensacion_captacion_nota(','FUNCTION public.f_post_compensacion_captacion_nota_concepto(').replace('p_colaborador bigint, p_nota','p_colaborador bigint, p_concepto text, p_nota').replaceAll('f_get_compensacion_captacion_revision(p_cliente,p_colaborador)','f_get_compensacion_captacion_revision_concepto(p_cliente,p_colaborador,p_concepto)');add(s);
for(const [name,args,call] of [
 ['f_get_compensacion_captacion_revision','p_cliente bigint,p_colaborador bigint',"p_cliente,p_colaborador,'COMISION_REGISTRO_EFECTIVIZACION'"],
 ['f_post_compensacion_captacion_nota','p_cliente bigint,p_colaborador bigint,p_nota text',"p_cliente,p_colaborador,'COMISION_REGISTRO_EFECTIVIZACION',p_nota"],
 ['f_post_compensacion_captacion_resolver','p_cliente bigint,p_colaborador bigint,p_version text,p_decision text,p_motivo text DEFAULT NULL',"p_cliente,p_colaborador,'COMISION_REGISTRO_EFECTIVIZACION',p_version,p_decision,p_motivo"]]) add(`CREATE OR REPLACE FUNCTION public.${name}(${args}) RETURNS jsonb LANGUAGE sql SECURITY DEFINER SET search_path TO 'pg_catalog','public','auth' AS $function$ SELECT public.${name}_concepto(${call}); $function$;`);
add(separate(read('f_get_compensacion_clientes_nuevos')));
add(read('f_get_compensacion_tiktok_clientes').replaceAll("'canal','TIKTOK_LIVE'","'canal','TIKTOK_LIVE','concepto_codigo','COMISION_TIKTOK_LIVE'"));
s=read('f_private_compensacion_captacion_linea_aprobada').replace('f_private_compensacion_captacion_fuente(cliente,p_colaborador)',"f_private_compensacion_captacion_fuente_concepto(cliente,p_colaborador,linea->>'concepto_codigo')").replace(" IF (fuente->>'canal'='TIKTOK_LIVE') IS DISTINCT FROM (linea->>'concepto_codigo'='COMISION_TIKTOK_LIVE') THEN RETURN false; END IF;\n",'');add(s);
add(read('f_private_compensacion_tiktok_detalles').replace("'CAPTACION:'||","'CAPTACION:COMISION_TIKTOK_LIVE:'||"));
s=read('f_private_compensacion_liquidacion_simular');s=change(s,"'clave_origen', 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla,",`'clave_origen', CASE WHEN ro.fuente_operacion='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS'
 THEN 'CAPTACION:COMISION_REGISTRO_EFECTIVIZACION:'||ro.id_cliente||':'||p_id_colaborador
 ELSE 'OPERACION:' || ro.id_operacion || ':REGLA:' || ro.id_regla END,`);add(s);
fs.writeFileSync(dir+'captacion.sql',parts.map(s=>s.replace(/\$function\$(\s*)$/, '$function$;$1')).join('\n\n'));

