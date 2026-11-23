// Development only. No credentials or row payloads are written to artifacts.
const fs = require('node:fs');
const crypto = require('node:crypto');
const {Client} = require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const root = 'D:/empresa/altoqueperuwk_prod';
const uri = fs.readFileSync(root+'/.env.example','utf8').match(/postgres(?:ql)?:\/\/[^\s"']+/)?.[0];
if (!uri) throw Error('Missing development connection');
const url = new URL(uri);
if (url.hostname !== 'aws-0-us-east-2.pooler.supabase.com' || !decodeURIComponent(url.username).includes('ouehhtlrcvcixurgonrb')) throw Error('Development-only guard');
const makeClient = () => new Client({connectionString:uri, ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:15000,application_name:'codex_dev_bcp_performance'});
const client = makeClient();
const dir = root+'/archivo-historico/outputs/sql-bcp-performance-20261020';
const names = ['f_get_tb_operacion_bandeja_unificada','f_get_tb_operacion_retencion_bandeja_badges','f_get_tb_operacion_retencion_empresa_badges','f_get_tb_ruta_operacion_kpi_operaciones_v2','f_get_tb_ruta_operacion_gastos_salida_v2'];
const hash = value => crypto.createHash('sha256').update(value).digest('hex');
async function main() {
 if (fs.existsSync(dir+'/baseline.json')) throw Error('Baseline already exists; preserve the original evidence');
 await client.connect();
 try {
  await client.query("SET statement_timeout='12s'; SET lock_timeout='1s'");
  fs.mkdirSync(dir,{recursive:true});
  const definitions = (await client.query(`SELECT p.proname, pg_get_function_identity_arguments(p.oid) args, pg_get_functiondef(p.oid) definition, p.proacl::text acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=ANY($1::text[])`,[names])).rows;
  fs.writeFileSync(dir+'/before-functions.json',JSON.stringify(definitions,null,2));
  const indexes = (await client.query("SELECT indexname,indexdef FROM pg_indexes WHERE schemaname='public' AND tablename='tb_operacion_proceso'")).rows;
  fs.writeFileSync(dir+'/indexes.json',JSON.stringify(indexes,null,2));
  const results = [];
  for (const name of names) {
   const args = name.includes('unificada') ? "p_tab := 'Unificado', p_ruta := 'bcp', p_id_empresa := 2" : name.includes('empresa_badges') ? "p_ruta := 'bcp'" : "p_ruta := 'bcp', p_id_empresa := 2";
   const query = `SELECT * FROM public.${name}(${args})`;
   const timings = [];
   for(let i=0;i<3;i++) {
    const t = performance.now(); const rows = (await client.query(query)).rows;
    timings.push({ms:Math.round((performance.now()-t)*100)/100,rows:rows.length,hash:hash(JSON.stringify(rows))});
   }
   const plan = (await client.query('EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) '+query)).rows;
   results.push({name,query,timings,plan});
  }
  fs.writeFileSync(dir+'/baseline.json',JSON.stringify(results,null,2));
  console.log(JSON.stringify(results.map(({name,timings})=>({name,timings})),null,2));
 } finally {await client.end();}
}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
