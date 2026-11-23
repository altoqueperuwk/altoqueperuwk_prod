// All payment transactions are rolled back; no production access.
const fs=require('node:fs');
const {Client}=require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const root='D:/empresa/altoqueperuwk_prod',uri=fs.readFileSync(root+'/.env.example','utf8').match(/postgres(?:ql)?:\/\/[^\s"']+/)?.[0];
const u=new URL(uri);if(u.hostname!=='aws-0-us-east-2.pooler.supabase.com'||!decodeURIComponent(u.username).includes('ouehhtlrcvcixurgonrb'))throw Error('Development-only guard');
const make=()=>new Client({connectionString:uri,ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:8000,application_name:'codex_dev_payment_concurrency'});
const a=make(),b=make(),checks=[];
const begin=c=>c.query("BEGIN; SET LOCAL lock_timeout='700ms'; SET LOCAL statement_timeout='5s'");
const rollback=()=>Promise.all([a,b].map(c=>c.query('ROLLBACK')));
const pay=(c,id)=>c.query("SELECT public.f_patch_tb_operacion_proceso_pagado($1,4,'Pagado') result",[id]);
const financialFingerprint=async()=>(await a.query(`SELECT 'boxes' scope,md5(jsonb_agg(to_jsonb(t) ORDER BY id)::text) hash FROM public.tb_caja_operativa t UNION ALL SELECT 'operations',md5(jsonb_agg(to_jsonb(t) ORDER BY id)::text) FROM public.tb_operacion_proceso t UNION ALL SELECT 'movements',md5(jsonb_agg(to_jsonb(t) ORDER BY id)::text) FROM public.tb_operacion_caja t ORDER BY scope`)).rows;
const assert=(value,message)=>{if(!value)throw Error(message);};
async function probe(name,work){await Promise.all([begin(a),begin(b)]);try{await work();checks.push({name,passed:true});}finally{await rollback();}}
async function main(){await Promise.all([a.connect(),b.connect()]);try{
 const financialBefore=await financialFingerprint();
 const ids=(await a.query("SELECT DISTINCT ON (id_empresa_salida) id,id_empresa_salida FROM public.tb_operacion_proceso WHERE id_empresa_salida IN(2,5) AND ruta_destino='bcp' AND id_estado=3 AND tipo_servicio='EFECTIVIZACION' AND id_caja_cierre IS NULL ORDER BY id_empresa_salida,id")).rows;
 assert(ids.length===2,'Missing pending operations');
 const boxes=(await a.query("SELECT c.id,c.id_empresa FROM public.tb_caja_operativa c WHERE (id_empresa=2 AND id_empresa_cuenta_bancaria=1) OR (id_empresa=5 AND id_empresa_cuenta_bancaria=4) ORDER BY c.id_empresa")).rows;
 assert(boxes.length===2,'Missing test boxes');
 const before=(await a.query('SELECT id,id_estado,fecha_pagado FROM public.tb_operacion_proceso WHERE id=ANY($1::bigint[]) ORDER BY id',[ids.map(x=>x.id)])).rows;
 await probe('Payment does not acquire global BCP gate',async()=>{
  await a.query("SELECT pg_advisory_xact_lock(1096043344,hashtext('bcp'))");
  const r=(await pay(b,ids[0].id)).rows[0].result;assert(r&&!r.error,'Payment rejected under unrelated global gate');
  const gates=(await b.query("SELECT count(*)::int n FROM pg_locks WHERE pid=pg_backend_pid() AND locktype='advisory' AND classid=1096043344 AND objid::bigint=(hashtext('bcp')::bigint & 4294967295)")).rows[0].n;
  assert(gates===0,'Payment still acquired global BCP gate');
 });
 await probe('Different BCP operations complete in concurrent transactions',async()=>{
  const results=await Promise.all([pay(a,ids[0].id),pay(b,ids[1].id)]);
  assert(results.every(r=>r.rows[0].result&&!r.rows[0].result.error),'Independent payment rejected');
 });
 await probe('Same operation remains protected',async()=>{
  await a.query('SELECT id FROM public.tb_operacion_proceso WHERE id=$1 FOR UPDATE',[ids[0].id]);
  let code;try{await pay(b,ids[0].id);}catch(e){code=e.code;}assert(code==='55P03','Expected lock timeout for same operation');
 });
 await probe('Same cashbox remains protected with NOWAIT',async()=>{
  await a.query('SELECT id FROM public.tb_caja_operativa WHERE id=$1 FOR UPDATE',[boxes[0].id]);
  let code;try{await b.query('SELECT public.f_apply_tb_operacion_caja_delta(p_id_caja:=$1,p_tipo_movimiento:=\'SALIDA\',p_flag_contabiliza_operacion:=false)',[boxes[0].id]);}catch(e){code=e.code;}assert(code==='55P03','Expected NOWAIT on same cashbox');
 });
 await probe('Different cashbox does not reserve every BCP box',async()=>{
  await a.query('SELECT id FROM public.tb_caja_operativa WHERE id=$1 FOR UPDATE',[boxes[0].id]);
  await b.query('SELECT public.f_apply_tb_operacion_caja_delta(p_id_caja:=$1,p_tipo_movimiento:=\'SALIDA\',p_flag_contabiliza_operacion:=false)',[boxes[1].id]);
 });
 const after=(await a.query('SELECT id,id_estado,fecha_pagado FROM public.tb_operacion_proceso WHERE id=ANY($1::bigint[]) ORDER BY id',[ids.map(x=>x.id)])).rows;
 assert(JSON.stringify(before)===JSON.stringify(after),'Payments escaped rollback');
 const financialAfter=await financialFingerprint();
 assert(JSON.stringify(financialBefore)===JSON.stringify(financialAfter),'Financial state escaped rollback');
 fs.writeFileSync(root+'/archivo-historico/outputs/payment-decouple-20261020/concurrency.json',JSON.stringify({environment:'development',allRolledBack:true,financialBefore,financialAfter,checks},null,2));
 console.log(JSON.stringify(checks,null,2));
 }finally{await Promise.allSettled([a.end(),b.end()]);}}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
