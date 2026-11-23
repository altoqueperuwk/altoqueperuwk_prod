'use strict';
// Real PostgreSQL 17, two independent sockets. Isolated LOCAL SQL model, not whole payroll motor.
const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {execFileSync}=require('node:child_process');
const assert=require('node:assert/strict');
const {artifactDir,root}=require('../../refactorizacion_compensaciones/scripts/db-development.cjs');
const pgPath=process.env.ATC_PG_MODULE||path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const {Client}=require(pgPath);
const bin='C:/Program Files/PostgreSQL/17/bin';
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'codex-atc-pg17-'));
const data=path.join(tmp,'data');
const args={host:'127.0.0.1',port:55439,user:'postgres',database:'postgres',connectionTimeoutMillis:3000,statement_timeout:5000};
let a,b,started=false; const tests=[];
const val=async(c,s,p=[])=> (await c.query(s,p)).rows[0]?.v;
const source=n=>fs.readFileSync(path.join(root,'backend/backend_implementacion',n),'utf8');
const run=c=>val(c,'select f_private_compensacion_seguimiento_procesar(25) v');
async function check(name,fn){try{await fn();tests.push({name,ok:true});console.log('PASS '+name);}catch(e){tests.push({name,ok:false,code:e.code||'ASSERT',error:e.code?'SQL failure':e.message});console.log('FAIL '+name+' ['+(e.code||'ASSERT')+']');}finally{await a.query('rollback');await b.query('rollback');}}
(async()=>{
 // Never stop/reconfigure a pre-existing service or accept another listener on this port.
 const probe=new Client(args);let occupied=false;try{await probe.connect();occupied=true;}catch(e){if(e.code!=='ECONNREFUSED')throw new Error('Port 55439 unavailable/occupied');}finally{await probe.end().catch(()=>{});}assert.equal(occupied,false,'port must be unused');
 execFileSync(path.join(bin,'initdb.exe'),['-D',data,'-U','postgres','-A','trust','--encoding=UTF8','--locale=C'],{windowsHide:true,stdio:'pipe',timeout:30000});
 fs.appendFileSync(path.join(data,'postgresql.conf'),"\nlisten_addresses='127.0.0.1'\nport=55439\nmax_connections=8\n");
 fs.writeFileSync(path.join(data,'pg_hba.conf'),'host all all 127.0.0.1/32 trust\n');
 started=true;
 execFileSync(path.join(bin,'pg_ctl.exe'),['-D',data,'-l',path.join(tmp,'server.log'),'-w','-t','20','start'],{windowsHide:true,stdio:'ignore',timeout:25000});
 a=new Client(args);b=new Client(args);await a.connect();await b.connect();
 assert.notEqual(await val(a,'select pg_backend_pid() v'),await val(b,'select pg_backend_pid() v'));
 // Reuse only table declarations + limited test motor from worker fixtures. No PGlite imported/run.
 const fixture=fs.readFileSync(path.join(__dirname,'75.seguimiento-automatico.test.mjs'),'utf8');
 const setup=fixture.match(/await db\.exec\(`(create role anon;[\s\S]*?)`\);/);
 const motor=fixture.match(/await db\.exec\(`(create function f_private_compensacion_liquidacion_simular[\s\S]*?)`\);/);
 assert.ok(setup&&motor,'fixture extraction contract');
 await a.query(setup[1]); await a.query(source('57.compensaciones_cliente_nuevo_operacion_final.sql'));
 await a.query(motor[1]);await a.query(source('75.compensaciones_seguimiento_automatico.sql'));
 // Local disposable seed only. NEVER uses connection()/remote config.
 await a.query("insert into tb_operacion_proceso values(10,1,null,'12345678','POS',null,'PAGADO','2026-10-27 15:00Z','2026-10-27 15:00Z',null)");
 assert.equal((await run(a)).errores,0);
 await check('writer no espera al consumidor que retiene locks de cola',async()=>{
  await a.query('begin');await a.query("update tb_operacion_proceso set nombre_estado='PAGADO' where id=10");await run(a);
  await b.query("begin;set local lock_timeout='500ms'");
  // A does not retain a source tuple lock for the test producer: another source row invalidates same pair.
  await b.query("insert into tb_asistencia_jornada values(1,'2026-10-15')");
  assert.ok(await val(b,"select exists(select 1 from tb_compensacion_seguimiento_invalidacion where not procesada and motivo='tb_asistencia_jornada') v"));
 });
 await check('dos consumidores: advisory lock evita doble consumo del mismo par',async()=>{
  await a.query("update tb_operacion_proceso set nombre_estado='PAGADO' where id=10");
  await a.query('begin');const first=await run(a);assert.equal(first.procesados,2);
  await b.query("begin;set local lock_timeout='500ms'");const second=await run(b);
  assert.equal(second.procesados,0);assert.equal(second.errores,0);
 });
 await check('commit tardio de evento con id menor no se pierde por watermark',async()=>{
  await b.query('begin');const late=await val(b,"insert into tb_compensacion_seguimiento_invalidacion(periodo,id_colaborador,motivo) values('2026-10-01',1,'LATE_COMMIT') returning id v");
  await a.query('begin');await a.query("insert into tb_compensacion_seguimiento_invalidacion(periodo,id_colaborador,motivo) values('2026-10-01',1,'VISIBLE_NEWER')");
  assert.equal((await run(a)).errores,0);await a.query('commit');
  await b.query('commit'); // ONLY disposable local model: makes two-session visibility test possible.
  assert.equal(await val(a,'select procesada v from tb_compensacion_seguimiento_invalidacion where id=$1',[late]),false);
  await a.query('begin');assert.equal((await run(a)).errores,0);
  assert.equal(await val(a,'select procesada v from tb_compensacion_seguimiento_invalidacion where id=$1',[late]),true);
 });
 await check('cierre independiente espera lock de periodo retenido por worker',async()=>{
  await a.query("insert into tb_compensacion_seguimiento_invalidacion(periodo,id_colaborador,motivo) values('2026-10-01',1,'SOURCE')");
  await a.query('begin');await run(a);
  await b.query("begin;set local lock_timeout='400ms'");
  await assert.rejects(b.query("update tb_compensacion_periodo set estado_periodo='CERRADO' where id=1"),{code:'55P03'});
  await b.query('rollback');await a.query('rollback');
  await b.query('begin');await b.query("update tb_compensacion_periodo set estado_periodo='CERRADO' where id=1");
 });
 const dir=artifactDir('atc-postgres-concurrency');fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({engine:'PostgreSQL 17 local',independentConnections:2,remoteUsed:false,model:'SQL75+helper57 reales; motor limitado de fixtures (NO wholemotor)',tests},null,2));
 console.log(`Resultados: ${tests.filter(t=>t.ok).length}/${tests.length}; ${path.relative(root,dir)}`);if(tests.some(t=>!t.ok))process.exitCode=1;
})().catch(e=>{console.error('ABORT '+(e.code||e.name)+' '+(e.code?'SQL failure':e.message));process.exitCode=1;}).finally(async()=>{
 for(const c of [a,b])if(c)await c.end().catch(()=>{});
 if(started){execFileSync(path.join(bin,'pg_ctl.exe'),['-D',data,'-w','-t','15','stop','-m','fast'],{windowsHide:true,stdio:'ignore',timeout:20000});console.log('Cluster temporal detenido; archivos diagnosticos: '+tmp);}
});
