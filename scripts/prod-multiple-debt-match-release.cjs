// Production release: schema + four tested routines, no financial actions.
const fs=require('node:fs'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const {make}=require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs');
const {make:devMake,extract,root}=require('./dev-match-concurrency.cjs');
const dir=root+'/archivo-historico/outputs/multiple-debt-match-prod-20261028',devdir=root+'/archivo-historico/outputs/multiple-debt-match-dev-20261028';
const names=['f_get_tb_pago_deuda_tiene_cierre','f_get_tb_pago_deuda','f_get_tb_pago_deuda_bandeja','f_patch_tb_pago_deuda_match_multiple'];
const dependencies=['f_patch_tb_pago_deuda_match','f_patch_tb_pago_deuda_pagado','f_lock_tb_pago_deuda_familia','f_lock_tb_cajas_operativas','f_post_tb_operacion_caja_desde_proceso'];
const norm=s=>s.replace(/\r\n/g,'\n').trim();
const body=s=>norm(s.match(/AS (\$\w*\$)([\s\S]*)\1;?\s*$/)[2]);
const hash=x=>crypto.createHash('sha256').update(JSON.stringify(x)).digest('hex');
const query="SELECT oid,proname,pg_get_function_arguments(oid) args,pg_get_function_result(oid) result,proacl,proowner,proconfig,prosecdef,pg_get_functiondef(oid) definition,prosrc body FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[]) ORDER BY proname";
const acl='REVOKE ALL ON FUNCTION public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying) FROM PUBLIC,anon;\nGRANT EXECUTE ON FUNCTION public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying) TO authenticated,service_role;';
async function samples(c){const out=[];for(const route of ['bcp','bbva','interbank','scotiabank','banbif']){const rows=(await c.query('SELECT * FROM f_get_tb_pago_deuda_bandeja($1)',[route])).rows.map(r=>r.f_get_tb_pago_deuda_bandeja);out.push({kind:'bank',route,rows});}
 const rows=(await c.query("SELECT * FROM f_get_tb_pago_deuda(p_fecha_desde:='2026-10-28T00:00:00-05:00',p_fecha_hasta:='2026-10-28T23:59:59.999-05:00')")).rows.map(r=>r.f_get_tb_pago_deuda);out.push({kind:'global',rows});return out;}
async function main(){fs.mkdirSync(dir,{recursive:true});
 if(process.argv.includes('--audit')){
  assert.ok(!fs.existsSync(dir+'/before.json'),'Preserve existing audit');
  assert.equal(JSON.parse(fs.readFileSync(devdir+'/tests.json','utf8')).passed,true);
  const d=devMake();await d.connect();let dev;try{dev=(await d.query(query,[names.concat(dependencies)])).rows;}finally{await d.end();}
  const c=make();await c.connect();try{await c.query("BEGIN READ ONLY; SET LOCAL statement_timeout='12s'; SET LOCAL lock_timeout='1s'");
   const actual=(await c.query(query,[names.concat(dependencies)])).rows;
   const oldDev=JSON.parse(fs.readFileSync(devdir+'/before.json','utf8'));
   const closureExtra=`    UNION\n    SELECT a.id_operacion_retorno\n    FROM public.tb_pago_deuda_match_distribucion a\n    JOIN public.tb_operacion_proceso d ON d.id=a.id_pago_deuda\n    JOIN raiz r ON r.id=COALESCE(d.id_operacion_padre,d.id)\n`;
   for(const name of names){const expected=body(extract('04.pago_deuda.sql',name));assert.equal(norm(dev.find(x=>x.proname===name).body),expected,'Development source drift '+name);
    if(name===names[3]){assert.ok(!actual.some(x=>x.proname===name),'RPC already exists; review');continue;}
    const before=actual.find(x=>x.proname===name);assert.ok(before,'Missing existing routine '+name);
    const baseline=name===names[0]?expected.replace(closureExtra,''):norm(oldDev.find(x=>x.proname===name).body??body(oldDev.find(x=>x.proname===name).definition));
    assert.equal(norm(before.body),baseline,'Production differs from tested baseline '+name);
   }
   for(const name of dependencies)assert.equal(norm(actual.find(x=>x.proname===name)?.body??''),norm(dev.find(x=>x.proname===name)?.body??'__MISSING__'),'Dependency drift '+name);
   const table=(await c.query("SELECT to_regclass('public.tb_pago_deuda_match_distribucion')::text name")).rows[0];assert.equal(table.name,null,'Table already exists; inspect before deployment');
   const src=norm(fs.readFileSync(root+'/backend/backend_implementacion/04.pago_deuda.sql','utf8'));const a=src.indexOf('CREATE TABLE IF NOT EXISTS public.tb_pago_deuda_match_distribucion'),b=src.indexOf('/*',a);assert.ok(a>=0&&b>a);const ddl=src.slice(a,b);
   const candidates=names.map(name=>{const source=extract('04.pago_deuda.sql',name),old=actual.find(x=>x.proname===name);return {name,sql:old?old.definition.replace(/AS (\$\w*\$)[\s\S]*\1;?\s*$/,()=>`AS $multi_release$\n${body(source)}\n$multi_release$;`):source};});
   fs.writeFileSync(dir+'/before.json',JSON.stringify(actual,null,2));fs.writeFileSync(dir+'/candidates.json',JSON.stringify(candidates,null,2));fs.writeFileSync(dir+'/schema.sql',ddl);fs.writeFileSync(dir+'/apply.sql','BEGIN;\n'+ddl+'\n'+candidates.map(x=>x.sql).join('\n')+'\n'+acl+'\nCOMMIT;\n');
   fs.writeFileSync(dir+'/rollback-functions.sql','BEGIN;\n'+actual.filter(x=>names.includes(x.proname)).map(x=>x.definition+';').join('\n')+'\nCOMMIT;\n-- New table and RPC intentionally retained: do not discard allocations after use.\n');
   await c.query('ROLLBACK');console.log(JSON.stringify({audit:true,existingFunctions:3,newFunctions:1,dependenciesVerified:dependencies.length,newTable:true}));
  }finally{await c.end();}
 }
 if(process.argv.includes('--deploy')){
  assert.ok(!fs.existsSync(dir+'/deployed.json'),'Already deployed');const before=JSON.parse(fs.readFileSync(dir+'/before.json','utf8'));const candidates=JSON.parse(fs.readFileSync(dir+'/candidates.json','utf8'));const c=make();await c.connect();try{
   await c.query("BEGIN ISOLATION LEVEL REPEATABLE READ; SET LOCAL lock_timeout='1500ms'; SET LOCAL statement_timeout='12s'");
   assert.deepEqual((await c.query(query,[names.concat(dependencies)])).rows,before,'Production changed since audit');
   const pre=await samples(c);
   await c.query(fs.readFileSync(dir+'/schema.sql','utf8'));for(const x of candidates)await c.query(x.sql);await c.query(acl);
   const post=(await c.query(query,[names])).rows;
   for(const old of before.filter(x=>names.includes(x.proname))){const next=post.find(x=>x.proname===old.proname);for(const field of ['oid','args','result','proacl','proowner','proconfig','prosecdef'])assert.deepEqual(next[field],old[field],'Contract/security drift '+field);}
   for(const x of candidates)assert.equal(norm(post.find(y=>y.proname===x.name).body),body(x.sql));
   const after=await samples(c),checks=[];for(let i=0;i<pre.length;i++){const rows=after[i].rows.map(({pd_match_multiple,...r})=>r);assert.deepEqual(rows,pre[i].rows,'Legacy read changed '+(pre[i].route??'global'));assert.ok(after[i].rows.every(r=>r.pd_match_multiple===false));checks.push({kind:pre[i].kind,route:pre[i].route,rows:rows.length,unchanged:true});}
   const permissions=(await c.query("SELECT has_function_privilege('anon','public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying)','EXECUTE') anon,has_function_privilege('authenticated','public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying)','EXECUTE') authenticated,has_table_privilege('authenticated','public.tb_pago_deuda_match_distribucion','SELECT') direct_read,(SELECT relrowsecurity FROM pg_class WHERE oid='public.tb_pago_deuda_match_distribucion'::regclass) rls")).rows[0];assert.deepEqual(permissions,{anon:false,authenticated:true,direct_read:false,rls:true});
   await c.query('SAVEPOINT input_guard');let rejected=false;try{await c.query('SELECT f_patch_tb_pago_deuda_match_multiple(ARRAY[]::bigint[],-1)');}catch(e){assert.equal(e.code,'P0001');rejected=true;await c.query('ROLLBACK TO SAVEPOINT input_guard');}assert.ok(rejected);await c.query('RELEASE SAVEPOINT input_guard');
   assert.equal((await c.query('SELECT count(*)::int count FROM tb_pago_deuda_match_distribucion')).rows[0].count,0);
   await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');
   fs.writeFileSync(dir+'/deployed.json',JSON.stringify({at:new Date().toISOString(),environment:'production',committed:true,names,checks,permissions,newTableEmpty:true,noFinancialActions:true},null,2));
   const verify=(await c.query(query,[names])).rows;for(const x of candidates)assert.equal(norm(verify.find(y=>y.proname===x.name).body),body(x.sql));fs.writeFileSync(dir+'/post.json',JSON.stringify(verify,null,2));
   console.log(JSON.stringify({committed:true,checks,permissions,noFinancialActions:true},null,2));
  }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{await c.end();}
 }
 if(process.argv.includes('--history-verify')){
  const c=make();await c.connect();try{await c.query("BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY; SET LOCAL statement_timeout='12s'");
   const old=JSON.parse(fs.readFileSync(dir+'/before.json','utf8')).find(x=>x.proname==='f_get_tb_pago_deuda_bandeja');
   const periods=(await c.query("SELECT rc.ruta,to_char(max(ch.fecha_cierre) AT TIME ZONE 'America/Lima','YYYY-MM-DD') AS \"day\" FROM tb_caja_operativa_cierre ch JOIN tb_caja_operativa c ON c.id=ch.id_caja JOIN tb_ruta_operacion_caja rc ON rc.id_empresa=c.id_empresa AND rc.id_empresa_cuenta_bancaria=c.id_empresa_cuenta_bancaria WHERE rc.ruta IN ('bcp','bbva','interbank','scotiabank','banbif') GROUP BY rc.ruta")).rows;
   const checks=[];for(const p of periods){let sql=old.body;const params=[['p_ruta','varchar'],['p_id_empresa_salida','bigint'],['p_id_empresa_cuenta_salida','bigint'],['p_dni_cliente','varchar'],['p_codigo_operacion','varchar'],['p_id_estado','bigint'],['p_fecha_caja_cierre_desde','timestamptz'],['p_fecha_caja_cierre_hasta','timestamptz']];for(let i=0;i<params.length;i++)sql=sql.replace(new RegExp('\\b'+params[i][0]+'\\b','g'),'$'+(i+1)+'::'+params[i][1]);const values=[p.ruta,null,null,null,null,null,p.day+'T00:00:00-05:00',p.day+'T23:59:59.999-05:00'];
    const previous=(await c.query(sql,values)).rows.map(r=>Object.values(r)[0]);const next=(await c.query('SELECT * FROM f_get_tb_pago_deuda_bandeja($1,$2,$3,$4,$5,$6,$7,$8)',values)).rows.map(r=>r.f_get_tb_pago_deuda_bandeja);assert.deepEqual(next.map(({pd_match_multiple,...r})=>r),previous,'Historical legacy rows changed '+p.ruta);checks.push({route:p.ruta,day:p.day,rows:next.length,unchanged:true});}
   await c.query('ROLLBACK');fs.writeFileSync(dir+'/history-checks.json',JSON.stringify(checks,null,2));console.log(JSON.stringify({historicalChecks:checks},null,2));
  }finally{await c.end();}
 }
}
main().catch(e=>{console.error(e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NONE__','[redacted]'));process.exitCode=1;});
