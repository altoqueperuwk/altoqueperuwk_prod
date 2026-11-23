// Only the explicitly configured development database. Defaults to transactional dry run.
const fs=require('node:fs');
const path=require('node:path');
const {connection,root,artifactDir}=require('./db-development.cjs');
const pg=process.env.ATC_PG_MODULE||'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg';
const client=connection(pg);
const selected={
 '27':['f_private_compensacion_evento_validar_alcance','f_get_tb_compensacion_evento','f_post_tb_compensacion_evento','f_post_tb_compensacion_evento_enviar','f_post_tb_compensacion_evento_resolver'],
 '53':['f_private_compensacion_safetypay_panel_contexto','f_private_compensacion_atc_safetypay_filas','f_get_compensacion_atc_safetypay_panel'],
 '55':['f_get_compensacion_cliente_nuevo_validar','f_post_compensacion_cliente_nuevo','f_get_compensacion_clientes_nuevos'],
 '56':['f_patch_compensacion_cliente_nuevo'],
 '57':['f_private_compensacion_cliente_nuevo_operacion_estado'],
 '58':['f_private_compensacion_tiktok_clientes','f_post_compensacion_tiktok_cuota_resolver','f_get_compensacion_tiktok_clientes','f_private_compensacion_tiktok_detalles']
};
const base=path.join(root,'backend/backend_implementacion');
const read=prefix=>fs.readFileSync(path.join(base,fs.readdirSync(base).find(n=>n.startsWith(prefix+'.'))),'utf8');
function functions(text,names){
 return names.map(name=>{
  const re=new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;','g');
  const matches=[...text.matchAll(re)];
  if(matches.length!==1)throw Error('Function extraction mismatch: '+name);
  return matches[0][0];
 }).join('\n');
}
function acl(text,names){return [...text.matchAll(/^(?:REVOKE|GRANT)\s[\s\S]*?;/gm)].map(m=>m[0]).filter(s=>names.some(n=>s.includes('public.'+n+'('))).join('\n');}
function migration(text){return text.replace(/^BEGIN;\s*$/gm,'').replace(/^COMMIT;\s*$/gm,'');}
(async()=>{
 await client.connect();
 const dir=artifactDir('ATC-INSTALL');
 try{
  await client.query("BEGIN; SET LOCAL lock_timeout='3s'; SET LOCAL statement_timeout='90s'");
  const before=(await client.query("SELECT p.proname,pg_get_function_identity_arguments(p.oid) args,pg_get_functiondef(p.oid) definition,p.proacl::text acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND (p.proname LIKE '%compensacion%' OR p.proname='f_get_tb_navegacion_x_usuario')")).rows;
  fs.writeFileSync(path.join(dir,'functions-before.json'),JSON.stringify(before,null,2));
  const admin=(await client.query("SELECT u.auth_user_id FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado WHERE u.id_rol=1 AND u.auth_user_id IS NOT NULL AND upper(btrim(e.nombre))='ACTIVO' ORDER BY u.id LIMIT 1")).rows[0];
  if(!admin)throw Error('No active administrator identity');
  await client.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[admin.auth_user_id,JSON.stringify({sub:admin.auth_user_id,role:'authenticated'})]);
  const applied=[];
  const remaining=process.argv.includes('--trace-prizes');
  for(const prefix of remaining?[]:['27','53','57','55','56','58']){
   const text=read(prefix),names=selected[prefix];
   await client.query(functions(text,names));
   await client.query(acl(text,names));
   applied.push(prefix);
  }
  for(const prefix of remaining?['75','78','79']:['73','74','75','76','77']){
   await client.query(migration(read(prefix)));applied.push(prefix);
  }
  const ready=(await client.query("SELECT to_regprocedure('public.f_private_compensacion_seguimiento_ciclo(integer)') IS NOT NULL worker,to_regprocedure('public.f_get_compensacion_mis_bonos_descuentos(date,text,text,text,integer,integer,text,date,date,text)') IS NOT NULL filtros")).rows[0];
  const commit=process.argv.includes('--commit');
  await client.query(commit?'COMMIT':'ROLLBACK');
  fs.writeFileSync(path.join(dir,'result.json'),JSON.stringify({environment:'development',committed:commit,applied,ready},null,2));
  console.log(JSON.stringify({dir,committed:commit,applied,ready},null,2));
 }catch(e){await client.query('ROLLBACK').catch(()=>{});fs.writeFileSync(path.join(dir,'failure.json'),JSON.stringify({committed:false,error:e.message,code:e.code}));throw e;}finally{await client.end();}
})().catch(e=>{console.error(e.message);process.exitCode=1;});
