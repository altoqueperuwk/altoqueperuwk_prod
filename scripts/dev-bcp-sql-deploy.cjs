// Guarded development deployment: compare outputs in one repeatable-read snapshot.
const fs = require('node:fs');
const {Client}=require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const root='D:/empresa/altoqueperuwk_prod', dir=root+'/archivo-historico/outputs/sql-bcp-performance-20261020';
const uri=fs.readFileSync(root+'/.env.example','utf8').match(/postgres(?:ql)?:\/\/[^\s"']+/)?.[0];
const u=new URL(uri);
if(u.hostname!=='aws-0-us-east-2.pooler.supabase.com'||!decodeURIComponent(u.username).includes('ouehhtlrcvcixurgonrb'))throw Error('Development-only guard');
const client=new Client({connectionString:uri,ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:15000,application_name:'codex_dev_bcp_sql_deploy'});
const before=JSON.parse(fs.readFileSync(dir+'/before-functions.json','utf8'));
const names=before.map(x=>x.proname).filter(x=>!x.includes('kpi_operaciones'));
const source=name=>root+'/backend/backend_implementacion/'+(name.includes('gastos')?'05.ruta_operacion_y_cajas.sql':'10.retenciones_scotiabank_banbif.sql');
const definitions=names.map(name=>{
 const text=fs.readFileSync(source(name),'utf8');
 const start=text.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'(');
 if(start<0)throw Error('Missing source '+name);
 const end=text.indexOf('$$;',text.indexOf('AS $$',start));
 if(end<0)throw Error('Missing function end');
 return {name,sql:text.slice(start,end+3)};
});
const tests=[];
for(const name of names)for(const route of ['bcp','interbank','scotiabank','bbva','banbif']) {
 const prefix=name.includes('unificada')?"p_tab := 'Unificado', ":'';
 tests.push({name,sql:`SELECT * FROM public.${name}(${prefix}p_ruta := '${route}')`});
}
for(const name of names) {
 const prefix=name.includes('unificada')?"p_tab := 'Unificado', ":'';
 for(const company of [2,5])if(!name.includes('empresa_badges'))tests.push({name,sql:`SELECT * FROM public.${name}(${prefix}p_ruta := 'bcp', p_id_empresa := ${company}, p_id_empresa_cuenta_bancaria := ${company===2?1:4})`});
 if(!name.includes('gastos'))tests.push({name,sql:`SELECT * FROM public.${name}(${prefix}p_ruta := 'bcp', p_fecha_caja_cierre_desde := '2026-10-01T00:00:00-05', p_fecha_caja_cierre_hasta := '2026-10-19T23:59:59-05')`});
}
const digest=async sql=>(await client.query(`SELECT count(*)::int n, md5(COALESCE(jsonb_agg(to_jsonb(t))::text,'null')) hash FROM (${sql}) t`)).rows[0];
async function main(){
 await client.connect();
 try {
 await client.query("BEGIN ISOLATION LEVEL REPEATABLE READ; SET LOCAL statement_timeout='12s'; SET LOCAL lock_timeout='1s'");
 for(const old of before.filter(x=>names.includes(x.proname))){
  const current=(await client.query('SELECT pg_get_functiondef(p.oid) definition FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname=\'public\' AND p.proname=$1',[old.proname])).rows;
  if(current.length!==1||current[0].definition!==old.definition)throw Error('Function changed since baseline: '+old.proname);
 }
 const baseline=[];for(const t of tests)baseline.push(await digest(t.sql));
 for(const d of definitions)await client.query(d.sql);
 const checks=[];for(let i=0;i<tests.length;i++){
  const after=await digest(tests[i].sql);
  const equal=JSON.stringify(after)===JSON.stringify(baseline[i]);
  checks.push({...tests[i],before:baseline[i],after,equal});
  if(!equal)throw Error('Output mismatch '+tests[i].sql);
 }
 const plans=[];
 for(const r of JSON.parse(fs.readFileSync(dir+'/baseline.json','utf8'))){
  plans.push({name:r.name,plan:(await client.query('EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) '+r.query)).rows});
 }
 await client.query('COMMIT');
 fs.writeFileSync(dir+'/deployment.json',JSON.stringify({environment:'development',committed:true,checks,plans},null,2));
 fs.writeFileSync(dir+'/rollback-functions.sql',before.filter(x=>names.includes(x.proname)).map(x=>x.definition).join('\n'));
 console.log(JSON.stringify({committed:true,checks:checks.length,equal:checks.every(x=>x.equal),plans:plans.map(x=>({name:x.name,ms:x.plan[0]['QUERY PLAN'][0]['Execution Time'],temp:x.plan[0]['QUERY PLAN'][0].Plan['Temp Written Blocks'],hits:x.plan[0]['QUERY PLAN'][0].Plan['Shared Hit Blocks']}))},null,2));
 }catch(e){await client.query('ROLLBACK').catch(()=>{});throw e;}finally{await client.end();}
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
