const fs=require('node:fs'),path=require('node:path');
const {connection,artifactDir}=require('./db-development.cjs');
const main=connection(process.argv[2]),workers=[];
main.on('error',()=>{});
const dir=artifactDir('CONFIG-SIMPLE-10-RPC');
const report={environment:'development',checks:[],races:[],fixturesCommitted:false,cleaned:false};
const tables=[['tb_compensacion_asignacion',[-214006]],['tb_compensacion_meta_sede',[-214004,-214008]],['tb_compensacion_regla',[-214003]],['tb_compensacion_plan_version',[-214002]],['tb_compensacion_plan',[-214001]],['tb_compensacion_colaborador',[-214005]]];
let events=[],admin,ctx;
const check=(name,ok)=>{if(!ok)throw Error('Caso fallido: '+name);report.checks.push(name);};
const save=()=>fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
async function cleanup(){
 await main.query('BEGIN');
 try{
  const plan=(await main.query('SELECT codigo FROM tb_compensacion_plan WHERE id=-214001 FOR UPDATE')).rows[0];
  if(!plan){await main.query('ROLLBACK');return;}
  if(plan.codigo!=='TEST_RPC_RACE_10')throw Error('Propiedad del fixture no coincide: no se eliminara');
  const actual=(await main.query("SELECT id FROM tb_compensacion_evento WHERE id_colaborador_beneficiario=-214005 AND clave_origen LIKE 'TEST_RPC_RACE_10_%'")).rows.map(x=>x.id);
  for(const table of ['tb_compensacion_evento_revision','tb_compensacion_evento_referencia'])await main.query(`DELETE FROM ${table} WHERE id_evento=ANY($1::bigint[])`,[actual]);
  await main.query('DELETE FROM tb_compensacion_evento_his WHERE id=ANY($1::bigint[])',[actual]);
  await main.query('DELETE FROM tb_compensacion_evento WHERE id=ANY($1::bigint[])',[actual]);
  // Unicamente ids negativos reservados, verificados libres antes de insertar.
  await main.query('DELETE FROM tb_operacion_proceso WHERE id=ANY($1::bigint[])',[[-214007,-214009]]);
  if((await main.query("SELECT to_regclass('public.tb_operacion_proceso_his') AS t")).rows[0].t)
   await main.query('DELETE FROM tb_operacion_proceso_his WHERE id=ANY($1::bigint[])',[[-214007,-214009]]);
  for(const[table,ids]of tables){await main.query(`DELETE FROM ${table}_his WHERE id=ANY($1::bigint[])`,[ids]);await main.query(`DELETE FROM ${table} WHERE id=ANY($1::bigint[])`,[ids]);}
  await main.query('COMMIT');
  for(const[table,ids]of [...tables,['tb_operacion_proceso',[-214007,-214009]]]){
   if(Number((await main.query(`SELECT count(*) AS n FROM ${table} WHERE id=ANY($1::bigint[])`,[ids])).rows[0].n)!==0)throw Error('Limpieza incompleta: '+table);
  }
  if(Number((await main.query('SELECT count(*) AS n FROM tb_compensacion_evento WHERE id=ANY($1::bigint[])',[actual])).rows[0].n)!==0)throw Error('Limpieza incompleta: eventos');
  report.cleaned=true;report.cleanupVerified=true;
 }catch(e){await main.query('ROLLBACK');throw e;}
}
async function race(month,count){
 const ids=[];await main.query('BEGIN');
 try{
  await main.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[admin.auth_user_id]);
  for(let i=0;i<count;i++){
   const id=(await main.query("SELECT f_post_tb_compensacion_evento(p_id_tipo_evento:=$1,p_fecha_evento:=$2::timestamptz,p_id_colaborador_beneficiario:=-214005,p_evidencia:='[{\"tipo\":\"ENLACE\",\"url\":\"https://example.com/test-rpc-10\"}]'::jsonb) AS v",[ctx.tipo,`${month}-10 09:00-05`])).rows[0].v.id;
   await main.query("UPDATE tb_compensacion_evento SET estado_evento='PENDIENTE',id_usuario_registra=$2,clave_origen=$3 WHERE id=$1",[id,ctx.registrador,`TEST_RPC_RACE_10_${month}_${i}`]);ids.push(id);events.push(id);
  }
  await main.query('COMMIT');save();
 }catch(e){await main.query('ROLLBACK');throw e;}
 await main.query('BEGIN');
 const key=`compensacion:jefatura:-214005:${month}-01:${ctx.concepto}`;
 await main.query('SELECT pg_advisory_xact_lock(hashtextextended($1,0))',[key]);
 let jobs=[];
 try{
  const started=Date.now();
  jobs=ids.map((id,i)=>(async()=>{
   const c=workers[i];await c.query('BEGIN');c.racePid=(await c.query('SELECT pg_backend_pid() AS pid')).rows[0].pid;await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[admin.auth_user_id]);
   try{await c.query("SELECT f_post_compensacion_meta_jefatura_resolver($1,'Prueba concurrente ficticia',true,true,true)",[id]);await c.query('COMMIT');return {approved:true,elapsedMs:Date.now()-started};}
   catch(e){await c.query('ROLLBACK');return {approved:false,code:e.code,message:e.message,elapsedMs:Date.now()-started};}
  })());
  let blocked=0;
  for(let i=0;i<20&&blocked<count;i++){
   await main.query('SELECT pg_stat_clear_snapshot()');
   blocked=Number((await main.query("SELECT count(*) AS n FROM pg_stat_activity WHERE pid=ANY($1::int[]) AND wait_event='advisory'",[workers.slice(0,count).map(x=>x.racePid).filter(Boolean)])).rows[0].n);
   if(blocked<count)await new Promise(r=>setTimeout(r,100));
  }
  await main.query('COMMIT');
  const results=await Promise.all(jobs);report.races.push({month,count,blocked,results});save();
  check(`rpc_${count}_iniciadas_antes_de_liberar`,blocked===count);
  check(`rpc_${count}_solo_una_aprobacion`,results.filter(x=>x.approved).length===1);
  check(`rpc_${count}_duplicados_rechazados`,results.filter(x=>!x.approved).every(x=>x.code==='P0001'&&/ya fue aprobado/.test(x.message)));
  const persisted=(await main.query("SELECT count(*) AS n,sum(importe_aprobado) AS total FROM tb_compensacion_evento WHERE id=ANY($1::bigint[]) AND estado_evento='APROBADO'",[ids])).rows[0];
  check(`rpc_${count}_importe_unico_persistido`,Number(persisted.n)===1&&Number(persisted.total)===200);
  const orphan=(await main.query("SELECT count(*) AS n FROM tb_compensacion_evento WHERE id=ANY($1::bigint[]) AND estado_evento='PENDIENTE' AND criterios_validacion_snapshot ? 'revision_meta_jefatura'",[ids])).rows[0].n;
  check(`rpc_${count}_declaracion_fallida_revertida`,Number(orphan)===0);
 }finally{await main.query('ROLLBACK').catch(()=>{});await Promise.allSettled(jobs);}
}
(async()=>{
 try{
  await main.connect();
  if(process.argv.includes('--cleanup-fixture')){await cleanup();save();console.log(JSON.stringify({cleaned:report.cleaned,artifacts:dir}));return;}
  admin=(await main.query("SELECT id,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND(id_rol=1 OR flag_super_admin) ORDER BY id LIMIT 1")).rows[0];
  ctx=(await main.query(`SELECT (SELECT id FROM tb_usuario WHERE id<>$1 ORDER BY id LIMIT 1) AS registrador,
   (SELECT id FROM tb_usuario u WHERE NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador c WHERE c.id_usuario=u.id) ORDER BY id LIMIT 1) AS persona,
   (SELECT id FROM tb_estado WHERE upper(nombre)='ACTIVO' ORDER BY id LIMIT 1) AS estado,
   (SELECT id FROM tb_sucursal ORDER BY id LIMIT 1) AS sede,
   (SELECT id FROM tb_compensacion_cargo WHERE codigo='JEFE_TIENDA') AS cargo,
   (SELECT id FROM tb_compensacion_jornada WHERE codigo='GENERAL_LUN_SAB_09_18') AS jornada,
   (SELECT id FROM tb_compensacion_concepto WHERE codigo='BONO_META_SEDE') AS concepto,
   (SELECT id FROM tb_compensacion_evento_tipo WHERE codigo='META_SEDE_SAFETYPAY') AS tipo`,[admin?.id])).rows[0];
  if(!admin||Object.values(ctx).some(x=>x==null))throw Error('Faltan catalogos/identidades');
  await main.query('BEGIN');
  for(const[table,ids]of [...tables,['tb_operacion_proceso',[-214007,-214009]]]){
   if(Number((await main.query(`SELECT count(*) AS n FROM ${table} WHERE id=ANY($1::bigint[])`,[ids])).rows[0].n)!==0)throw Error('Ids reservados ocupados: '+table);
  }
  await main.query("INSERT INTO tb_compensacion_plan(id,codigo,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-214001,'TEST_RPC_RACE_10','Prueba concurrente descartable 10',$1,$2)",[ctx.estado,admin.id]);
  await main.query("INSERT INTO tb_compensacion_plan_version(id,id_plan,numero_version,fecha_inicio,estado_version,fecha_publicacion,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-214002,-214001,1,'2028-01-01','PUBLICADA',now(),$1)",[admin.id]);
  await main.query("INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,id_cargo,tipo_calculo,monto,configuracion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-214003,-214002,$1,$2,'FIJO',200,'{\"umbral_porcentaje\":100}',$3,$4)",[ctx.concepto,ctx.cargo,ctx.estado,admin.id]);
  await main.query("INSERT INTO tb_compensacion_meta_sede(id,id_plan_version,id_sucursal,codigo_indicador,periodo,valor_meta,unidad,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-214004,-214002,$1,'SAFETYPAY_MONTO','2028-02-01',1000,'MONTO',$2,$3),(-214008,-214002,$1,'SAFETYPAY_MONTO','2028-03-01',1000,'MONTO',$2,$3)",[ctx.sede,ctx.estado,admin.id]);
  await main.query("INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-214005,$1,'TEST_RPC_RACE_10','Prueba','Prueba concurrente descartable 10','2028-02-01',$2,$3)",[ctx.persona,ctx.estado,admin.id]);
  await main.query("INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-214006,-214005,$1,$2,$3,-214001,'2028-02-01','2028-03-31',$4,$5)",[ctx.cargo,ctx.sede,ctx.jornada,ctx.estado,admin.id]);
  await main.query("INSERT INTO tb_operacion_proceso(id,tipo_servicio,ruta_destino,nombre_estado,monto_deposito_cliente,fecha_pagado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-214007,'EFECTIVIZACION','safetypay','PAGADO',1000,'2028-02-10 12:00-05',$1),(-214009,'EFECTIVIZACION','safetypay','PAGADO',1000,'2028-03-10 12:00-05',$1)",[ctx.persona]);
  await main.query('COMMIT');report.fixturesCommitted=true;save();
  for(let i=0;i<6;i++){const c=connection(process.argv[2]);c.on('error',()=>{});await c.connect();workers.push(c);}
  await race('2028-02',2);await race('2028-03',6);report.status='passed';
 }catch(e){await main.query('ROLLBACK').catch(()=>{});report.status='failed';report.error={message:e.message,code:e.code};process.exitCode=1;}
 finally{
  for(const c of workers)await c.end().catch(()=>{});
  if(report.fixturesCommitted)try{await cleanup();}catch(e){report.cleanupError=e.message;process.exitCode=1;}
  save();console.log(JSON.stringify({status:report.status,checks:report.checks.length,cleaned:report.cleaned,error:report.error,cleanupError:report.cleanupError,artifacts:dir}));await main.end().catch(()=>{});
 }
})();
