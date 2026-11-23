const fs=require('node:fs');
const {make,dir}=require('./dev-match-concurrency.cjs');
const {match,begin,state,fingerprint,hash}=require('./dev-match-concurrency-tests.cjs');
const pairs=JSON.parse(fs.readFileSync(dir+'/pairs-before.json','utf8'));
const old=JSON.parse(fs.readFileSync(dir+'/before-functions.json','utf8'));
async function paid(c,p){const r=(await c.query('SELECT f_patch_tb_pago_deuda_pagado($1::bigint) result',[p.debt])).rows[0].result;if(r?.error)throw Error(r.error);return r;}
async function main(){const c=make(),a=make(),b=make();await Promise.all([c.connect(),a.connect(),b.connect()]);const checks=[];try{
 const before=await fingerprint(c),p=pairs[0],q=pairs[1];
 let prev,next;
 for(const original of [true,false]){await begin(c);try{if(original)for(const f of old)await c.query(f.definition);await paid(c,p);const st=await state(c,p);if(original)prev=st;else next=st;}finally{await c.query('ROLLBACK');}}
 if(hash(prev)!==hash(next))throw Error('Paid financial regression');checks.push({test:'paid-financial-baseline',passed:true});
 // A finalization holds company A's box; a replayed transfer of another debt
 // waits for that same box and completes after A rolls back.
 await Promise.all([begin(a),begin(b)]);
 try{await paid(a,p);const start=performance.now();const pending=b.query('SELECT f_patch_tb_pago_deuda_salida($1::bigint) result',[q.debt]);await new Promise(r=>setTimeout(r,300));await a.query('ROLLBACK');const r=(await pending).rows[0].result;if(r?.error)throw Error(r.error);checks.push({test:'paid-vs-transfer-same-box',ms:Math.round(performance.now()-start),passed:true});}finally{await Promise.all([a.query('ROLLBACK'),b.query('ROLLBACK')]);}
 // Match legacy branch: an existing EF income must be reused, not duplicated.
 const cloneId=-92121001;
 for(const original of [true,false]){await begin(c);try{
  if(original)for(const f of old)await c.query(f.definition);
  await c.query("INSERT INTO tb_operacion_proceso OVERRIDING SYSTEM VALUE SELECT (jsonb_populate_record(NULL::tb_operacion_proceso,to_jsonb(o)||jsonb_build_object('id',$1::bigint,'id_estado',3,'nombre_estado','Pendiente','tipo_servicio','EFECTIVIZACION','tipo_flujo_pago_deuda',NULL,'id_operacion_match',NULL,'monto_devuelto',0,'resultado_comision_servicio',50,'monto_transferencia_cliente',4950,'fecha_pagado',NULL))).* FROM tb_operacion_proceso o WHERE id=$2",[cloneId,p.effect]);
  await c.query("SELECT f_post_tb_operacion_caja(p_id_caja:=$1,p_tipo_origen:='EFECTIVIZACION',p_tipo_movimiento:='INGRESO',p_id_operacion_proceso:=$2,p_monto_ingreso:=5000,p_monto_gasto:=6.25,p_monto_ganancia:=43.75,p_id_estado:=4)",[p.box,cloneId]);
  const cp={...p,effect:cloneId};await match(c,cp);const st=await state(c,cp);if(st.mov.filter(x=>Number(x.id_operacion_proceso)===cloneId).length!==1)throw Error('Legacy movement duplicated');if(original)prev=st;else next=st;
 }finally{await c.query('ROLLBACK');}}
 if(hash(prev)!==hash(next))throw Error('Legacy match financial regression');checks.push({test:'legacy-income-reused-financial-baseline',passed:true});
 // An internal business failure after the match updates must abort the entire
 // statement, not return HTTP-success JSON with a partially updated debt.
 await begin(c);try{
  await c.query("INSERT INTO tb_operacion_proceso OVERRIDING SYSTEM VALUE SELECT (jsonb_populate_record(NULL::tb_operacion_proceso,to_jsonb(o)||jsonb_build_object('id',$1::bigint,'id_estado',3,'nombre_estado','Pendiente','tipo_servicio','EFECTIVIZACION','tipo_flujo_pago_deuda',NULL,'id_operacion_match',NULL,'monto_devuelto',0,'id_empresa_ingreso',NULL,'id_empresa_cuenta_ingreso',NULL,'fecha_pagado',NULL))).* FROM tb_operacion_proceso o WHERE id=$2",[cloneId,p.effect]);
  const beforeCall=await fingerprint(c);await c.query('SAVEPOINT invalid_match');let code;
  try{await match(c,{...p,effect:cloneId});}catch(e){code=e.code;}
  if(code!=='P0001')throw Error('Expected atomic business exception, got '+code);
  await c.query('ROLLBACK TO SAVEPOINT invalid_match');if(beforeCall!==await fingerprint(c))throw Error('Failed match left partial writes');
  checks.push({test:'internal-business-error-full-statement-rollback',code,passed:true});
 }finally{await c.query('ROLLBACK');}
 if(before!==await fingerprint(c))throw Error('Extra tests persisted financial changes');checks.push({test:'all-extra-tests-rolled-back',passed:true});
 fs.writeFileSync(dir+'/extra-tests.json',JSON.stringify(checks,null,2));console.log(JSON.stringify(checks,null,2));
 }finally{await Promise.all([c.end(),a.end(),b.end()]);}}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
