// Deploy exactly one reader. Financial tables are never modified by this script.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const {make:devMake,extract} = require('./dev-match-concurrency.cjs');
const name='f_get_tb_ruta_operacion_kpi_safetypay';
const candidate=extract('05.ruta_operacion_y_cajas.sql',name);
const prod=process.argv.includes('--production');
const deploy=process.argv.includes('--deploy');
const dir=`D:/empresa/altoqueperuwk_prod/archivo-historico/outputs/safetypay-kpi-release-20261021/${prod?'production':'development'}`;
fs.mkdirSync(dir,{recursive:true});
const make=prod?require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs').make:devMake;
const normalize=s=>s.replace(/\r\n/g,'\n').trim().replace(/;$/,'');
const digest=s=>{const m=s.match(/\bAS (\$\w*\$)([\s\S]*)\1\s*;?\s*$/);return crypto.createHash('sha256').update(normalize(m?m[2]:s)).digest('hex');};
const call=(c,args)=>c.query(`SELECT public.${name}($1,$2,$3,$4) value`,args).then(r=>r.rows[0].value);
const body=candidate.slice(candidate.indexOf('AS $$')+5,candidate.lastIndexOf('$$;'));
function queryBody(sql,args){for(const [i,k] of ['p_id_caja','p_id_caja_cierre','p_id_empresa','p_id_empresa_cuenta_bancaria'].entries())sql=sql.replace(new RegExp('\\b'+k+'\\b','g'),'$'+(i+1)+'::bigint');return {text:sql,values:args};}
async function synthetic(c){
 await c.query('CREATE TEMP TABLE sp_box AS SELECT * FROM public.tb_caja_operativa WITH NO DATA; CREATE TEMP TABLE sp_op AS SELECT * FROM public.tb_operacion_proceso WITH NO DATA; CREATE TEMP TABLE sp_close AS SELECT * FROM public.tb_caja_operativa_cierre WITH NO DATA');
 await c.query("INSERT INTO sp_box(id,id_empresa,id_empresa_cuenta_bancaria,fecha_apertura) VALUES (1,1,1,'2026-10-21T00:00:00Z')");
 const fixtureSql=body.replaceAll('public.tb_caja_operativa_cierre','pg_temp.sp_close').replaceAll('public.tb_caja_operativa','pg_temp.sp_box').replaceAll('public.tb_operacion_proceso','pg_temp.sp_op');
 const cases=[
  {label:'new pending',state:3,registered:'2026-10-21T01:00Z',expected:[100,7,0,1,90,0]},
  {label:'carried pending with closed income',state:3,registered:'2026-10-20T01:00Z',income:9,expected:[0,0,0,0,90,0]},
  {label:'carried paid today',state:4,registered:'2026-10-20T01:00Z',income:9,paid:'2026-10-21T02:00Z',expected:[0,0,90,2,0,1]},
  {label:'legacy derived closed long ago',state:4,registered:'2026-08-20T01:00Z',paid:'2026-08-20T02:00Z',derived:true,global:7,out:7,expected:[0,0,0,0,0,0]},
  {label:'new derived paid destination already closed',state:4,registered:'2026-10-21T01:00Z',paid:'2026-10-21T02:00Z',derived:true,global:7,out:7,expected:[100,7,90,3,0,1]},
  {label:'new paid',state:4,registered:'2026-10-21T01:00Z',paid:'2026-10-21T02:00Z',expected:[100,7,90,3,0,1]},
  {label:'deleted',state:10,registered:'2026-10-21T01:00Z',expected:[0,0,0,0,0,0]},
  {label:'retained',state:3,registered:'2026-10-21T01:00Z',retained:true,expected:[0,0,0,0,0,0]},
  {label:'income at opening boundary',state:3,registered:'2026-10-21T00:00Z',expected:[100,7,0,1,90,0]},
 ];
 const results=[];
 for(const t of cases){
  await c.query('TRUNCATE sp_op');
  await c.query(`INSERT INTO sp_op(id,id_empresa_ingreso,id_empresa_cuenta_ingreso,tipo_servicio,id_estado,nombre_estado,fecha_registro,fecha_pagado,id_caja_cierre,id_caja_cierre_ingreso,id_caja_cierre_salida,flag_derivado,flag_retenido,monto_deposito_cliente,monto_transferencia_cliente,resultado_comision_banco_ingreso,resultado_comision_banco_salida) VALUES(1,1,1,'EFECTIVIZACION',$1,$2,$3,$4,$5,$6,$7,$8,$9,100,90,1,2)`,[t.state,t.state===4?'Pagado':t.state===10?'Eliminado':'Pendiente',t.registered,t.paid??null,t.global??null,t.income??null,t.out??null,t.derived??false,t.retained??false]);
  const v=(await c.query(queryBody(fixtureSql,[1,null,1,1]))).rows[0].jsonb_build_object;
  assert.deepEqual(['caja_recaudacion','ganancias','salidas','gastos_operacionales','pendiente_transferencia','total_transferencia'].map(k=>v[k]),t.expected,t.label);
  assert.equal(v.empresas_derivadas.length,t.derived&&t.expected[5]?1:0,t.label+' derived groups');
  results.push({label:t.label,passed:true,value:v});
 }
 return results;
}
async function main(){const c=make();await c.connect();try{
 await c.query("BEGIN ISOLATION LEVEL REPEATABLE READ; SET LOCAL lock_timeout='2s'; SET LOCAL statement_timeout='15s'");
 const before=(await c.query("SELECT oid,pg_get_functiondef(oid) definition,pg_get_function_arguments(oid) args,proacl,proowner,prosecdef,proconfig FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows;
 assert.equal(before.length,1,'single overload');
 const boxes=(await c.query("SELECT DISTINCT c.id,c.id_empresa,c.id_empresa_cuenta_bancaria,c.fecha_apertura FROM tb_ruta_operacion_caja rc JOIN tb_caja_operativa c ON c.id_empresa=rc.id_empresa AND c.id_empresa_cuenta_bancaria=rc.id_empresa_cuenta_bancaria WHERE rc.ruta='safetypay' ORDER BY c.id")).rows;
 assert.ok(boxes.length,'SafetyPay boxes');
 const closures=(await c.query('SELECT id,id_caja FROM tb_caja_operativa_cierre WHERE id_caja=ANY($1::bigint[]) ORDER BY id',[boxes.map(x=>x.id)])).rows;
 const history=[];
 for(const h of closures){const b=boxes.find(x=>x.id===h.id_caja);const args=[b.id,h.id,b.id_empresa,b.id_empresa_cuenta_bancaria];history.push({args,value:await call(c,args)});}
 const current=[];for(const b of boxes){const args=[b.id,null,b.id_empresa,b.id_empresa_cuenta_bancaria];const old=await call(c,args);const proposed=(await c.query(queryBody(body,args))).rows[0].jsonb_build_object;current.push({args,before:old,after:proposed});}
 const tests=prod?[]:await synthetic(c);
 // Candidate historical results must be exactly equal before compiling.
 for(const h of history)assert.deepEqual((await c.query(queryBody(body,h.args))).rows[0].jsonb_build_object,h.value,'historical '+h.args[1]);
 const report={environment:prod?'production':'development',at:new Date().toISOString(),candidateHash:digest(candidate),historicalComparisons:history.length,current,tests};
 fs.writeFileSync(dir+'/validation.json',JSON.stringify(report,null,2));
 if(deploy){
  if(prod){const d=JSON.parse(fs.readFileSync(dir.replace('/production','/development')+'/deployed.json','utf8'));assert.equal(d.candidateHash,digest(candidate),'development version must match');}
  assert.ok(!fs.existsSync(dir+'/deployed.json'),'already deployed; inspect before repeating');
  fs.writeFileSync(dir+'/before.json',JSON.stringify(before,null,2));fs.writeFileSync(dir+'/rollback.sql',before[0].definition+';\n');fs.writeFileSync(dir+'/applied.sql',candidate+'\n');
  await c.query(candidate);
  const after=(await c.query("SELECT oid,pg_get_functiondef(oid) definition,pg_get_function_arguments(oid) args,proacl,proowner,prosecdef,proconfig FROM pg_proc WHERE oid=$1",[before[0].oid])).rows[0];
  const {definition:oldDef,...oldMeta}=before[0],{definition:newDef,...newMeta}=after;
  assert.deepEqual(newMeta,oldMeta,'signature OID ACL owner and settings preserved');
  assert.equal(digest(newDef),digest(candidate),'exact definition');
  for(const h of history)assert.deepEqual(await call(c,h.args),h.value,'compiled historical '+h.args[1]);
  for(const x of current)assert.deepEqual(await call(c,x.args),x.after,'compiled current');
  await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');
  fs.writeFileSync(dir+'/deployed.json',JSON.stringify({...report,committed:true},null,2));
  assert.equal(digest((await c.query('SELECT pg_get_functiondef($1::oid) definition',[before[0].oid])).rows[0].definition),digest(candidate),'postcommit verification');
 }else await c.query('ROLLBACK');
 console.log(JSON.stringify({...report,tests:tests.map(x=>({label:x.label,passed:x.passed})),committed:deploy},null,2));
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{await c.end();}}
main().catch(e=>{console.error(e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NONE__','[redacted]'));process.exitCode=1;});
