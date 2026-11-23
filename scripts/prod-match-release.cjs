const fs=require('node:fs');
const {make}=require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/match-release-prod-20261021';
const items=[['05.ruta_operacion_y_cajas.sql','f_lock_tb_cajas_operativas'],['04.pago_deuda.sql','f_lock_tb_pago_deuda_familia'],['04.pago_deuda.sql','f_patch_tb_pago_deuda_match'],['04.pago_deuda.sql','f_patch_tb_pago_deuda_salida'],['04.pago_deuda.sql','f_patch_tb_pago_deuda_pagado'],['05.ruta_operacion_y_cajas.sql','f_post_tb_operacion_caja_desde_proceso']];
const norm=s=>s.replace(/\r\n/g,'\n').trim();
const body=s=>s.match(/AS (\$[^$]*\$)([\s\S]*)\1;?\s*$/)?.[2];
const extract=(file,name)=>{const s=fs.readFileSync(root+'/backend/backend_implementacion/'+file,'utf8'),a=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'('),b=s.indexOf('$$;',s.indexOf('AS $$',a));if(a<0||b<0)throw Error('Missing '+name);return s.slice(a,b+3);};
const names=items.map(x=>x[1]);
const query=`SELECT p.oid::text,p.proname,pg_get_function_identity_arguments(p.oid) args,pg_get_function_result(p.oid) result,pg_get_functiondef(p.oid) definition,p.prosrc body,p.proacl::text acl,p.proconfig,p.prosecdef,p.proowner::text owner FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname=ANY($1::text[]) ORDER BY p.proname`;
async function main(){fs.mkdirSync(dir,{recursive:true});const c=make();await c.connect();try{
 if(process.argv.includes('--audit')){
  if(fs.existsSync(dir+'/before.json'))throw Error('Preserve existing backup');
  await c.query("BEGIN READ ONLY; SET LOCAL statement_timeout='10s'");
  const before=(await c.query(query,[names])).rows;
  const devBefore=JSON.parse(fs.readFileSync(root+'/archivo-historico/outputs/match-concurrency-dev-20261021/before-functions.json','utf8'));
  const compare=before.map(x=>({name:x.proname,sameAsTestedBaseline:norm(x.body)===norm(body(devBefore.find(y=>y.proname===x.proname)?.definition)||'')}));
  fs.writeFileSync(dir+'/before.json',JSON.stringify(before,null,2));
  fs.writeFileSync(dir+'/rollback.sql','BEGIN;\n'+before.map(x=>x.definition+';').join('\n')+'\nDROP FUNCTION IF EXISTS public.f_lock_tb_pago_deuda_familia(bigint,bigint);\nDROP FUNCTION IF EXISTS public.f_lock_tb_cajas_operativas(bigint[]);\nCOMMIT;\n');
  const health=(await c.query("SELECT count(*) FILTER (WHERE cardinality(pg_blocking_pids(pid))>0)::int blocked,count(*) FILTER (WHERE state='idle in transaction')::int idle_in_transaction FROM pg_stat_activity WHERE datname=current_database() AND pid<>pg_backend_pid()")).rows[0];
  fs.writeFileSync(dir+'/audit.json',JSON.stringify({environment:'production',compare,health},null,2));console.log(JSON.stringify({compare,health},null,2));await c.query('ROLLBACK');
 }
 if(process.argv.includes('--deploy')){
  if(fs.existsSync(dir+'/deployed.json'))throw Error('Already deployed');
  const before=JSON.parse(fs.readFileSync(dir+'/before.json','utf8')),audit=JSON.parse(fs.readFileSync(dir+'/audit.json','utf8'));
  if(before.length!==4||audit.compare.some(x=>!x.sameAsTestedBaseline))throw Error('Production baseline differs; review before deployment');
  const current=(await c.query(query,[names])).rows;if(JSON.stringify(current)!==JSON.stringify(before))throw Error('Production changed since audit');
  const candidates=items.map(([file,name])=>{const source=extract(file,name),old=before.find(x=>x.proname===name);return {file,name,sql:old?old.definition.replace(/AS (\$[^$]*\$)[\s\S]*\1;?\s*$/,()=>`AS $match_release$${body(source)}$match_release$;`):source};});
  fs.writeFileSync(dir+'/candidates.json',JSON.stringify(candidates,null,2));
  fs.writeFileSync(dir+'/deploy.sql','BEGIN;\n'+candidates.map(x=>x.sql).join('\n')+'\nREVOKE ALL ON FUNCTION public.f_lock_tb_pago_deuda_familia(bigint,bigint),public.f_lock_tb_cajas_operativas(bigint[]) FROM PUBLIC,anon,authenticated;\nCOMMIT;\n');
  await c.query("BEGIN; SET LOCAL lock_timeout='1500ms'; SET LOCAL statement_timeout='12s'");
  try{
   for(const x of candidates)await c.query(x.sql);
   await c.query('REVOKE ALL ON FUNCTION public.f_lock_tb_pago_deuda_familia(bigint,bigint),public.f_lock_tb_cajas_operativas(bigint[]) FROM PUBLIC,anon,authenticated');
   const after=(await c.query(query,[names])).rows;
   for(const old of before){const next=after.find(x=>x.proname===old.proname);for(const field of ['oid','args','result','acl','proconfig','prosecdef','owner'])if(JSON.stringify(next[field])!==JSON.stringify(old[field]))throw Error('Contract/security changed '+old.proname+' '+field);}
   for(const x of candidates)if(norm(after.find(y=>y.proname===x.name).body)!==norm(body(x.sql)))throw Error('Body mismatch '+x.name);
   const permissions=(await c.query("SELECT has_function_privilege('anon','public.f_lock_tb_cajas_operativas(bigint[])','EXECUTE') a,has_function_privilege('authenticated','public.f_lock_tb_cajas_operativas(bigint[])','EXECUTE') b,has_function_privilege('anon','public.f_lock_tb_pago_deuda_familia(bigint,bigint)','EXECUTE') c,has_function_privilege('authenticated','public.f_lock_tb_pago_deuda_familia(bigint,bigint)','EXECUTE') d")).rows[0];if(Object.values(permissions).some(Boolean))throw Error('Internal helper exposed');
   // Read-only KPI smoke checks: never execute financial actions in production.
   const smoke=[];for(const route of ['bcp','interbank','scotiabank','bbva','banbif']){const rows=(await c.query('SELECT ruta FROM public.f_get_tb_ruta_operacion_kpi_operaciones_v2($1)',[route])).rows;smoke.push({route,rows:rows.length});}
   await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');
   fs.writeFileSync(dir+'/deployed.json',JSON.stringify({environment:'production',at:new Date().toISOString(),functions:after.map(x=>({name:x.proname,args:x.args,config:x.proconfig})),contractsPreserved:true,helperPermissions:permissions,smoke,committed:true},null,2));
   const post=(await c.query(query,[names])).rows;fs.writeFileSync(dir+'/post.json',JSON.stringify(post,null,2));console.log(JSON.stringify({committed:true,functions:post.map(x=>x.proname),smoke}));
  }catch(e){await c.query('ROLLBACK');throw e;}
 }
 if(process.argv.includes('--verify')){
  await c.query("BEGIN READ ONLY; SET LOCAL statement_timeout='10s'");
  const expected=JSON.parse(fs.readFileSync(dir+'/post.json','utf8')),actual=(await c.query(query,[names])).rows;
  if(JSON.stringify(expected)!==JSON.stringify(actual))throw Error('Function drift after deployment');
  const assisted=(await c.query(query,[['f_get_tb_operacion_asistida_bandeja']])).rows;
  if(assisted.length!==1||norm(assisted[0].body)!==norm(body(extract('11.operaciones_asistidas_pos_linkpago.sql','f_get_tb_operacion_asistida_bandeja'))))throw Error('Assisted hotfix not aligned with source');
  fs.writeFileSync(dir+'/assisted-current.json',JSON.stringify(assisted,null,2));
  await c.query('ROLLBACK');console.log('Six deployed definitions and previous POS hotfix verified');
 }
 }finally{await c.end();}}
main().catch(e=>{console.error(e.code||'',e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NO_SECRET__','[redacted]'));process.exitCode=1;});
