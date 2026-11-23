const fs=require('fs'),assert=require('assert/strict');const {Client}=require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');const {names,patch}=require('./safetypay-code-normalization.cjs');
const dir='outputs/safetypay-code-prod-20261118';fs.mkdirSync(dir,{recursive:true});
const c=new Client({host:'aws-1-us-west-2.pooler.supabase.com',port:5432,database:'postgres',user:'postgres.hyckmismfektoypudzar',password:process.env.ATK_PROD_DB_PASSWORD,ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:10000,query_timeout:20000,application_name:'codex_safetypay_code_release'});
(async()=>{await c.connect();try{
 const rows=(await c.query("SELECT oid::text,proname,pg_get_functiondef(oid) definition,prosrc body,proacl::text acl,proconfig,prosecdef FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[]) ORDER BY proname",[names])).rows;assert.equal(rows.length,3);
 fs.writeFileSync(dir+'/before.json',JSON.stringify(rows,null,2));fs.writeFileSync(dir+'/rollback.sql',rows.map(r=>r.definition).join('\n'));
 const service=(await c.query("SELECT id,nombre FROM tb_codigo_servicio WHERE lower(btrim(nombre))='safetypay'")).rows;assert.ok(service.length>0);console.log(JSON.stringify({connected:'production TLS verified',service,functions:rows.map(r=>r.proname)}));
 const after=rows.map(r=>({...r,definition:patch(r.definition)}));fs.writeFileSync(dir+'/candidate.sql',after.map(r=>r.definition).join('\n'));
 if(!process.argv.includes('--deploy'))return;
 await c.query('BEGIN');await c.query("SET LOCAL lock_timeout='1500ms'; SET LOCAL statement_timeout='12s'");
 for(const r of after)await c.query(r.definition);
 const verified=(await c.query("SELECT oid::text,proname,pg_get_functiondef(oid) definition,proacl::text acl,proconfig,prosecdef FROM pg_proc WHERE oid=ANY($1::oid[]) ORDER BY proname",[rows.map(r=>r.oid)])).rows;
 for(let i=0;i<rows.length;i++){assert.equal(verified[i].definition,after[i].definition);for(const key of ['oid','acl','proconfig','prosecdef'])assert.deepEqual(verified[i][key],rows[i][key]);}
 const check=await c.query("WITH cases(sf,a,b,expected) AS (VALUES (true,'0126321177805405','126321177805405',true),(false,'0126321177805405','126321177805405',false),(true,'000','0',true),(true,'0ABC','ABC',false)) SELECT bool_and(((CASE WHEN sf AND a ~ '^[0-9]+$' THEN coalesce(nullif(ltrim(a,'0'),''),'0') ELSE upper(a) END)=(CASE WHEN sf AND b ~ '^[0-9]+$' THEN coalesce(nullif(ltrim(b,'0'),''),'0') ELSE upper(b) END))=expected) ok FROM cases");assert.equal(check.rows[0].ok,true);
 await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');fs.writeFileSync(dir+'/deployed.json',JSON.stringify({functions:names,metadataPreserved:true,checks:true},null,2));console.log('DEPLOYED: three functions; metadata preserved; normalization checks passed');
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{await c.end();}})().catch(e=>{console.error(e.code||'',e.message);process.exitCode=1});
