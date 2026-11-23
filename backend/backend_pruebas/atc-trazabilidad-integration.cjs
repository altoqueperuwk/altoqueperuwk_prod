// Development only, real public RPCs. Every synthetic record is rolled back.
const assert=require('node:assert/strict'),crypto=require('node:crypto'),fs=require('node:fs'),path=require('node:path');
const {connection,artifactDir}=require('../../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(process.env.ATC_PG_MODULE||'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const tests=[];
const value=async(sql,args=[]) =>(await c.query(sql,args)).rows[0]?.v;
async function actor(role){const user=(await c.query("SELECT u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE u.id_rol=$1 AND u.auth_user_id IS NOT NULL AND upper(btrim(e.nombre))='ACTIVO' ORDER BY CASE WHEN u.username='atc_ivonne' THEN 0 ELSE 1 END,u.id LIMIT 1",[role])).rows[0];assert.ok(user);await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[user.auth_user_id,JSON.stringify({sub:user.auth_user_id,role:'authenticated'})]);}
(async()=>{await c.connect();try{
 await c.query("BEGIN; SET LOCAL lock_timeout='2s'; SET LOCAL statement_timeout='45s'");
 await actor(4);
 const month=await value("SELECT date_trunc('month',now() AT TIME ZONE 'America/Lima')::date::text v");
 const source=await value('SELECT f_get_compensacion_pancake_estado($1) v',[month]);
 assert.equal(source.estado,'SIN_FUENTE'); tests.push('ATC consulta Sin Fuente sin datos privados');
 for(const kind of ['llamada','tarjeta']) {
  const doc=String(80000000+crypto.randomInt(9999999)); const key=crypto.randomUUID();
  await c.query('SAVEPOINT trace_case');
  await c.query('SET LOCAL ROLE authenticated');
  const query=kind==='llamada'?"SELECT f_post_compensacion_llamada_trazable($1,'SYNTHETIC ROLLBACK',$2,NULL,NULL,'https://example.test/proof') v":"SELECT f_post_compensacion_tarjeta_trazable($1,'SYNTHETIC ROLLBACK',current_date,'Intento bloqueado documentado',$2,'https://example.test/proof',NULL) v";
  const first=await value(query,[doc,key]);const retry=await value(query,[doc,key]);assert.equal(first.id,retry.id);
  await c.query('RESET ROLE');
  await value('SELECT f_private_compensacion_atc_trazabilidad_validar($1) v',[first.id]);
  const evidence=await value("SELECT jsonb_array_length(evidencia) v FROM tb_compensacion_evento WHERE id=$1",[first.id]);assert.ok(evidence>0);
  assert.equal(await value("SELECT count(*)::int v FROM tb_compensacion_evento_referencia WHERE id_evento=$1 AND tipo_referencia='OPERACION'",[first.id]),0);
  tests.push(kind+': RPC autenticada, sustento sin operación, reintento único');
  await c.query('ROLLBACK TO SAVEPOINT trace_case');
 }
 await actor(1);
 for(const criterion of ['ATENCIONES','CALIFICACIONES']){
  const rank=await value('SELECT f_get_compensacion_mes_ranking($1,$2) v',[month,criterion]);
  assert.ok(Array.isArray(rank.candidatos));
  if(criterion==='ATENCIONES')assert.equal(rank.estado,'SIN_FUENTE');
  tests.push('Ranking '+criterion+': contrato real disponible, sin adjudicar');
 }
 await c.query('ROLLBACK');
 const dir=artifactDir('ATC-TRAZABILIDAD-INTEGRATION');
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,rollback:true,tests},null,2));
 console.log(JSON.stringify({dir,passed:tests.length,rollback:true,tests},null,2));
}finally{await c.query('ROLLBACK').catch(()=>{});await c.end();}})().catch(e=>{console.error('FAIL '+e.code+' '+e.message+' '+(e.where||''));process.exitCode=1;});
