const fs = require('node:fs');
const path = require('node:path');
const { connection, root, artifactDir } = require('./db-development.cjs');
const pgPath = process.env.ATC_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg';
const client = connection(pgPath);
(async () => {
 await client.connect();
 try {
  await client.query('BEGIN READ ONLY');
  const names = [...new Set(['53','55','56','57','58','73','75','76','77'].flatMap(prefix => {
   const file=fs.readdirSync(path.join(root,'backend/backend_implementacion')).find(x=>x.startsWith(prefix+'.'));
   return [...fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8').matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(x=>x[1]);
  }))];
  names.push('f_private_compensacion_liquidacion_simular');
  const functions=(await client.query(`SELECT p.proname,pg_get_function_identity_arguments(p.oid) args,pg_get_functiondef(p.oid) definition,p.proacl::text acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=ANY($1::text[]) ORDER BY p.proname,p.oid`,[names])).rows;
  const extensions=(await client.query("SELECT extname FROM pg_extension WHERE extname IN ('pg_cron','pg_net')")).rows;
  const periods=(await client.query('SELECT to_jsonb(p) dato FROM public.tb_compensacion_periodo p ORDER BY periodo DESC LIMIT 4')).rows;
  const tables=(await client.query("SELECT table_name,column_name,data_type FROM information_schema.columns WHERE table_schema='public' AND (table_name LIKE 'tb_compensacion_seguimiento%' OR table_name IN ('tb_compensacion_periodo','tb_compensacion_liquidacion')) ORDER BY table_name,ordinal_position")).rows;
  const atc=(await client.query('SELECT count(*)::int n FROM public.tb_usuario WHERE id_rol=4')).rows;
  await client.query('COMMIT');
  const dir=artifactDir('ATC-PREFLIGHT');
  fs.writeFileSync(path.join(dir,'functions-before.json'),JSON.stringify(functions,null,2));
  fs.writeFileSync(path.join(dir,'preflight.json'),JSON.stringify({environment:'development',readOnly:true,extensions,periods,tables,atc,requested:names,found:functions.map(({proname,args})=>({proname,args}))},null,2));
  console.log(JSON.stringify({dir,environment:'development',readOnly:true,functions:functions.length,missing:names.filter(n=>!functions.some(f=>f.proname===n)),extensions,periods,atc},null,2));
 } catch(e) {await client.query('ROLLBACK').catch(()=>{});throw e;} finally {await client.end();}
})().catch(e=>{console.error(e.message);process.exitCode=1;});
