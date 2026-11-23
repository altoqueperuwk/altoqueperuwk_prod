// Guard de conexión de desarrollo reutilizado; nunca conecta a producción.
const {make,extract,root}=require('./dev-match-concurrency.cjs');
const fs=require('node:fs');
const assert=require('node:assert/strict');
const dir=root+'/archivo-historico/outputs/pos-paid-delete-dev-20261104';
const name='f_patch_tb_operacion_proceso_eliminar';
async function main(){const c=make();await c.connect();fs.mkdirSync(dir,{recursive:true});try{
 if(process.argv.includes('--inspect')){
  console.log(JSON.stringify((await c.query(`SELECT o.id,o.id_estado,o.nombre_estado,o.id_usuario_solicitud,
   (SELECT count(*) FROM tb_operacion_caja m WHERE m.id_operacion_proceso=o.id) movements,
   (SELECT count(*) FROM tb_operacion_caja m WHERE m.id_operacion_proceso=o.id AND m.id_caja_cierre IS NOT NULL) closed
   FROM tb_operacion_proceso o WHERE o.ruta_origen='pos' ORDER BY o.id DESC LIMIT 10`)).rows));
  console.log(JSON.stringify((await c.query(`SELECT u.id,u.id_rol,(u.auth_user_id IS NOT NULL) linked,u.id_estado FROM tb_usuario u WHERE u.id_estado=1 ORDER BY u.id LIMIT 15`)).rows));
 }
 if(process.argv.includes('--deploy')||process.argv.includes('--refresh')){
  const before=(await c.query("SELECT pg_get_functiondef(oid) definition FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows;
  assert.equal(before.length,1);
  if(!process.argv.includes('--refresh')){
   assert.ok(!fs.existsSync(dir+'/before.sql'),'Backup ya existe; revisar antes de repetir');
   fs.writeFileSync(dir+'/before.sql',before[0].definition);
  }
  await c.query("BEGIN; SET LOCAL lock_timeout='2s'");
  try{await c.query(extract('03.operacion_proceso_y_excel.sql',name));await c.query("NOTIFY pgrst,'reload schema'");await c.query('COMMIT');}
  catch(e){await c.query('ROLLBACK');throw e;}
  fs.writeFileSync(dir+'/deployed.json',JSON.stringify({environment:'development',function:name,at:new Date().toISOString()}));
  console.log('Una función compilada exclusivamente en desarrollo');
 }
 if(process.argv.includes('--test')){
  const checks=[];
  const fingerprint=async()=> (await c.query(`SELECT
   (SELECT md5(coalesce(string_agg(to_jsonb(o)::text,'' ORDER BY id),'')) FROM tb_operacion_proceso o) operations,
   (SELECT md5(coalesce(string_agg(to_jsonb(o)::text,'' ORDER BY id),'')) FROM tb_operacion_caja o) movements,
   (SELECT md5(coalesce(string_agg(to_jsonb(o)::text,'' ORDER BY id),'')) FROM tb_caja_operativa o) boxes`)).rows[0];
  await c.query("BEGIN; SET LOCAL lock_timeout='1500ms'; SET LOCAL statement_timeout='20s'");
  const before=await fingerprint();
  const op=(await c.query(`SELECT * FROM tb_operacion_proceso WHERE ruta_origen='pos' AND id_estado=4
   AND NOT EXISTS(SELECT 1 FROM tb_operacion_caja WHERE id_operacion_proceso=tb_operacion_proceso.id) ORDER BY id LIMIT 1`)).rows[0];
  assert.ok(op,'Se requiere POS pagado sin movimientos para fixture reversible');
  const actors=(await c.query(`SELECT id,id_rol,auth_user_id,email FROM tb_usuario WHERE id_estado=1 AND auth_user_id IS NOT NULL AND id_rol IN (1,2,3) ORDER BY id`)).rows;
  const admin=actors.find(x=>Number(x.id_rol)===1),boss=actors.find(x=>Number(x.id_rol)===3),other=actors.find(x=>Number(x.id_rol)===2);
  assert.ok(admin&&boss&&other,'Se requieren los tres perfiles');
  const claims=async actor=>{await c.query("SELECT set_config('request.jwt.claims',$1,true)",[JSON.stringify(actor?{sub:actor.auth_user_id,email:actor.email,role:'authenticated'}:{})]);};
  const call=async actor=>(await c.query('SELECT public.f_patch_tb_operacion_proceso_eliminar($1::bigint,$2::bigint) data',[op.id,actor?.id??null])).rows[0].data;
  const run=async(label,fn)=>{await c.query('SAVEPOINT case_test');try{await fn();checks.push(label);}finally{await c.query('ROLLBACK TO SAVEPOINT case_test');}};
  for(const [label,actor] of [['Administrador',admin],['Jefe de tienda',boss]]){
   await run(label+' puede eliminar POS pagado de otro solicitante',async()=>{
    await c.query('UPDATE tb_operacion_proceso SET id_usuario_solicitud=$2 WHERE id=$1',[op.id,other.id]);
    await claims(actor);const result=await call(actor);assert.ok(!result.error,JSON.stringify(result));assert.equal(Number(result.id_estado),10);
    const backup=(await c.query('SELECT id_estado_anterior,id_usuario FROM tb_operacion_proceso_eliminada WHERE id_operacion_proceso=$1',[op.id])).rows[0];
    assert.equal(Number(backup.id_estado_anterior),4);assert.equal(Number(backup.id_usuario),Number(actor.id));
   });
  }
  await run('Otro perfil no puede eliminar POS pagado',async()=>{await claims(other);assert.match((await call(other)).error,/Solo administrador/);});
  await run('Se rechaza sesión ausente',async()=>{await claims(null);assert.match((await call(admin)).error,/Sesion autenticada/);});
  await run('Se rechaza suplantación de p_id_usuario',async()=>{await claims(other);assert.match((await call(admin)).error,/Solo administrador/);});
  await run('Administrador no puede atribuir la eliminación a otro usuario',async()=>{await claims(admin);assert.match((await call(boss)).error,/no corresponde/);});
  await run('Un administrador inactivo no puede eliminar POS pagado',async()=>{await c.query('UPDATE tb_usuario SET id_estado=2 WHERE id=$1',[admin.id]);await claims(admin);assert.match((await call(admin)).error,/Solo administrador/);});
  await run('El estado Pagado también se protege por ID aunque la etiqueta sea inconsistente',async()=>{await c.query("UPDATE tb_operacion_proceso SET nombre_estado='Pendiente' WHERE id=$1",[op.id]);await claims(other);assert.match((await call(other)).error,/Solo administrador/);});
  await run('No se habilita eliminación de pagados en otras rutas bancarias',async()=>{await c.query("UPDATE tb_operacion_proceso SET ruta_origen='bbva' WHERE id=$1",[op.id]);await claims(admin);assert.match((await call(admin)).error,/Pagada/);});
  await run('No elimina una operación que ya está Eliminada',async()=>{await c.query("UPDATE tb_operacion_proceso SET id_estado=10,nombre_estado='Eliminado' WHERE id=$1",[op.id]);await claims(admin);assert.match((await call(admin)).error,/Eliminada/);});
  // Un movimiento sintético se crea únicamente dentro de este SAVEPOINT.
  const movement=(await c.query('SELECT to_jsonb(m) row FROM tb_operacion_caja m ORDER BY id LIMIT 1')).rows[0]?.row;
  assert.ok(movement,'Se requiere un movimiento base para verificar la reversión');
  const addMovement=async(closed=false)=>{
   const row={...movement,id:-90411001,id_operacion_proceso:Number(op.id),id_operacion_caja_relacionada:null,
    tipo_movimiento:'INGRESO',nombre_estado:'Pagado',id_estado:4,monto_ingreso:100,monto_gasto:0,monto_ganancia:0,monto_salida:0,
    id_caja_cierre:null,flag_contabiliza_operacion:true};
   if(closed){await c.query(`INSERT INTO tb_caja_operativa_cierre(id,id_caja,id_empresa,id_empresa_cuenta_bancaria,id_estado,fecha_apertura)
    OVERRIDING SYSTEM VALUE SELECT -90411002,id,id_empresa,id_empresa_cuenta_bancaria,id_estado,fecha_apertura FROM tb_caja_operativa WHERE id=$1`,[row.id_caja]);row.id_caja_cierre=-90411002;}
   await c.query('INSERT INTO tb_operacion_caja OVERRIDING SYSTEM VALUE SELECT (jsonb_populate_record(NULL::public.tb_operacion_caja,$1::jsonb)).*',[JSON.stringify(row)]);return row;
  };
  await run('POS pagado con movimiento abierto revierte saldo y conserva snapshot',async()=>{
   const row=await addMovement();await claims(admin);
   const saldo=(await c.query('SELECT saldo_actual FROM tb_caja_operativa WHERE id=$1',[row.id_caja])).rows[0].saldo_actual;
   await c.query(`SELECT f_apply_tb_operacion_caja_delta(p_id_caja:=$1::bigint,p_tipo_movimiento:='INGRESO',p_nombre_estado:='Pagado',p_monto_ingreso:=100::numeric,p_monto_gasto:=0::numeric,p_monto_ganancia:=0::numeric,p_monto_salida:=0::numeric,p_flag_contabiliza_operacion:=true,p_factor:=1,p_id_usuario:=$2::bigint)`,[row.id_caja,admin.id]);
   const result=await call(admin);assert.ok(!result.error,JSON.stringify(result));assert.equal(result.movimientos_revertidos,1);
   assert.equal((await c.query('SELECT count(*)::int n FROM tb_operacion_caja WHERE id=$1',[row.id])).rows[0].n,0);
   assert.equal(Number((await c.query('SELECT saldo_actual FROM tb_caja_operativa WHERE id=$1',[row.id_caja])).rows[0].saldo_actual),Number(saldo));
   assert.equal((await c.query('SELECT jsonb_array_length(movimientos_snapshot) n FROM tb_operacion_proceso_eliminada WHERE id_operacion_proceso=$1',[op.id])).rows[0].n,1);
  });
  await run('Un POS pagado con movimientos cerrados sigue protegido',async()=>{await addMovement(true);await claims(admin);assert.match((await call(admin)).error,/movimientos cerrados/);});
  await run('El cierre de la operación también impide eliminar aunque no tenga movimientos',async()=>{
   const row=await addMovement(true);await c.query('DELETE FROM tb_operacion_caja WHERE id=$1',[row.id]);
   await c.query('UPDATE tb_operacion_proceso SET id_caja_cierre=$2 WHERE id=$1',[op.id,row.id_caja_cierre]);
   await claims(admin);assert.match((await call(admin)).error,/incluida en un cierre/);
  });
  await run('Saldo insuficiente para reversión devuelve error sin eliminar',async()=>{const row=await addMovement();await c.query('UPDATE tb_caja_operativa SET saldo_actual=0 WHERE id=$1',[row.id_caja]);await claims(admin);assert.match((await call(admin)).error,/saldo suficiente/);assert.equal(Number((await c.query('SELECT id_estado FROM tb_operacion_proceso WHERE id=$1',[op.id])).rows[0].id_estado),4);});
  assert.deepEqual(await fingerprint(),before);await c.query('ROLLBACK');
  const report={environment:'development',at:new Date().toISOString(),checks,financialRollbackVerified:true};fs.writeFileSync(dir+'/tests.json',JSON.stringify(report,null,2));console.log(JSON.stringify(report,null,2));
 }
}finally{await c.query('ROLLBACK').catch(()=>{});await c.end();}}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
