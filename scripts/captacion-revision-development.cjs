const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const sql=fs.readFileSync('backend/backend_implementacion/99.compensaciones_captacion_revision.sql','utf8');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const value=async(q,p=[])=>(await c.query(q,p)).rows[0]?.v;
const claim=async(u)=>c.query("select set_config('request.jwt.claim.sub',$1,true)",[u.auth_user_id]);
const rpc=async(q,p=[])=>{await c.query('set local role authenticated');try{return await value(q,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(q,p,pattern)=>{await c.query('savepoint denial');let e;try{await rpc(q,p);}catch(cause){e=cause;}finally{await c.query('rollback to savepoint denial');await c.query('release savepoint denial');}assert.ok(e,'Expected denial');assert.match(e.message,pattern);};
(async()=>{await c.connect();let open=false;const tests=[];const dir=artifactDir('captacion-aprobacion');try{
 const users=(await c.query('select id,username,auth_user_id,id_rol from tb_usuario where auth_user_id is not null')).rows;
 const admin=users.find(u=>u.username==='administrador'),atc=users.find(u=>u.username==='atc_ivonne');assert.ok(admin&&atc);
 await c.query('begin');open=true;await c.query("set local lock_timeout='8s';set local statement_timeout='60s'");await c.query(sql);await claim(admin);
 const list=await rpc("select f_get_compensacion_clientes_nuevos('2026-11-01',1,100) v");
 const samples=['GENERAL','TIKTOK_LIVE'].map(canal=>list.items.find(j=>j.canal===canal&&j.puede_resolver));assert.ok(samples.every(Boolean),'Need existing eligible general and LIVE samples');
 for(const row of samples){
  const get=()=>rpc('select f_get_compensacion_captacion_revision($1,$2) v',[row.id,row.id_colaborador]);
  const resolve=(version,decision,reason)=>rpc('select f_post_compensacion_captacion_resolver($1,$2,$3,$4,$5) v',[row.id,row.id_colaborador,version,decision,reason]);
  let j=await get();assert.equal(j.estado_aprobacion,'PENDIENTE_APROBACION');assert.equal(Number(j.ganancia),0);
  await c.query('savepoint own');await c.query('update tb_usuario set id_rol=1 where id=$1',[atc.id]);await claim(atc);const own=await get();assert.equal(own.puede_resolver,false);assert.match(own.bloqueo_revision,/independiente/);await c.query('rollback to savepoint own');await claim(admin);
  const line={concepto_codigo:row.canal==='GENERAL'?'COMISION_REGISTRO_EFECTIVIZACION':'COMISION_TIKTOK_LIVE',id_operacion:row.id_operacion,id_regla:j.id_regla,importe:j.comision_propuesta,datos_origen:{id_cliente:row.id,id:row.id,fuente_operacion:row.canal==='GENERAL'?'CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS':'TIKTOK_CLIENTE_NUEVO_7_DIAS'}};
  const gate=()=>value('select f_private_compensacion_captacion_linea_aprobada($1,$2) v',[line,row.id_colaborador]);assert.equal(await gate(),false);
  await claim(atc);await denied('select f_get_compensacion_captacion_revision($1,$2) v',[row.id,row.id_colaborador],/exclusiva/);
  await denied('select f_post_compensacion_captacion_resolver($1,$2,$3,$4,$5) v',[row.id,row.id_colaborador,j.revision_version,'APROBADO','Validacion de prueba'],/exclusiva/);await claim(admin);
  await denied('select f_post_compensacion_captacion_resolver($1,$2,$3,$4,$5) v',[row.id,row.id_colaborador,'stale','APROBADO','Validacion de prueba'],/cambiaron/);
  await denied('select f_post_compensacion_captacion_resolver($1,$2,$3,$4,$5) v',[row.id,row.id_colaborador,j.revision_version,'APROBADO','corto'],/motivo/);
  await c.query('savepoint rejected');let rejected=await resolve(j.revision_version,'RECHAZADO','Evidencia rechazada en prueba reversible');assert.equal(rejected.estado_aprobacion,'RECHAZADO');assert.equal(Number(rejected.ganancia),0);assert.equal(await gate(),false);assert.equal(rejected.historial.length,1);await c.query('rollback to savepoint rejected');
  j=await get();const approved=await resolve(j.revision_version,'APROBADO','Fuente pagada y plazo verificados en prueba reversible');assert.equal(approved.estado_aprobacion,'APROBADO');assert.equal(Number(approved.ganancia),Number(j.comision_propuesta));assert.equal(await gate(),true);
  await denied('select f_post_compensacion_captacion_resolver($1,$2,$3,$4,$5) v',[row.id,row.id_colaborador,j.revision_version,'APROBADO','Validacion duplicada'],/cambiaron/);
  const inGeneral=await rpc("select f_get_compensacion_clientes_nuevos('2026-11-01',1,100) v");assert.equal(inGeneral.items.find(x=>x.id===row.id).estado_aprobacion,'APROBADO');
  if(row.canal==='TIKTOK_LIVE'){const live=await rpc("select f_get_compensacion_tiktok_clientes('2026-11-01',1,100) v");assert.equal(live.items.find(x=>x.id===row.id).estado_aprobacion,'APROBADO');assert.equal(await value('select count(*)::int v from tb_compensacion_captacion_revision where id_cliente=$1',[row.id]),1);}
  await c.query('savepoint changed');await c.query('update tb_operacion_proceso set monto_deposito_cliente=monto_deposito_cliente+1 where id=$1',[row.id_operacion]);j=await get();assert.equal(j.estado_aprobacion,'REQUIERE_REVISION');assert.equal(await gate(),false);await c.query('rollback to savepoint changed');
  await c.query('savepoint reverse');await c.query("update tb_operacion_proceso set nombre_estado='Pendiente',fecha_pagado=null where id=$1",[row.id_operacion]);j=await get();assert.equal(j.puede_resolver,false);assert.equal(await gate(),false);await c.query('rollback to savepoint reverse');
  const period=await value("select id v from tb_compensacion_periodo where periodo=date_trunc('month',$1::timestamptz at time zone 'America/Lima')::date",[row.fecha_efectiva]);
  if(period){const simulated=await value('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,row.id_colaborador]);const related=simulated.detalles.filter(x=>x.id_operacion===row.id_operacion&&['COMISION_REGISTRO_EFECTIVIZACION','COMISION_TIKTOK_LIVE'].includes(x.concepto_codigo));assert.equal(related.length,1,'One reward for acquisition, no general/LIVE duplication');await c.query('savepoint frozen');await c.query("update tb_compensacion_periodo set estado_periodo='APROBADO',fecha_aprobacion=now() where id=$1",[period]);assert.match((await get()).bloqueo_revision,/consolidado/);await c.query('rollback to savepoint frozen');}
  tests.push(row.canal+': pending excluded; ATC denied; stale/missing reason denied; reject/approve audited; cross-view same decision; mutation/reversal excluded; motor no duplicate');
 }
 await c.query('rollback');open=false;
 if(process.argv.includes('--apply')){await c.query('begin');open=true;await c.query(sql);await c.query('commit');open=false;}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({tests,fixturesRolledBack:true,applied:process.argv.includes('--apply'),sqlHash:hash(sql)},null,2));console.log(JSON.stringify({passed:tests.length,applied:process.argv.includes('--apply'),dir}));
}finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}})().catch(e=>{console.error(e.message,e.where||'');process.exitCode=1;});
