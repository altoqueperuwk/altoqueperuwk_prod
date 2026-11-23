// Prueba sobre referido BCP existente; toda decisión financiera se revierte con ROLLBACK.
const assert = require('node:assert/strict');
const {connection} = require('./db-development.cjs');
async function run() {
 const c=connection(process.argv[2]); await c.connect(); let checks=0;
 const check=v=>{assert.ok(v,`Comprobación ${++checks}`);};
 const q=async(sql,args)=>(await c.query(sql,args)).rows[0]?.v;
 const actor=async id=>{
  await c.query('RESET ROLE');
  const uuid=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[id])).rows[0].auth_user_id;
  await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[uuid,JSON.stringify({sub:uuid,role:'authenticated'})]);
  await c.query('SET LOCAL ROLE authenticated');
 };
 const denied=async(sql,args,pattern)=>{
  await c.query('SAVEPOINT denial'); let message='';
  try{await c.query(sql,args);}catch(e){message=e.message;}
  await c.query('ROLLBACK TO SAVEPOINT denial'); assert.match(message,pattern);checks++;
 };
 const read=async()=> (await q('SELECT f_get_tb_compensacion_referido(p_id=>79) v')).items[0];
 const reverse='SELECT f_post_compensacion_referido_revertir(79,$1,$2)';
 const baseline=(await c.query('SELECT to_jsonb(op) snapshot FROM tb_operacion_proceso op WHERE id=21996')).rows;
 try{
  await c.query('BEGIN');await actor(20);
  await c.query("SELECT f_post_tb_compensacion_referido_resolver(79,'APROBADO',21996,'QA reversión; rollback')");
  let item=await read();check(item.estado_referido==='VALIDADO' && !!item.version_evento);
  const version=item.version_evento;
  for(const id of [24,15]){await actor(id);await denied(reverse,[version,'QA'],/Solo el administrador|No tiene permiso|No tiene acceso/i);}
  await actor(20);
  await denied(reverse,[version,' '],/motivo/i);
  await denied(reverse,['2000-01-01','QA'],/cambió/i);
  await c.query('SAVEPOINT locked_state');await c.query('RESET ROLE');
  await c.query("UPDATE tb_compensacion_evento SET estado_evento='LIQUIDADO' WHERE id=339");await actor(20);
  await denied(reverse,[version,'QA'],/liquidado|cambió/i);
  await c.query('ROLLBACK TO SAVEPOINT locked_state');
  await c.query('SAVEPOINT closed_period');await c.query('RESET ROLE');
  await c.query(`INSERT INTO tb_compensacion_periodo(periodo,nombre,fecha_inicio,fecha_fin,estado_periodo,id_usuario_abre,fecha_aprobacion,fecha_cierre)
   SELECT periodo_imputacion,'QA rollback',periodo_imputacion,(periodo_imputacion+interval '1 month - 1 day')::date,'CERRADO',20,now(),now()
   FROM tb_compensacion_evento WHERE id=339
   ON CONFLICT(periodo) DO UPDATE SET estado_periodo='CERRADO',fecha_aprobacion=now(),fecha_cierre=now()`);await actor(20);
  await denied(reverse,[version,'QA'],/periodo|cerrado/i);
  await c.query('ROLLBACK TO SAVEPOINT closed_period');
  await c.query(reverse,[version,'QA validación equivocada; rollback']);
  item=await read();check(item.estado_referido==='PENDIENTE' && item.estado_evento==='PENDIENTE' && item.importe_aprobado===null);
  check(Number((await q('SELECT f_get_compensacion_referido_operacion(79) v')).id)===21996);
  await c.query('RESET ROLE');
  check((await c.query("SELECT * FROM tb_compensacion_evento_revision WHERE id_evento=339 AND etapa='ADMIN_REFERIDO_REVERSION' AND comentario='QA validación equivocada; rollback'")).rowCount===1);
  check((await c.query('SELECT * FROM tb_compensacion_referido_operacion WHERE id_evento=339')).rowCount===1);
  await actor(20);
  await denied(reverse,[version,'QA'],/cambió|Solo se puede/i);
  await c.query("SELECT f_post_tb_compensacion_referido_resolver(79,'APROBADO',21996,'QA nueva aprobación; rollback')");
  item=await read();check(item.estado_referido==='VALIDADO' && Number(item.importe_aprobado)===0.85);
  await c.query('RESET ROLE');
  check((await c.query('SELECT * FROM tb_compensacion_referido_operacion WHERE id_evento=339')).rowCount===1);
  check((await c.query('SELECT * FROM tb_compensacion_evento_referencia WHERE id_evento=339 AND id_operacion=21996')).rowCount===1);
  // Fixture adicional exclusivamente transaccional para comprobar la reversión en cascada.
  const extra=(await c.query(`INSERT INTO tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,
    id_colaborador_responsable,id_sucursal_origen,id_sucursal_responsable,fecha_evento,periodo_imputacion,
    fuente,clave_origen,titulo,datos,estado_evento,id_regla_aplicada,base_calculo,cantidad,tarifa_aplicada,
    importe_aprobado,id_usuario_registra,criterios_validacion_snapshot)
    SELECT id_tipo_evento,id_colaborador_beneficiario,id_colaborador_responsable,id_sucursal_origen,
    id_sucursal_responsable,fecha_evento,periodo_imputacion,fuente,'QA-REVERSION-'||gen_random_uuid(),
    'QA cascada rollback',jsonb_build_object('id_referido',79),estado_evento,id_regla_aplicada,base_calculo,
    cantidad,tarifa_aplicada,importe_aprobado,id_usuario_registra,criterios_validacion_snapshot
    FROM tb_compensacion_evento WHERE id=339 RETURNING id`)).rows[0].id;
  await actor(20);
  const cascada=await q(reverse+' v',[item.version_evento,'QA cascada rollback']);
  check(cascada.validaciones_revertidas===2);
  await c.query('RESET ROLE');
  check((await c.query("SELECT id FROM tb_compensacion_evento WHERE id=$1 AND estado_evento='PENDIENTE' AND importe_aprobado IS NULL",[extra])).rowCount===1);
  check((await c.query("SELECT id FROM tb_compensacion_evento_revision WHERE id_evento=$1 AND etapa='ADMIN_REFERIDO_REVERSION'",[extra])).rowCount===1);
 }finally{await c.query('ROLLBACK');
  assert.deepEqual((await c.query('SELECT to_jsonb(op) snapshot FROM tb_operacion_proceso op WHERE id=21996')).rows,baseline);
  await c.end();
 }
 console.log(JSON.stringify({passed:true,checks,decisiones:'ROLLBACK',operacionesSinCambios:true}));
}
run().catch(e=>{console.error(e.message);process.exitCode=1;});
