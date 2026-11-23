// PostgreSQL real de DESARROLLO. Fixtures privados de una transaccion: nunca COMMIT.
'use strict';
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const os=require('node:os');
const {connection,artifactDir}=require('../../refactorizacion_compensaciones/scripts/db-development.cjs');
const pgModule=process.env.ATC_PG_MODULE||path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const results=[];
const c=connection(pgModule);
const q=(sql,args=[])=>c.query(sql,args);
const v=async(sql,args=[])=> (await q(sql,args)).rows[0]?.v;
let actor,active,seq=0;
const base=-8700000000000-Math.floor(Math.random()*100000000);
const id=()=>String(base-(++seq));
let started=false,rollback=false;
async function fixture(service,options={}) {
 const client=id(),op=id();
 const doc=String(80000000+Math.floor(Math.random()*9999999));
 const date=options.expired?'2026-10-20T15:00:00Z':'2026-11-01T05:00:00Z';
 const paid=new Date(new Date(date).getTime()+(options.hours??1)*3600000).toISOString();
 await q(`insert into tb_cliente(id,numero_documento,nombre,id_estado,id_usuario,fecha_registro,tipo_documento)
 overriding system value values($1,$2,'SYNTHETIC ATC ROLLBACK',$3,$4,$5,1)`,[client,doc,active,actor.usuario,date]);
 await q(`insert into tb_operacion_proceso(id,id_cliente,dni_cliente,tipo_servicio,nombre_estado,fecha_registro,fecha_pagado,
 monto_deposito_cliente,codigo_operacion_deposito_cliente,id_usuario)
 overriding system value values($1,$2,$3,$4,$5,$6,$7,1000,'ATC-ROLLBACK',$8)`,
 [op,client,doc,service,options.pending?'PENDIENTE':'PAGADO',date,options.pending?null:paid,actor.usuario]);
 return {client,op,doc,date,paid,service};
}
async function verify(f,expected,hasCommission,helperPaid=hasCommission) {
 const helper=await v('select f_private_compensacion_cliente_nuevo_operacion_estado($1) v',[f.final||f.op]);
 assert.equal(helper.pagada,helperPaid,`helper ${f.service}`);
 let listed;
 await q('set local role authenticated');
 try { listed=await v(`select f_get_compensacion_clientes_nuevos($1::date,1,20,null,$2) v`,[f.date.slice(0,7)+'-01',f.doc]); }
 finally {await q('reset role');}
 assert.equal(listed.items.length,1,'fixture visible en lista ATC');
 const row=listed.items[0];
 assert.equal(row.estado,expected,'estado de seguimiento');
 const period=await v('select id v from tb_compensacion_periodo where periodo=$1::date',[f.paid.slice(0,7)+'-01']);
 assert.ok(period,'periodo configurado para motor');
 const motor=await v('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,actor.colaborador]);
 assert.ok(Array.isArray(motor.detalles),'motor instalado devuelve detalles');
 const detail=motor.detalles.filter(x=>x.clave_origen===`CAPTACION:${f.client}:${actor.colaborador}`);
 assert.equal(detail.length,hasCommission?1:0,'una unica captacion motor');
 if(hasCommission){assert.ok(Number(row.ganancia)>0,'tarifa configurada positiva'); assert.equal(Number(detail[0].importe),Number(row.ganancia),'tarifa motor/lista');}
 return {helper:helper.estado,lista:row.estado,importe:hasCommission?Number(row.ganancia):null};
}
async function test(name,fn) {
 await q('savepoint atc_case');
 try { const data=await fn(); results.push({name,ok:true,...data});console.log(`PASS ${name}`); }
 catch(e){results.push({name,ok:false,code:e.code||'ASSERT',error:e.code?'SQL failure (see code)':e.message});console.log(`FAIL ${name} [${e.code||'ASSERT'}]`);}
 finally{await q('rollback to savepoint atc_case');await q('release savepoint atc_case');}
}
(async()=>{
 await c.connect();
 // Target guard fails closed before any mutation, even if helper configuration drifts.
 const env=fs.readFileSync(path.resolve(__dirname,'../../.env.example'),'utf8');
 assert.match(env,/DATABASE_ENVIRONMENT\s*=\s*development/);
 assert.ok(env.includes('ouehhtlrcvcixurgonrb'),'proyecto desarrollo autorizado');
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'),'endpoint efectivo de desarrollo');
 await q('begin');started=true;
 await q("set local lock_timeout='2s'; set local statement_timeout='45s'; set local idle_in_transaction_session_timeout='120s'");
 actor=(await q(`select c.id colaborador,u.id usuario,u.auth_user_id from tb_compensacion_colaborador c
 join tb_usuario u on u.id=c.id_usuario join tb_estado e on e.id=c.id_estado
 where u.id_rol=4 and u.auth_user_id is not null and upper(e.nombre)='ACTIVO'
 and exists(select 1 from tb_compensacion_asignacion a where a.id_colaborador=c.id and a.fecha_fin is null)
 order by (u.username='atc_ivonne') desc,c.id limit 1`)).rows[0];
 assert.ok(actor,'actor ATC configurado');
 active=await v("select id v from tb_estado where upper(nombre)='ACTIVO' order by id limit 1");
 await q("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor.auth_user_id,JSON.stringify({sub:actor.auth_user_id,role:'authenticated'})]);
 const payrollBefore=await v('select count(*) v from tb_compensacion_liquidacion');
 for(const service of ['POS','LINK_WEB','EFECTIVIZACION']) await test(`${service}: pendiente, pagado y reversa`,async()=>{
  const f=await fixture(service,{pending:true}); await verify(f,'OPERACION_PENDIENTE',false);
  await q("update tb_operacion_proceso set nombre_estado='PAGADO',fecha_pagado=$2 where id=$1",[f.op,f.paid]);
  const paid=await verify(f,'BONO_HABILITADO',true);
  await q("update tb_operacion_proceso set nombre_estado='ANULADO' where id=$1",[f.op]);
  await verify(f,'OPERACION_PENDIENTE',false);
  return paid;
 });
 await test('segunda operacion pagada no duplica captacion',async()=>{
  const f=await fixture('POS');await verify(f,'BONO_HABILITADO',true);
  await q(`insert into tb_operacion_proceso(id,id_cliente,dni_cliente,tipo_servicio,nombre_estado,fecha_pagado,fecha_registro,monto_deposito_cliente)
  overriding system value values($1,$2,$3,'LINK_WEB','PAGADO',$4,$4,2000)`,[id(),f.client,f.doc,f.paid]);
  return verify(f,'BONO_HABILITADO',true);
 });
 await test('168 horas inclusivas aun consultando despues del vencimiento',async()=>verify(await fixture('POS',{expired:true,hours:168}),'BONO_HABILITADO',true));
 await test('168 horas mas un segundo no habilita',async()=>{
  const f=await fixture('POS',{expired:true,hours:168+1/3600});return verify(f,'BLOQUEADO',false,true);
 });
 await test('vencido sin pago elegible',async()=>verify(await fixture('EFECTIVIZACION',{expired:true,pending:true}),'BLOQUEADO',false));
 await test('PAGADO sin fecha exige revision y no da comision',async()=>{
  const f=await fixture('POS');await q('update tb_operacion_proceso set fecha_pagado=null where id=$1',[f.op]);
  return verify(f,'EN_REVISION',false);
 });
 await test('Pago Deuda: retorno excluido, banco final exige comision completa, reversa cobro',async()=>{
  const f=await fixture('PAGO_DEUDA');
  await q("update tb_operacion_proceso set tipo_flujo_pago_deuda='CLIENTE' where id=$1",[f.op]);
  const retorno=id(),bank=id();
  for(const [op,flow] of [[retorno,'RETORNO'],[bank,'BANCO']]) await q(`insert into tb_operacion_proceso(id,id_cliente,dni_cliente,tipo_servicio,tipo_flujo_pago_deuda,
  id_operacion_padre,nombre_estado,fecha_registro,fecha_pagado,resultado_comision_servicio,monto_deposito_cliente)
  overriding system value values($1,$2,$3,'PAGO_DEUDA',$4,$5,'PAGADO',$6,$7,15,1000)`,[op,f.client,f.doc,flow,f.op,f.date,f.paid]);
  f.final=bank;
  assert.equal((await v('select f_private_compensacion_cliente_nuevo_operacion_estado($1) v',[retorno])).es_final,false);
  await verify(f,'OPERACION_PENDIENTE',false);
  // FK-referenced catalog values only; no existing caja movement is changed.
  const box=(await q(`select id_caja id,id_empresa,id_empresa_cuenta_bancaria,id_banco,nombre_empresa,nombre_banco from tb_operacion_caja order by id limit 1`)).rows[0];
  assert.ok(box,'caja catalogo disponible'); const cash=id();
  await q(`insert into tb_operacion_caja(id,id_caja,id_operacion_proceso,tipo_origen,tipo_movimiento,id_empresa,nombre_empresa,
  id_empresa_cuenta_bancaria,id_banco,nombre_banco,id_estado,monto_ingreso,fecha_registro)
  overriding system value values($1,$2,$3,'PAGO_DEUDA_COMISION','INGRESO',$4,$5,$6,$7,$8,$9,14,$10)`,
  [cash,box.id,f.op,box.id_empresa,box.nombre_empresa,box.id_empresa_cuenta_bancaria,box.id_banco,box.nombre_banco,active,f.paid]);
  await verify(f,'OPERACION_PENDIENTE',false);
  await q('update tb_operacion_caja set monto_ingreso=15 where id=$1',[cash]);
  const result=await verify(f,'BONO_HABILITADO',true);
  await q("update tb_operacion_proceso set nombre_estado='ANULADO' where id=$1",[f.op]);
  await verify(f,'OPERACION_PENDIENTE',false);
  await q("update tb_operacion_proceso set nombre_estado='PAGADO' where id=$1",[f.op]);
  await q("update tb_operacion_caja set fecha_registro=$2::timestamptz+interval '168 hours 1 second' where id=$1",[cash,f.date]);
  await verify(f,'ESPERANDO_OPERACION',false,true); // pago final fuera de plazo aunque el banco ya figuraba pagado
  await q('update tb_operacion_caja set fecha_registro=$2 where id=$1',[cash,f.paid]);
  await q('update tb_operacion_caja set monto_ingreso=0 where id=$1',[cash]);
  await verify(f,'OPERACION_PENDIENTE',false); return result;
 });
 await test('authenticated sin acceso directo al worker ni helper privado',async()=>{
  for(const sql of ['select f_private_compensacion_seguimiento_ciclo(25)','select f_private_compensacion_cliente_nuevo_operacion_estado(0)']) {
   await q('savepoint denied');await q('set local role authenticated');
   await assert.rejects(q(sql),{code:'42501'});await q('rollback to savepoint denied');await q('release savepoint denied');
  }
 });
 assert.equal(await v('select count(*) v from tb_compensacion_liquidacion'),payrollBefore,'sin escritura de nomina');
 const definitions=(await q(`select proname,md5(pg_get_functiondef(oid)) huella from pg_proc
 where oid in ('f_private_compensacion_cliente_nuevo_operacion_estado(bigint)'::regprocedure,
 'f_private_compensacion_liquidacion_simular(bigint,bigint)'::regprocedure,
 'f_get_compensacion_clientes_nuevos(date,integer,integer,bigint,text,text,date,date)'::regprocedure)`)).rows;
 const cron=(await q("select jobid,active from cron.job where jobid=7")).rows;
 await q('rollback');rollback=true;
 assert.equal(await v('select count(*)::int v from tb_cliente where id between $1::bigint and $2::bigint',[String(base-seq),String(base)]),0);
 assert.equal(await v('select count(*)::int v from tb_operacion_proceso where id between $1::bigint and $2::bigint',[String(base-seq),String(base)]),0);
 const dir=artifactDir('atc-postgres-integration');
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({engine:'PostgreSQL desarrollo real',transaction:'ROLLBACK verificado',production:false,payrollWrites:false,listaRole:'authenticated con JWT ATC; motor/helper como propietario',definitions,cron,tests:results,limitations:['Fixtures directos con constraints; no RPC de pago bancario ni UI','No ejecuta worker remoto ni instala 78/79','Secuencias de triggers pueden avanzar aun con rollback']},null,2));
 console.log(`Resultados: ${results.filter(x=>x.ok).length}/${results.length}; rollback verificado. ${path.relative(process.cwd(),dir)}`);
 if(results.some(x=>!x.ok))process.exitCode=1;
})().catch(e=>{console.error(`ABORT [${e.code||'ASSERT'}] ${e.code?'Error SQL; sin datos ni secretos':e.message}`);process.exitCode=1;}).finally(async()=>{if(started&&!rollback)await q('rollback').catch(()=>{});await c.end();});
