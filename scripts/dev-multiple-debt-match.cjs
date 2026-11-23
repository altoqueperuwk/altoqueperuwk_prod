const fs=require('node:fs'),assert=require('node:assert/strict');
const {make,extract,root}=require('./dev-match-concurrency.cjs');
const dir=root+'/archivo-historico/outputs/multiple-debt-match-dev-20261028';
const names=['f_get_tb_pago_deuda_tiene_cierre','f_get_tb_pago_deuda','f_get_tb_pago_deuda_bandeja','f_patch_tb_pago_deuda_match_multiple'];
const norm=s=>s.replace(/\r\n/g,'\n').trim();
const body=s=>norm(s.match(/AS (\$\w*\$)([\s\S]*)\1;?\s*$/)[2]);
async function main(){fs.mkdirSync(dir,{recursive:true});const c=make();await c.connect();try{
 if(process.argv.includes('--refresh')){
  await c.query("BEGIN; SET LOCAL lock_timeout='2s'; SET LOCAL statement_timeout='15s'");
  try{for(const name of names)await c.query(extract('04.pago_deuda.sql',name));await c.query('REVOKE ALL ON FUNCTION public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying) FROM PUBLIC,anon');await c.query('GRANT EXECUTE ON FUNCTION public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying) TO authenticated,service_role');await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');}catch(e){await c.query('ROLLBACK');throw e;}
 }
 if(process.argv.includes('--deploy')){
  assert.ok(!fs.existsSync(dir+'/deployed.json'),'Already deployed; verify first');
  const before=(await c.query("SELECT proname,pg_get_functiondef(oid) definition,prosrc body FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[names])).rows;
  const source=fs.readFileSync(root+'/backend/backend_implementacion/04.pago_deuda.sql','utf8');
  const start=source.indexOf('CREATE TABLE IF NOT EXISTS public.tb_pago_deuda_match_distribucion');const end=source.indexOf('/*',start);assert.ok(start>=0&&end>start);
  fs.writeFileSync(dir+'/before.json',JSON.stringify(before,null,2));
  // Only three named routines and the new relation, never the whole SQL file.
  await c.query("BEGIN; SET LOCAL lock_timeout='2s'; SET LOCAL statement_timeout='15s'");
  try{await c.query(source.slice(start,end));for(const name of names)await c.query(extract('04.pago_deuda.sql',name));
   await c.query('REVOKE ALL ON FUNCTION public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying) FROM PUBLIC,anon');
   await c.query('GRANT EXECUTE ON FUNCTION public.f_patch_tb_pago_deuda_match_multiple(bigint[],bigint,bigint,character varying) TO authenticated,service_role');
   await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');fs.writeFileSync(dir+'/deployed.json',JSON.stringify({environment:'development',names,committed:true,at:new Date().toISOString()},null,2));console.log('Deployed development relation and three functions');
  }catch(e){await c.query('ROLLBACK');throw e;}
 }
 const source=(await c.query("SELECT id,id_empresa_ingreso company,id_empresa_cuenta_ingreso account,id_banco_empresa_cuenta_ingreso bank FROM tb_operacion_proceso WHERE ruta_destino='banbif' AND codigo_operacion_deposito_cliente='875421' AND monto_deposito_cliente=3000 AND upper(tipo_servicio)='EFECTIVIZACION' AND nombre_estado='Pendiente' ORDER BY id DESC LIMIT 1")).rows[0];assert.ok(source,'Prepared return not found');
 const candidates=(await c.query('SELECT * FROM f_get_tb_pago_deuda_match(p_id_operacion_efectivizacion:=$1)',[source.id])).rows.map(r=>r.f_get_tb_pago_deuda_match);
 const debts=[1000,2000].map(amount=>candidates.find(x=>Number(x.monto_deposito_cliente)-Number(x.monto_devuelto??0)===amount));assert.ok(debts.every(Boolean),'Prepared debts missing');const ids=debts.map(x=>x.id);
 fs.writeFileSync(dir+'/prepared.json',JSON.stringify({source,ids},null,2));console.log(JSON.stringify({source,debts:debts.map(x=>({id:x.id,amount:x.monto_deposito_cliente}))}));
 if(process.argv.includes('--test')){
  const fingerprint=async()=> (await c.query("SELECT md5((SELECT jsonb_agg(to_jsonb(o) ORDER BY id)::text FROM tb_operacion_proceso o)) ops,md5((SELECT jsonb_agg(to_jsonb(o) ORDER BY id)::text FROM tb_operacion_caja o)) movements,md5((SELECT jsonb_agg(to_jsonb(o) ORDER BY id)::text FROM tb_caja_operativa o)) boxes, (SELECT count(*)::int FROM tb_pago_deuda_match_distribucion) allocations")).rows[0];
  const initial=await fingerprint(),checks=[];
  const match=async()=>{const r=(await c.query('SELECT f_patch_tb_pago_deuda_match_multiple($1,$2,1,\'jhon\') result',[ids,source.id])).rows[0].result;assert.ok(!r.error,JSON.stringify(r));return r;};
  await c.query("BEGIN; SET LOCAL statement_timeout='15s'");
  try{
   await match();const state=(await c.query('SELECT id,monto_devuelto,id_operacion_match FROM tb_operacion_proceso WHERE id=ANY($1::bigint[]) ORDER BY id',[ids])).rows;for(const d of debts)assert.equal(Number(state.find(r=>Number(r.id)===d.id).monto_devuelto),Number(d.monto_deposito_cliente));
   const ledger=(await c.query('SELECT id_pago_deuda,monto FROM tb_pago_deuda_match_distribucion WHERE id_operacion_retorno=$1 ORDER BY id_pago_deuda',[source.id])).rows;assert.equal(ledger.length,2);assert.equal(ledger.reduce((s,r)=>s+Number(r.monto),0),3000);
   const cash=async()=> (await c.query("SELECT count(*)::int count,coalesce(sum(monto_ingreso),0) amount FROM tb_operacion_caja WHERE id_operacion_proceso=$1 AND tipo_origen='PAGO_DEUDA_DEVOLUCION' AND tipo_movimiento='INGRESO'",[source.id])).rows[0];assert.deepEqual(await cash(),{count:1,amount:'3000.00'});
   const rows=(await c.query("SELECT * FROM f_get_tb_pago_deuda_bandeja('banbif')")).rows.map(r=>r.f_get_tb_pago_deuda_bandeja);for(const d of debts){const r=rows.find(r=>r.id===d.id);assert.ok(r?.pd_match_multiple);assert.equal(Number(r.pd_retorno_monto_devolucion),Number(d.monto_deposito_cliente));}
   for(const d of debts){const parent=(await c.query('SELECT id_operacion_padre FROM tb_operacion_proceso WHERE id=$1',[d.id])).rows[0].id_operacion_padre;const r=(await c.query('SELECT * FROM f_get_tb_pago_deuda(p_id:=$1)',[parent])).rows[0]?.f_get_tb_pago_deuda;assert.ok(r?.pd_match_multiple);assert.equal(Number(r.pd_retorno_monto_devolucion),Number(d.monto_deposito_cliente));}
   const first=await fingerprint();await match();assert.deepEqual(await fingerprint(),first,'Replay changed data');checks.push('atomic 1000+2000, allocated read amounts and idempotency');
   for(const id of ids){const r=(await c.query('SELECT f_patch_tb_pago_deuda_pagado($1) result',[id])).rows[0].result;assert.ok(!r.error,JSON.stringify(r));}assert.deepEqual(await cash(),{count:1,amount:'3000.00'});checks.push('finalize both debts without duplicate return income');
   const closure=(await c.query('SELECT id FROM tb_caja_operativa_cierre ORDER BY id DESC LIMIT 1')).rows[0];if(closure){await c.query('UPDATE tb_operacion_proceso SET id_caja_cierre=$1 WHERE id=$2',[closure.id,source.id]);for(const id of ids)assert.equal((await c.query('SELECT f_get_tb_pago_deuda_tiene_cierre($1) value',[id])).rows[0].value,true);checks.push('closed shared return protects both families');}
  }finally{await c.query('ROLLBACK');}
  assert.deepEqual(await fingerprint(),initial,'Rollback changed financial data');
  for(const test of ['bad total','different DNI','different bank','one unavailable','invalid source account']){
   await c.query('BEGIN');try{
    if(test==='bad total')await c.query('UPDATE tb_operacion_proceso SET monto_deposito_cliente=3001 WHERE id=$1',[source.id]);
    if(test==='different DNI')await c.query("UPDATE tb_operacion_proceso SET dni_cliente='00000000' WHERE id=$1",[ids[1]]);
    if(test==='different bank')await c.query('UPDATE tb_operacion_proceso SET id_banco_empresa_cuenta_salida=2 WHERE id=$1',[ids[1]]);
    if(test==='one unavailable')await c.query("UPDATE tb_operacion_proceso SET nombre_estado='Pagado',id_estado=4 WHERE id=$1",[ids[1]]);
    if(test==='invalid source account')await c.query('UPDATE tb_operacion_proceso SET id_empresa_cuenta_ingreso=NULL WHERE id=$1',[source.id]);
    let failed=false;try{await match();}catch{failed=true;}assert.ok(failed,test);checks.push(test+' rejected');
   }finally{await c.query('ROLLBACK');}assert.deepEqual(await fingerprint(),initial,'Failed case changed data');
  }
  fs.writeFileSync(dir+'/tests.json',JSON.stringify({passed:true,checks,financialRollbackVerified:true},null,2));console.log(JSON.stringify({checks,rollback:true},null,2));
 }
 }finally{await c.end();}}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
