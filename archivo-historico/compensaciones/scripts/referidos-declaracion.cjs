// Prueba del formulario legacy: sin modificar datos reales (ROLLBACK).
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {connection} = require('./db-development.cjs');
async function run() {
 const c=connection(process.argv[2]); let checks=0;
 const check=value=>{assert.ok(value,`Comprobacion ${checks+1}`);checks++;};
 await c.connect();
 try {
  await c.query('BEGIN');
  const actor=async id=>{
   await c.query('RESET ROLE');
   const uuid=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[id])).rows[0].auth_user_id;
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[uuid,JSON.stringify({sub:uuid,role:'authenticated'})]);
   await c.query('SET LOCAL ROLE authenticated');
  };
  for(const id of [24,15]) {
   await actor(id);
   await c.query('SAVEPOINT registration');
   const key=randomUUID();
   const params=['99862002','QA declaracion rollback',key,'Nombre declarado QA',5500.25,1];
   const sql='SELECT f_post_compensacion_referido_declaracion($1,$2,$3,$4,$5,$6) v';
   const ref=(await c.query(sql,params)).rows[0].v;
   check(ref.estado_evento==='PENDIENTE');
   check((await c.query(sql,params)).rows[0].v.id===ref.id);
   const item=(await c.query('SELECT f_get_tb_compensacion_referido(p_id=>$1) v',[ref.id])).rows[0].v.items[0];
   check(Number(item.monto_declarado)===5500.25 && !!item.banco_declarado);
   check(item.nombre_referido_snapshot==='Nombre declarado QA' && !item.importe_aprobado && item.operaciones.length===0);
   await c.query('SAVEPOINT conflict');
   let denied=false;
   try{await c.query(sql,[...params.slice(0,4),5501.25,1]);}catch(e){denied=/otra declaración/.test(e.message);}
   await c.query('ROLLBACK TO SAVEPOINT conflict');check(denied);
   for(const bad of [0,-1,1.001,'NaN']) {
    await c.query('SAVEPOINT invalid');let failed=false;
    try{await c.query(sql,[...params.slice(0,4),bad,1]);}catch(e){failed=/monto mayor/.test(e.message);}
    await c.query('ROLLBACK TO SAVEPOINT invalid');check(failed);
   }
   await c.query('ROLLBACK TO SAVEPOINT registration');
  }
  console.log(JSON.stringify({checks,passed:true,fixtures:'ROLLBACK',approvedBonus:false}));
 } finally {await c.query('ROLLBACK');await c.end();}
}
run().catch(e=>{console.error(e.message);process.exitCode=1;});
