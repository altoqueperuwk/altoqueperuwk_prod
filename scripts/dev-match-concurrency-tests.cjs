const fs=require('node:fs'),crypto=require('node:crypto');
const {make,dir}=require('./dev-match-concurrency.cjs');
const pairs=JSON.parse(fs.readFileSync(dir+'/pairs-before.json','utf8'));
const pA=pairs.find(x=>x.company==='7'),pB=pairs.find(x=>x.company==='12'),pA2=pairs.filter(x=>x.company==='7')[1];
const sql='SELECT public.f_patch_tb_pago_deuda_match($1::bigint,$2::bigint,1,\'jhon\') result';
const hash=x=>crypto.createHash('sha256').update(JSON.stringify(x)).digest('hex');
async function match(c,p){const r=(await c.query(sql,[p.debt,p.effect])).rows[0].result;if(r?.error)throw Error(r.error);if(Number(r.id)!==Number(p.effect))throw Error('Unexpected match result');return r;}
async function begin(c){await c.query("BEGIN; SET LOCAL statement_timeout='10s'; SET LOCAL lock_timeout='3s'");}
async function state(c,p){return {ops:(await c.query("SELECT id,id_estado,tipo_servicio,tipo_flujo_pago_deuda,id_operacion_match,monto_devuelto,resultado_comision_servicio,monto_transferencia_cliente FROM tb_operacion_proceso WHERE id=ANY($1::bigint[]) ORDER BY id",[[p.effect,p.debt,p.root]])).rows,box:(await c.query('SELECT saldo_actual,saldo_total,total_recaudado,ingresos,ingresos_retenido,gastos,ganancia,ganancia_retenido,salida,operaciones FROM tb_caja_operativa WHERE id=$1',[p.box])).rows,mov:(await c.query('SELECT id_caja,id_operacion_proceso,tipo_origen,tipo_movimiento,monto_ingreso,monto_salida,monto_gasto,monto_ganancia,id_estado FROM tb_operacion_caja WHERE id_operacion_proceso=ANY($1::bigint[]) ORDER BY id_operacion_proceso,tipo_origen,tipo_movimiento',[[p.effect,p.debt,p.root]])).rows};}
async function fingerprint(c){return (await c.query("SELECT md5(jsonb_agg(to_jsonb(o) ORDER BY id)::text) ops FROM tb_operacion_proceso o")).rows[0].ops+'|'+(await c.query("SELECT md5(jsonb_agg(to_jsonb(o) ORDER BY id)::text) boxes FROM tb_caja_operativa o")).rows[0].boxes+'|'+(await c.query("SELECT md5(jsonb_agg(to_jsonb(o) ORDER BY id)::text) movements FROM tb_operacion_caja o")).rows[0].movements;}
async function main(){const c=make(),a=make(),b=make();await Promise.all([c.connect(),a.connect(),b.connect()]);const checks=[];try{
 const before=await fingerprint(c);
 const old=JSON.parse(fs.readFileSync(dir+'/before-functions.json','utf8'));
 // Financial comparison with the exact previous development definitions.
 for(const p of [pA,pB]){
  let original,next;
  await begin(c);try{for(const f of old)await c.query(f.definition);await match(c,p);original=await state(c,p);}finally{await c.query('ROLLBACK');}
  await begin(c);try{await match(c,p);next=await state(c,p);const first=hash(next);await match(c,p);if(hash(await state(c,p))!==first)throw Error('Duplicate match changed finances');}finally{await c.query('ROLLBACK');}
  if(hash(original)!==hash(next))throw Error('Financial baseline mismatch for '+p.company);
  checks.push({test:'financial-baseline-and-idempotence',company:p.company,equal:true});
 }
 // Keep company A's transaction OPEN while executing B. B must not wait for A.
 await Promise.all([begin(a),begin(b)]);
 try{await match(a,pA);const start=performance.now();await match(b,pB);checks.push({test:'different-companies-while-A-uncommitted',ms:Math.round(performance.now()-start),passed:true});}finally{await Promise.all([a.query('ROLLBACK'),b.query('ROLLBACK')]);}
 // Same box, different debts: wait briefly and then succeed, not immediate NOWAIT.
 await Promise.all([begin(a),begin(b)]);
 try{await match(a,pA);const start=performance.now();const pending=match(b,pA2);await new Promise(r=>setTimeout(r,300));await a.query('ROLLBACK');await pending;const ms=Math.round(performance.now()-start);if(ms<280)throw Error('Expected bounded waiting');checks.push({test:'same-box-released-after-300ms',ms,passed:true});}finally{await Promise.all([a.query('ROLLBACK'),b.query('ROLLBACK')]);}
 // A persistent holder must produce 55P03 and leave no partial match changes.
 await Promise.all([begin(a),begin(b)]);
 try{await a.query('SELECT id FROM tb_caja_operativa WHERE id=$1 FOR UPDATE',[pA.box]);const start=performance.now();let code;try{await match(b,pA);}catch(e){code=e.code;}if(code!=='55P03')throw Error('Expected 55P03, got '+code);await b.query('ROLLBACK');checks.push({test:'same-box-timeout-rollback',ms:Math.round(performance.now()-start),code,passed:true});}finally{await Promise.all([a.query('ROLLBACK'),b.query('ROLLBACK')]);}
 // Duplicate same match: B waits for A's family lock then observes idempotence.
 await Promise.all([begin(a),begin(b)]);
 try{await match(a,pA);const pending=match(b,pA);await new Promise(r=>setTimeout(r,250));await a.query('ROLLBACK');await pending;await match(b,pA);const st=await state(b,pA);if(st.mov.filter(x=>Number(x.id_operacion_proceso)===Number(pA.effect)).length!==1)throw Error('Duplicate return movement');checks.push({test:'same-match-concurrent',passed:true});}finally{await Promise.all([a.query('ROLLBACK'),b.query('ROLLBACK')]);}
 if(before!==await fingerprint(c))throw Error('Rollback tests changed persisted data');
 checks.push({test:'all-rollback-fingerprints-unchanged',passed:true});
 fs.writeFileSync(dir+'/rollback-tests.json',JSON.stringify(checks,null,2));console.log(JSON.stringify(checks,null,2));
 if(process.argv.includes('--commit-prepared')){
  if(fs.existsSync(dir+'/committed-matches.json'))throw Error('Already committed prepared matches');
  // Two independent workers (one per company), avoiding the session pool limit.
  // Start both workers together; each processes its company's five pairs.
  const clients=[a,b];
  const boxesBefore=(await c.query('SELECT * FROM tb_caja_operativa WHERE id=ANY($1::bigint[]) ORDER BY id',[[pA.box,pB.box]])).rows;
  fs.writeFileSync(dir+'/boxes-before-commit.json',JSON.stringify(boxesBefore,null,2));
  const started=new Date().toISOString();
  const results=(await Promise.all(clients.map(async(x,i)=>{const out=[];for(const p of pairs.filter(p=>p.company===(i===0?'7':'12'))){let attempts=0;const start=performance.now();while(true){attempts++;await begin(x);try{await match(x,p);await x.query('COMMIT');out.push({...p,ms:Math.round(performance.now()-start),attempts,success:true});break;}catch(e){await x.query('ROLLBACK');if(e.code!=='55P03'||attempts>=4){out.push({effect:p.effect,debt:p.debt,code:e.code,error:e.message,attempts,success:false});break;}await new Promise(r=>setTimeout(r,[750,1500,3000][attempts-1]));}}}return out;}))).flat();
  fs.writeFileSync(dir+'/committed-matches.json',JSON.stringify({environment:'development',started,finished:new Date().toISOString(),results},null,2));console.log(JSON.stringify({concurrentCommitted:results},null,2));
  for(const p of pairs){const st=await state(c,p);const debt=st.ops.find(x=>Number(x.id)===Number(p.debt)),root=st.ops.find(x=>Number(x.id)===Number(p.root));if(Number(debt.monto_devuelto)!==Number(p.amount)||Number(root.monto_devuelto)!==Number(p.amount))throw Error('Lost/duplicate accumulated return '+p.debt);if(st.mov.filter(x=>Number(x.id_operacion_proceso)===Number(p.effect)&&x.tipo_origen==='PAGO_DEUDA_DEVOLUCION').length!==1)throw Error('Expected exactly one return movement');await begin(c);try{const first=hash(await state(c,p));await match(c,p);if(first!==hash(await state(c,p)))throw Error('Post-commit replay changed balances');}finally{await c.query('ROLLBACK');}}
  const boxesAfter=(await c.query('SELECT * FROM tb_caja_operativa WHERE id=ANY($1::bigint[]) ORDER BY id',[[pA.box,pB.box]])).rows;
  const returns=(await c.query("SELECT id_caja,count(*)::int count,sum(monto_ingreso) amount,sum(monto_gasto) expenses FROM tb_operacion_caja WHERE id_operacion_proceso=ANY($1::bigint[]) AND tipo_origen='PAGO_DEUDA_DEVOLUCION' GROUP BY id_caja ORDER BY id_caja",[pairs.map(p=>p.effect)])).rows;
  for(const r of returns){const before=boxesBefore.find(x=>x.id===r.id_caja),after=boxesAfter.find(x=>x.id===r.id_caja);if(Number(after.saldo_actual)-Number(before.saldo_actual)!==Number(r.amount))throw Error('Box delta mismatch');if(Number(after.operaciones)-Number(before.operaciones)!==Number(r.count))throw Error('Movement count mismatch');}
  fs.writeFileSync(dir+'/post-commit-verification.json',JSON.stringify({pairs:pairs.length,exactlyOneReturnEach:true,rootAndBankAccumulatorsCorrect:true,replayUnchanged:true,returns,boxesBefore,boxesAfter},null,2));
 }
 }finally{await Promise.all([c.end(),a.end(),b.end()]);}}
module.exports={match,begin,state,fingerprint,hash};
if(require.main===module)main().catch(e=>{console.error(e.message);process.exitCode=1;});
