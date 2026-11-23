const fs=require('node:fs');
const {Client}=require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/payment-decouple-20261020';
const uri=fs.readFileSync(root+'/.env.example','utf8').match(/postgres(?:ql)?:\/\/[^\s"']+/)?.[0];const u=new URL(uri);
if(u.hostname!=='aws-0-us-east-2.pooler.supabase.com'||!decodeURIComponent(u.username).includes('ouehhtlrcvcixurgonrb'))throw Error('Development-only guard');
const c=new Client({connectionString:uri,ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:12000,application_name:'codex_dev_payment_reader_verify'});
async function main(){await c.connect();try{
 if(process.argv.includes('--refresh-reader')){
  const s=fs.readFileSync(root+'/backend/backend_implementacion/05.ruta_operacion_y_cajas.sql','utf8');
  const a=s.indexOf('CREATE OR REPLACE FUNCTION public.f_get_tb_ruta_operacion_kpi(');
  const b=s.indexOf('$$;',s.indexOf('AS $$',a));
  if(a<0||b<0)throw Error('Missing reader source');
  await c.query("SET lock_timeout='1s'; SET statement_timeout='10s'");
  await c.query(s.slice(a,b+3));
 }
 const unmigrated=[];
 if(process.argv.includes('--check-unmigrated')){
  const original=JSON.parse(fs.readFileSync(dir+'/before-functions.json','utf8')).find(d=>d.proname==='f_sync_tb_ruta_operacion_kpi_operacion'&&d.pronargs===2);
  const routes=(await c.query("SELECT ruta FROM public.v_ruta_operacion_metadata WHERE ruta NOT IN ('bcp','interbank','scotiabank','bbva','banbif') ORDER BY ruta")).rows;
  const snapshot=async()=>(await c.query(`SELECT 'box' scope,md5(jsonb_agg(to_jsonb(t) ORDER BY id)::text) hash FROM public.tb_caja_operativa t UNION ALL SELECT 'kpi',md5(jsonb_agg(to_jsonb(t) ORDER BY id)::text) FROM public.tb_ruta_operacion_kpi t ORDER BY scope`)).rows;
  for(const {ruta} of routes){
   await c.query("BEGIN; SET LOCAL lock_timeout='1s'; SET LOCAL statement_timeout='10s'; SAVEPOINT old_case");
   try{
    await c.query(original.definition);
    const old=(await c.query('SELECT public.f_sync_tb_ruta_operacion_kpi_operacion($1::varchar,NULL::bigint) result',[ruta])).rows;
    const oldState=await snapshot();
    await c.query('ROLLBACK TO SAVEPOINT old_case');
    const next=(await c.query('SELECT public.f_sync_tb_ruta_operacion_kpi_operacion($1::varchar,NULL::bigint) result',[ruta])).rows;
    const nextState=await snapshot();
    const equal=JSON.stringify(old)===JSON.stringify(next)&&JSON.stringify(oldState)===JSON.stringify(nextState);
    if(!equal)throw Error('Unmigrated route changed: '+ruta);
    unmigrated.push({ruta,equal});
   }finally{await c.query('ROLLBACK');}
  }
 }
 await c.query("BEGIN READ ONLY; SET LOCAL statement_timeout='10s'");
 const references=(await c.query("SELECT p.proname,p.pronargs FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.prosrc ~* '(FROM|JOIN|UPDATE|INTO)[[:space:]]+(public[.])?tb_ruta_operacion_kpi([[:space:](]|$)' ORDER BY 1,2")).rows;
 const views=(await c.query("SELECT schemaname,viewname FROM pg_views WHERE definition ILIKE '%tb_ruta_operacion_kpi%'")).rows;
 const materializedViews=(await c.query("SELECT schemaname,matviewname FROM pg_matviews WHERE definition ILIKE '%tb_ruta_operacion_kpi%'")).rows;
 const checks=[];
 for(const route of ['bcp','interbank','scotiabank','bbva','banbif']){
  const r=(await c.query(`SELECT (SELECT jsonb_agg(to_jsonb(v)-ARRAY['caja_recaudacion','pendiente_transferencia']) FROM public.f_get_tb_ruta_operacion_kpi_operaciones_v2($1) v) IS NOT DISTINCT FROM (SELECT jsonb_agg(to_jsonb(k)) FROM public.f_get_tb_ruta_operacion_kpi(p_ruta:=$1) k) equal`,[route])).rows[0];
  if(!r.equal)throw Error('Reader mismatch '+route);checks.push({route,equal:true});
 }
 const all=(await c.query('SELECT count(*)::int n FROM public.f_get_tb_ruta_operacion_kpi()')).rows[0];
 const permissions=(await c.query("SELECT has_function_privilege('authenticated','public.f_sync_tb_caja_operativa_despues_movimiento(bigint,bigint)','EXECUTE') authenticated,has_function_privilege('anon','public.f_sync_tb_caja_operativa_despues_movimiento(bigint,bigint)','EXECUTE') anon")).rows[0];
 if(permissions.authenticated||permissions.anon)throw Error('Internal helper unexpectedly public');
 const before=JSON.parse(fs.readFileSync(dir+'/before-functions.json','utf8'));
 fs.writeFileSync(dir+'/rollback.sql','BEGIN;\n'+before.map(x=>x.definition).join('\n')+'\nDROP FUNCTION public.f_sync_tb_caja_operativa_despues_movimiento(bigint,bigint);\nDROP VIEW public.v_ruta_operacion_metadata;\nCOMMIT;\n');
 fs.writeFileSync(dir+'/reader-verification.json',JSON.stringify({checks,allRouteRows:all.n,references,views,materializedViews,permissions,unmigrated},null,2));
 console.log(JSON.stringify({checks,allRouteRows:all.n,references,views,materializedViews,permissions,unmigrated},null,2));
 await c.query('ROLLBACK');
 }finally{await c.end();}}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
