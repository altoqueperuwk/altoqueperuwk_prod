// Entrega acotada: una función POS; el parser TXT se publica solo en Git.
const fs=require('node:fs'),assert=require('node:assert/strict');
const {make}=require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs');
const {make:makeDev,extract,root}=require('./dev-match-concurrency.cjs');
const dir=root+'/archivo-historico/outputs/pos-txt-release-prod-20261104';
const name='f_patch_tb_operacion_proceso_eliminar';
const norm=s=>s.replace(/\r\n/g,'\n').trim();
const body=s=>norm(s.match(/AS (\$\w*\$)([\s\S]*)\1;?\s*$/)[2]);
const query=`SELECT oid,proname,pg_get_function_arguments(oid) args,pg_get_function_result(oid) result,
 proacl,proowner,proconfig,prosecdef,pg_get_functiondef(oid) definition,prosrc body
 FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1`;
async function main(){fs.mkdirSync(dir,{recursive:true});
 if(process.argv.includes('--audit')){
  assert.ok(!fs.existsSync(dir+'/before.json'),'Audit already exists');
  const proof=JSON.parse(fs.readFileSync(root+'/archivo-historico/outputs/pos-paid-delete-dev-20261104/tests.json','utf8'));
  assert.equal(proof.financialRollbackVerified,true);assert.equal(proof.checks.length,14);
  const source=extract('03.operacion_proceso_y_excel.sql',name);
  const d=makeDev();await d.connect();try{const dev=(await d.query(query,[name])).rows;assert.equal(dev.length,1);assert.equal(norm(dev[0].body),body(source),'Development drift');}finally{await d.end();}
  const c=make();await c.connect();try{
   await c.query("BEGIN READ ONLY; SET LOCAL statement_timeout='10s'");
   const rows=(await c.query(query,[name])).rows;assert.equal(rows.length,1);
   const old=body(fs.readFileSync(root+'/archivo-historico/outputs/pos-paid-delete-dev-20261104/before.sql','utf8'));
   assert.equal(norm(rows[0].body),old,'Production differs from tested baseline; manual review needed');
   const candidate=rows[0].definition.replace(/AS (\$\w*\$)[\s\S]*\1;?\s*$/,()=>`AS $pos_release$\n${body(source)}\n$pos_release$;`);
   fs.writeFileSync(dir+'/before.json',JSON.stringify(rows[0],null,2));fs.writeFileSync(dir+'/rollback.sql',rows[0].definition+';\n');
   fs.writeFileSync(dir+'/candidate.sql',candidate);await c.query('ROLLBACK');
   console.log(JSON.stringify({productionBaselineMatchesTestedDevelopment:true,functionsToDeploy:[name],tableChanges:0}));
  }finally{await c.end();}
 }
 if(process.argv.includes('--deploy')){
  assert.ok(!fs.existsSync(dir+'/deployed.json'),'Deployment already recorded');
  const validation=JSON.parse(fs.readFileSync(dir+'/validation.json','utf8'));assert.equal(validation.test,0);assert.equal(validation.typecheck,0);
  const before=JSON.parse(fs.readFileSync(dir+'/before.json','utf8')),candidate=fs.readFileSync(dir+'/candidate.sql','utf8');
  const c=make();await c.connect();try{
   await c.query("BEGIN; SET LOCAL lock_timeout='1500ms'; SET LOCAL statement_timeout='10s'");
   assert.deepEqual((await c.query(query,[name])).rows[0],before,'Production changed since audit');
   await c.query(candidate);
   const after=(await c.query(query,[name])).rows[0];
   for(const k of ['oid','args','result','proacl','proowner','proconfig','prosecdef'])assert.deepEqual(after[k],before[k],'Contract/security changed: '+k);
   assert.equal(norm(after.body),body(candidate));
   assert.equal((await c.query('SELECT count(*)::int n FROM tb_operacion_proceso WHERE id=-904110049999')).rows[0].n,0);
   const missing=(await c.query('SELECT public.f_patch_tb_operacion_proceso_eliminar(-904110049999::bigint,NULL::bigint) data')).rows[0].data;
   assert.equal(missing.error,'La operacion no existe.');
   await c.query("NOTIFY pgrst,'reload schema'");await c.query('COMMIT');
   const verified=(await c.query(query,[name])).rows[0];assert.equal(norm(verified.body),body(candidate));
   fs.writeFileSync(dir+'/post.json',JSON.stringify(verified,null,2));
   fs.writeFileSync(dir+'/deployed.json',JSON.stringify({environment:'production',function:name,committed:true,contractAndPermissionsPreserved:true,at:new Date().toISOString(),noFinancialOperationsExecuted:true},null,2));
   console.log('Compilada y verificada una función POS en producción; sin eliminaciones ni cambios de tablas');
  }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{await c.end();}
 }
}
main().catch(e=>{console.error(e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NONE__','[redacted]'));process.exitCode=1;});
