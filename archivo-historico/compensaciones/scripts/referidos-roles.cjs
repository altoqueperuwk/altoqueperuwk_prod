// Roles reales; registros, revision y rechazos ficticios bajo ROLLBACK.
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { connection } = require('./db-development.cjs');
async function run() {
 const c=connection(process.argv[2]);let checks=0;
 const check=(value)=>{assert.ok(value,`Comprobacion ${checks+1}`);checks++;};
 await c.connect();
 try {
  await c.query('BEGIN');
  const actor=async(id)=>{
   await c.query('RESET ROLE');
   const uuid=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[id])).rows[0].auth_user_id;
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[uuid,JSON.stringify({sub:uuid,role:'authenticated'})]);
   await c.query('SET LOCAL ROLE authenticated');
  };
  const context=async()=>(await c.query('SELECT f_get_compensacion_referido_contexto() v')).rows[0].v;
  const register=async()=>(await c.query("SELECT f_post_compensacion_referido('99862002','QA roles ROLLBACK',$1) v",[randomUUID()])).rows[0].v;
  const denied=async(sql,params)=>{
   await c.query('SAVEPOINT expected');let message='';
   try{await c.query(sql,params);}catch(e){message=e.message;}finally{await c.query('ROLLBACK TO SAVEPOINT expected');}
   check(/Solo el administrador/.test(message));
  };
  await actor(15);
  check((await context()).puede_registrar && !(await context()).puede_aprobar && !(await context()).puede_revisar);
  await c.query('SAVEPOINT chief_registration');
  check((await register()).estado_referido==='PENDIENTE');
  await c.query('ROLLBACK TO SAVEPOINT chief_registration');
  await actor(24);check((await context()).puede_registrar && !(await context()).puede_aprobar);
  const ref=await register();check(ref.estado_referido==='PENDIENTE');
  await actor(15);
  await denied("SELECT f_post_tb_compensacion_referido_resolver($1,'RECHAZADO',NULL,'QA')",[ref.id]);
  await denied("SELECT f_post_tb_compensacion_evento_resolver($1,'RECHAZADO','QA')",[ref.id_evento]);
  await denied("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','QA',220,1)",[ref.id_evento]);
  await denied("SELECT f_post_compensacion_referido_efectivizacion_resolver($1,'RECHAZADO','QA')",[ref.id_evento]);
  await actor(20);check((await context()).puede_aprobar && (await context()).puede_revisar);
  await c.query('RESET ROLE'); // Helper privado: conserva claims, sin ampliar su ACL.
  check((await c.query("SELECT f_private_compensacion_evento_validar_alcance($1,'APROBAR',false) v",[ref.id_evento])).rows[0].v.id_usuario===20);
  await c.query('SET LOCAL ROLE authenticated');
  await c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'RECHAZADO',NULL,'QA roles ROLLBACK')",[ref.id]);
  await c.query('RESET ROLE');
  check((await c.query('SELECT estado_referido FROM tb_compensacion_referido WHERE id=$1',[ref.id])).rows[0].estado_referido==='RECHAZADO');
  // La regla de tarjetas/llamadas no se transforma en exclusiva de administrador.
  await actor(15);
  await c.query('RESET ROLE');
  check((await c.query("SELECT f_private_compensacion_evento_validar_alcance(303,'APROBAR',false) v")).rows[0].v.id_usuario===15);
  console.log(JSON.stringify({checks,passed:true,fixtures:'ROLLBACK',bonusApproved:false}));
 } finally {await c.query('ROLLBACK');await c.end();}
}
run().catch(e=>{console.error(e.message);process.exitCode=1});
