// Exclusivamente BCP y los seis DNI indicados por el usuario. Datos de prueba bajo ROLLBACK.
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {connection} = require('./db-development.cjs');
const dnis=['74349643','75530746','76763506','70021564','70362416','46028120'];
async function run() {
 const c=connection(process.argv[2]); let checks=0; const results=[];
 const check=value=>{assert.ok(value,`Comprobacion ${checks+1}`);checks++;};
 await c.connect();
 const snapshots=async()=>(await c.query('SELECT to_jsonb(op) snapshot FROM tb_operacion_proceso op WHERE dni_cliente=ANY($1) ORDER BY id',[dnis])).rows;
 const baseline=await snapshots();
 try {
  await c.query('BEGIN');
  const actor=async id=>{
   await c.query('RESET ROLE');
   const uuid=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[id])).rows[0].auth_user_id;
   assert.ok(uuid);
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[uuid,JSON.stringify({sub:uuid,role:'authenticated'})]);
   await c.query('SET LOCAL ROLE authenticated');
  };
  for(const [index,dni] of dnis.entries()) {
   await c.query('RESET ROLE');
   const op=(await c.query(`SELECT op.id,op.id_cliente,op.monto_deposito_cliente monto,op.nombre_estado,op.comision_servicio,
     COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) fecha,
     public.f_private_compensacion_referido_elegible(op,op.id_cliente,now(),1) elegible_hoy,
     public.f_private_compensacion_referido_elegible(op,op.id_cliente,COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro)-interval '1 second',1) elegible_antes
     FROM tb_operacion_proceso op WHERE op.dni_cliente=$1 AND upper(btrim(op.nombre_banco_cliente))='BCP' ORDER BY id DESC LIMIT 1`,[dni])).rows[0];
   check(!!op && op.nombre_estado==='Pagado');
   check(Number(op.comision_servicio)===1 && op.elegible_antes && op.elegible_hoy);
   // Tampoco depende de una diferencia de días o meses, no solo de segundos.
   check((await c.query(`SELECT public.f_private_compensacion_referido_elegible(op,op.id_cliente,
     COALESCE(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro)+interval '1 year',1) v
     FROM tb_operacion_proceso op WHERE id=$1`,[op.id])).rows[0].v);
   const client=(await c.query('SELECT nombre FROM tb_cliente WHERE id=$1',[op.id_cliente])).rows[0];
   await actor(index%2 ? 15 : 24);
   const ctx=(await c.query('SELECT f_get_compensacion_referido_contexto() v')).rows[0].v;
   check(ctx.puede_registrar && !ctx.puede_aprobar);
   const params=[dni,'QA BCP: prueba transaccional, se revierte',randomUUID(),client.nombre?.trim() || `QA BCP ${dni}`,op.monto];
   const ref=(await c.query('SELECT f_post_compensacion_referido_declaracion($1,$2,$3,$4,$5,2) v',params)).rows[0].v;
   check(ref.estado_evento==='PENDIENTE');
   check((await c.query('SELECT f_post_compensacion_referido_declaracion($1,$2,$3,$4,$5,2) v',params)).rows[0].v.id===ref.id);
   await c.query('SAVEPOINT no_chief_approval'); let denied='';
   try {await c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',$2,'QA sin permiso')",[ref.id,op.id]);}
   catch(e){denied=e.message;}
   await c.query('ROLLBACK TO SAVEPOINT no_chief_approval');
   assert.match(denied,/Solo el administrador|No tiene permiso|No tiene acceso|propia|autorizado/i);checks++;
   await actor(20);
   const evidence=(await c.query('SELECT f_get_compensacion_referido_operaciones($1,NULL) v',[ref.id])).rows[0].v;
   const shown=evidence.items.find(item=>Number(item.id)===Number(op.id));
   check(!!shown && shown.banco==='BCP' && shown.estado==='Pagado' && shown.seleccionable);
   check(Number((await c.query('SELECT f_get_compensacion_referido_operacion($1) v',[ref.id])).rows[0].v.id)===Number(op.id));
   await c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',$2,'QA BCP aprobación retrospectiva; rollback')",[ref.id,op.id]);
   const item=(await c.query('SELECT f_get_tb_compensacion_referido(p_id=>$1) v',[ref.id])).rows[0].v.items[0];
   check(item.estado_referido==='VALIDADO' && Number(item.importe_aprobado)>0 && item.operaciones.length===1 && item.banco_declarado==='BCP');
   await c.query('SAVEPOINT duplicate'); let duplicate='';
   try {await c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',$2,'QA duplicado')",[ref.id,op.id]);}
   catch(e){duplicate=e.message;}
   await c.query('ROLLBACK TO SAVEPOINT duplicate');
   check(/Solo se pueden resolver referidos pendientes/.test(duplicate));
   results.push({dni,operacion:Number(op.id),monto:Number(op.monto),comision:Number(item.importe_aprobado),aprobacion:'Validada por administrador dentro de transacción revertida'});
  }
 } catch(error) {await c.query('ROLLBACK');await c.end();throw error;}
 finally {if (!c._ending) await c.query('ROLLBACK');}
 try {assert.deepEqual(await snapshots(),baseline);checks++;console.log(JSON.stringify({checks,passed:true,onlyBank:'BCP',fixtures:'ROLLBACK',realOperationsUnchanged:true,results}));}
 finally {await c.end();}
}
run().catch(e=>{console.error(e.message);process.exitCode=1;});
