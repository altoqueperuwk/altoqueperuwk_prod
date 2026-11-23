// Pruebas reales en desarrollo. Todas las operaciones ficticias se revierten.
const assert = require('node:assert/strict');
const {connection} = require('./db-development.cjs');
async function run() {
 const c=connection(process.argv[2]); let checks=0;
 const check=(value)=>{assert.ok(value,`Comprobación ${checks+1}`); checks++;};
 await c.connect();
 const baseline=(await c.query('SELECT to_jsonb(op) snapshot FROM tb_operacion_proceso op WHERE id=21935')).rows[0].snapshot;
 try {
  await c.query('BEGIN');
  const actor=async(id)=>{
   await c.query('RESET ROLE');
   const uuid=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[id])).rows[0].auth_user_id;
   assert.ok(uuid);
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[uuid,JSON.stringify({sub:uuid,role:'authenticated'})]);
   await c.query('SET LOCAL ROLE authenticated');
  };
  const query=async(dni)=>(await c.query('SELECT f_get_compensacion_referido_operaciones(NULL,$1) result',[dni])).rows[0].result;
  const fails=async(fn)=>{
   await c.query('SAVEPOINT expected');let failed=false;
   try {await fn();} catch {failed=true;} finally {await c.query('ROLLBACK TO SAVEPOINT expected');}
   check(failed);
  };
  await actor(20);
  const result=await query('99862002');
  check(result.items.some(op=>op.id===21935 && op.servicio==='POS' && op.estado===baseline.nombre_estado && !op.seleccionable));
  await fails(()=>query('1'));
  await fails(()=>c.query('SELECT f_get_compensacion_referido_operaciones(-99999999,NULL)'));
  await c.query('RESET ROLE');
  for(const [i,service] of ['POS','LINKPAGO','PAGO DEUDA','EFECTIVIZACION'].entries()) {
   await c.query(`INSERT INTO tb_operacion_proceso(id,dni_cliente,tipo_servicio,nombre_estado,monto_deposito_cliente,fecha_registro,id_usuario)
     OVERRIDING SYSTEM VALUE VALUES($1,'99993801',$2,'Solicitado',100,now(),24)`,[-938001-i,service]);
  }
  await actor(24);await fails(()=>query('99993801'));
  await actor(15);await fails(()=>query('99993801'));
  await actor(20);check((await query('99993801')).items.length===4);
  await c.query('RESET ROLE');
  await c.query("UPDATE tb_operacion_proceso SET id_usuario=20 WHERE id BETWEEN -938004 AND -938001");
  await actor(24);await fails(()=>query('99993801'));
  await c.query('RESET ROLE');await c.query('SET LOCAL ROLE anon');
  await fails(()=>query('99862002'));
 } catch (error) { await c.query('ROLLBACK'); await c.end(); throw error; }
 finally { if (!c._ending) await c.query('ROLLBACK'); }
 assert.deepEqual((await c.query('SELECT to_jsonb(op) snapshot FROM tb_operacion_proceso op WHERE id=21935')).rows[0].snapshot,baseline);checks++;
 await c.end();console.log(JSON.stringify({checks,passed:true,fixtures:'ROLLBACK',realOperationUnchanged:true}));
}
run().catch(e=>{console.error(e.message);process.exitCode=1});
