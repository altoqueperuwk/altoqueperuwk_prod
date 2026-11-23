import {readFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {resolve} from 'node:path';
import {pathToFileURL} from 'node:url';
import {before,after,test} from 'node:test';
import assert from 'node:assert/strict';
const {PGlite}=await import(pathToFileURL(process.env.PGLITE_MODULE||resolve(tmpdir(),'codex-facturacion-auditoria-test/node_modules/@electric-sql/pglite/dist/index.js')));
const db=new PGlite();
const val=async(sql,args=[]) => (await db.query(sql,args)).rows[0]?.v;
const run=()=>val('select f_private_compensacion_seguimiento_procesar(25) v');
const read=()=>val('select f_private_compensacion_seguimiento_consultar(1,1) v');
const pending=(periodo,col=1)=>val(`select (
 exists(select 1 from tb_compensacion_seguimiento_invalidacion where periodo=$1::date and id_colaborador=$2 and not procesada)
 or exists(select 1 from tb_compensacion_seguimiento_cola where periodo=$1::date and id_colaborador=$2 and revision>revision_procesada)
 ) v`,[periodo,col]);
before(async()=>{
 await db.exec(`create role anon;create role authenticated;create role service_role;
 create table tb_estado(id bigint primary key,nombre text);
 create table tb_usuario(id bigint primary key,id_rol bigint,flag_super_admin boolean,id_estado bigint);
 create table tb_compensacion_colaborador(id bigint primary key,id_usuario bigint,id_estado bigint);
 create table tb_compensacion_asignacion(id bigint,id_colaborador bigint,id_estado bigint,fecha_inicio date,fecha_fin date);
 create table tb_compensacion_periodo(id bigint primary key,periodo date,estado_periodo text);
 create table tb_compensacion_liquidacion(id bigint,id_colaborador bigint,id_periodo bigint,estado_liquidacion text);
 create table tb_cliente(id bigint primary key,numero_documento text,id_usuario bigint,fecha_registro timestamptz);
 create table tb_operacion_proceso(id bigint primary key,id_cliente bigint,id_operacion_padre bigint,dni_cliente text,
 tipo_servicio text,tipo_flujo_pago_deuda text,nombre_estado text,fecha_pagado timestamptz,fecha_registro timestamptz,resultado_comision_servicio numeric);
 create table tb_operacion_proceso_eliminada(id_operacion_proceso bigint);
 create table tb_operacion_caja(id_operacion_proceso bigint,tipo_origen text,tipo_movimiento text,monto_ingreso numeric,fecha_registro timestamptz);
 create table tb_compensacion_evento(id bigint,periodo_imputacion date,fecha_evento timestamptz,datos jsonb);
 create table tb_compensacion_evento_referencia(id_evento bigint);
 create table tb_asistencia_jornada(id_colaborador bigint,fecha date);
 create table tb_compensacion_regla(id bigint);
 create table tb_compensacion_colaborador_importe(id bigint);
 create table tb_compensacion_referido_operacion(id bigint,fecha_registro timestamptz);
 create table test_motor(falla boolean,tarifa numeric);
 insert into test_motor values(false,0.7);
 insert into tb_estado values(1,'ACTIVO');
 insert into tb_usuario values(1,4,false,1),(2,4,false,1),(3,3,false,1);
 insert into tb_compensacion_colaborador values(1,1,1),(2,2,1),(3,3,1);
 insert into tb_compensacion_asignacion values(1,1,1,'2026-01-01',null),(2,2,1,'2026-01-01',null),(3,3,1,'2026-01-01',null);
 insert into tb_compensacion_periodo values(1,'2026-10-01','ABIERTO'),(2,'2026-11-01','ABIERTO');
 insert into tb_cliente values(1,'12345678',1,'2026-10-26 14:00Z');`);
 await db.exec(await readFile('backend/backend_implementacion/57.compensaciones_cliente_nuevo_operacion_final.sql','utf8'));
 // Motor acotado de prueba: usa el helper REAL de pago/ventana, no simula toda la nomina.
 await db.exec(`create function f_private_compensacion_liquidacion_simular(p_periodo bigint,p_col bigint)
 returns jsonb language plpgsql stable as $$ declare r jsonb; begin
 if (select falla from test_motor) then raise exception using errcode='22023',message='Fallo controlado'; end if;
 select jsonb_build_object('detalles',coalesce(jsonb_agg(j),'[]'::jsonb),'bloqueos','[]'::jsonb) into r
 from (select jsonb_build_object('clave_origen','CAPTACION:'||c.id||':'||p_col,'importe',(select tarifa from test_motor)) j
 from tb_cliente c join tb_compensacion_colaborador col on col.id_usuario=c.id_usuario and col.id=p_col
 join tb_compensacion_periodo pe on pe.id=p_periodo and date_trunc('month',c.fecha_registro at time zone 'America/Lima')::date=pe.periodo
 where exists(select 1 from tb_operacion_proceso o cross join lateral(select f_private_compensacion_cliente_nuevo_operacion_estado(o.id) s) x
 where o.id_cliente=c.id and (x.s->>'pagada')::boolean
 and (x.s->>'fecha_pago')::timestamptz between c.fecha_registro and c.fecha_registro+interval '168 hours')) q;
 return r; end $$;`);
 await db.exec(await readFile('backend/backend_implementacion/75.compensaciones_seguimiento_automatico.sql','utf8'));
});
after(()=>db.close());

test('pago inserta outbox sin tocar cola y worker habilita sin pagina abierta; primer pago unico',async()=>{
 await db.exec(`insert into tb_operacion_proceso values(10,1,null,'12345678','POS',null,'PENDIENTE',null,'2026-10-26 15:00Z',null)`);
 assert.equal(await val('select count(*)::int v from tb_compensacion_seguimiento_invalidacion where not procesada'),2);
 assert.equal(await val('select count(*)::int v from tb_compensacion_seguimiento_cola'),0);
 assert.equal(await val('select count(*)::int v from tb_compensacion_seguimiento_invalidacion where id_colaborador=3'),0);
 await run();assert.equal((await read()).detalles.length,0);
 await db.exec(`update tb_operacion_proceso set nombre_estado='PAGADO',fecha_pagado='2026-10-27 15:00Z' where id=10`);
 await run();assert.equal((await read()).detalles[0].importe,0.7);
 await db.exec(`insert into tb_operacion_proceso values(11,1,null,'12345678','POS',null,'PAGADO','2026-10-28 15:00Z','2026-10-28 15:00Z',null)`);
 await run();assert.equal((await read()).detalles.length,1);
 const before=await val('select count(*)::int v from tb_compensacion_seguimiento_historial');
 assert.equal((await run()).procesados,0);
 assert.equal(await val('select count(*)::int v from tb_compensacion_seguimiento_historial'),before);
 assert.equal(await val('select count(*)::int v from tb_compensacion_liquidacion'),0);
});
test('lote conserva eventos y evalua una vez por par; plazo vence sin evento mediante recuperacion',async()=>{
 const before=await val("select revision::int v from tb_compensacion_seguimiento_cola where periodo='2026-10-01' and id_colaborador=1");
 await db.exec('begin;update tb_operacion_proceso set nombre_estado=nombre_estado where id=10;update tb_operacion_proceso set nombre_estado=nombre_estado where id=11;commit;');
 assert.equal(await val("select revision::int v from tb_compensacion_seguimiento_cola where periodo='2026-10-01' and id_colaborador=1"),before);
 assert.equal(await val("select count(*)::int v from tb_compensacion_seguimiento_invalidacion where periodo='2026-10-01' and id_colaborador=1 and not procesada"),2);
 assert.equal((await run()).procesados,2); // Dos colaboradores, una evaluacion por par.
 assert.equal(await val("select revision::int v from tb_compensacion_seguimiento_cola where periodo='2026-10-01' and id_colaborador=1"),before+1);
 const history=await val('select count(*)::int v from tb_compensacion_seguimiento_historial');
 assert.equal((await run()).procesados,0);
 assert.equal(await val('select count(*)::int v from tb_compensacion_seguimiento_historial'),history);
 await db.exec("update tb_compensacion_seguimiento_resultado set fecha_calculo=now()-interval '61 seconds'");
 assert.ok(await val('select f_private_compensacion_seguimiento_recuperar(10) v')>=2);
 await run();
 assert.equal(await val('select count(*)::int v from tb_compensacion_seguimiento_cola where revision>revision_procesada'),0);
 assert.equal(await val('select count(*)::int v from tb_compensacion_seguimiento_invalidacion where not procesada'),0);
});
test('reversa abierta actualiza, cerrada conserva y registra revision sin ajustes monetarios',async()=>{
 await db.exec("update tb_operacion_proceso set nombre_estado='ANULADO' where id in(10,11)");
 await run(); assert.equal((await read()).detalles.length,0);
 await db.exec("update tb_operacion_proceso set nombre_estado='PAGADO' where id=10");await run();
 assert.equal((await read()).detalles.length,1);
 await db.exec("update tb_compensacion_periodo set estado_periodo='CERRADO' where id=1");await run();
 const frozen=await read();
 await db.exec("update tb_operacion_proceso set nombre_estado='ANULADO' where id=10");await run();
 assert.deepEqual(await read(),frozen);
 assert.equal(await val("select requiere_revision v from tb_compensacion_seguimiento_resultado where periodo='2026-10-01' and id_colaborador=1"),true);
 assert.equal(await val('select count(*)::int v from tb_compensacion_liquidacion'),0);
});
test('comision de Pago Deuda invalida mes del alta aunque cobro ocurra otro mes',async()=>{
 await db.exec("insert into tb_cliente values(2,'87654321',1,'2026-10-31 14:00Z');insert into tb_operacion_proceso values(20,2,null,'87654321','PAGO_DEUDA','SOLICITUD','PAGADO','2026-11-01 14:00Z','2026-10-31 15:00Z',12),(21,2,20,'87654321','PAGO_DEUDA','BANCO','PAGADO','2026-11-01 14:00Z','2026-10-31 15:00Z',12)");
 await run();
 await db.exec("insert into tb_operacion_caja values(20,'PAGO_DEUDA_COMISION','INGRESO',12,'2026-11-01 15:00Z')");
 assert.ok(await pending('2026-10-01'));
 assert.ok(await pending('2026-11-01'));
 await run();
});
test('fallo no fabrica cero; backoff conserva trabajo y reintento recupera',async()=>{
 await db.exec("update test_motor set falla=true;insert into tb_asistencia_jornada values(1,'2026-11-01')");
 const r=await run();assert.ok(r.errores>0);
 assert.equal(await val("select error_codigo v from tb_compensacion_seguimiento_cola where periodo='2026-11-01' and id_colaborador=1"),'22023');
 assert.equal(await pending('2026-11-01'),true);
 assert.equal(await val("select count(*)::int v from tb_compensacion_seguimiento_invalidacion where periodo='2026-11-01' and id_colaborador=1 and not procesada"),1);
 assert.equal((await run()).errores,0);
 await db.exec("update test_motor set falla=false;update tb_compensacion_seguimiento_cola set disponible_desde=now()");
 await run();assert.equal(await val("select count(*)::int v from tb_compensacion_seguimiento_cola where error_codigo is not null"),0);
 assert.equal(await pending('2026-11-01'),false);
});
test('cache fresca se usa solo sin eventos pendientes y consultas no escriben',async()=>{
 await db.exec("update test_motor set tarifa=0.8");
 const before=await val('select count(*)::int v from tb_compensacion_seguimiento_historial');
 await val('select f_private_compensacion_seguimiento_consultar(2,1) v');
 assert.equal(await val('select count(*)::int v from tb_compensacion_seguimiento_historial'),before);
});
test('tablas/helper privados; solo servicio puede ejecutar ciclo; invalidos fallan',async()=>{
 assert.equal(await val("select has_function_privilege('authenticated','f_private_compensacion_seguimiento_ciclo(integer)','EXECUTE') v"),false);
 assert.equal(await val("select has_function_privilege('service_role','f_private_compensacion_seguimiento_ciclo(integer)','EXECUTE') v"),true);
 assert.equal(await val("select has_table_privilege('authenticated','tb_compensacion_seguimiento_resultado','SELECT') v"),false);
 assert.equal(await val("select has_table_privilege('authenticated','tb_compensacion_seguimiento_invalidacion','SELECT') v"),false);
 assert.equal(await val("select has_function_privilege('authenticated','f_private_compensacion_seguimiento_consultar(bigint,bigint)','EXECUTE') v"),false);
 await assert.rejects(val('select f_private_compensacion_seguimiento_ciclo(0) v'),/Limite/);
});

// Casos aislados: no dependen de dejar cambios para la prueba siguiente.
const rollbackCase=async(fn)=>{
 await db.exec('begin');
 try { await fn(); } finally { await db.exec('rollback'); }
};

test('regresion: un evento posterior al consumo en la misma transaccion vuelve a quedar pendiente',async()=>rollbackCase(async()=>{
 await db.exec(`insert into tb_cliente values(30,'30303030',1,'2026-11-01 14:00Z');
 insert into tb_operacion_proceso values(30,30,null,'30303030','POS',null,'PAGADO','2026-11-01 15:00Z','2026-11-01 15:00Z',null)`);
 await run();
 assert.equal((await val('select f_private_compensacion_seguimiento_consultar(2,1) v')).detalles.length,1);
 await db.exec("update tb_operacion_proceso set nombre_estado='ANULADO' where id=30");
 const workPending=await pending('2026-11-01');
 assert.equal(await val("select revision=revision_procesada v from tb_compensacion_seguimiento_cola where periodo='2026-11-01' and id_colaborador=1"),true);
 const cached=await val('select f_private_compensacion_seguimiento_consultar(2,1) v');
 const actual=await val('select f_private_compensacion_liquidacion_simular(2,1) v');
 assert.deepEqual({pending:workPending,cached:cached.detalles.length,actual:actual.detalles.length},
  {pending:true,cached:0,actual:0});
 await run();
 assert.equal(await pending('2026-11-01'),false);
 assert.equal((await val('select f_private_compensacion_seguimiento_consultar(2,1) v')).detalles.length,0);
}));

test('regresion: cierre seguido de anulacion en una transaccion conserva snapshot y marca revision',async()=>{
 // Snapshot previo comprometido: separa este defecto del consumo intratransaccion anterior.
 await db.exec(`insert into tb_cliente values(31,'31313131',1,'2026-11-01 14:00Z');
 insert into tb_operacion_proceso values(31,31,null,'31313131','POS',null,'PAGADO','2026-11-01 15:00Z','2026-11-01 15:00Z',null)`);
 await run();
 await rollbackCase(async()=>{
 const frozen=await val('select f_private_compensacion_seguimiento_consultar(2,1) v');
 await db.exec(`update tb_compensacion_periodo set estado_periodo='CERRADO' where id=2;
 update tb_operacion_proceso set nombre_estado='ANULADO' where id=31`);
 assert.deepEqual(await val("select array_agg(distinct motivo order by motivo) v from tb_compensacion_seguimiento_invalidacion where periodo='2026-11-01' and id_colaborador=1 and not procesada"),['tb_compensacion_periodo','tb_operacion_proceso']);
 await run();
 assert.deepEqual(await val('select f_private_compensacion_seguimiento_consultar(2,1) v'),frozen);
 assert.equal(await val("select requiere_revision v from tb_compensacion_seguimiento_resultado where periodo='2026-11-01' and id_colaborador=1"),true);
 });
});

test('regresion: intercalado de cierre durante motor no publica resultado posterior como congelado',async()=>rollbackCase(async()=>{
 const frozen=await val('select f_private_compensacion_seguimiento_consultar(2,1) v');
 await db.exec(`insert into tb_cliente values(32,'32323232',1,'2026-11-01 14:00Z');
 insert into tb_operacion_proceso values(32,32,null,'32323232','POS',null,'PAGADO','2026-11-01 15:00Z','2026-11-01 15:00Z',null);
 alter function f_private_compensacion_liquidacion_simular(bigint,bigint) rename to test_motor_original;
 create function f_private_compensacion_liquidacion_simular(p_periodo bigint,p_col bigint)
 returns jsonb language plpgsql volatile as $$ declare datos jsonb; begin
 datos:=test_motor_original(p_periodo,p_col);
 if p_periodo=2 and p_col=1 then
  -- Intercalado CONTROLADO, no dos conexiones: el cierre genera nuevos IDs
  -- despues de capturar ids y leer pe, antes de publicar resultado/ack.
  update tb_compensacion_periodo set estado_periodo='CERRADO' where id=2;
 end if;
 return datos; end $$;`);
 const captured=(await db.query("select id from tb_compensacion_seguimiento_invalidacion where periodo='2026-11-01' and id_colaborador=1 and not procesada order by id")).rows.map(r=>r.id);
 assert.ok(captured.length>0);
 await run();
 assert.equal(await val("select count(*)::int v from tb_compensacion_seguimiento_invalidacion where id=any($1::bigint[]) and not procesada",[captured]),0);
 const late=(await db.query("select id,motivo from tb_compensacion_seguimiento_invalidacion where periodo='2026-11-01' and id_colaborador=1 and not procesada")).rows;
 assert.equal(late.length,1);
 assert.equal(late[0].motivo,'tb_compensacion_periodo');
 assert.equal(captured.includes(late[0].id),false);
 assert.equal(await pending('2026-11-01'),true);
 assert.equal(await val("select congelado v from tb_compensacion_seguimiento_resultado where periodo='2026-11-01' and id_colaborador=1"),true);
 assert.deepEqual(await val('select f_private_compensacion_seguimiento_consultar(2,1) v'),frozen);
}));

test('cache cerrada no vuelve al motor aunque caduque o exista trabajo pendiente',async()=>rollbackCase(async()=>{
 const frozen=await read();
 await db.exec(`update tb_compensacion_seguimiento_resultado set fecha_calculo=now()-interval '1 day' where periodo='2026-10-01';
 update test_motor set falla=true;
 insert into tb_asistencia_jornada values(1,'2026-10-15')`);
 assert.deepEqual(await read(),frozen);
 assert.equal(await pending('2026-10-01'),true);
}));

test('recuperacion sin UI persiste un nuevo calculo al vencer cache sin eventos fuente',async()=>rollbackCase(async()=>{
 const old=await val("select resultado v from tb_compensacion_seguimiento_resultado where periodo='2026-11-01' and id_colaborador=1");
 assert.ok(old.detalles.length>0);
 await db.exec(`update test_motor set tarifa=9;
 update tb_compensacion_seguimiento_resultado set fecha_calculo=now()-interval '61 seconds'
 where periodo='2026-11-01' and id_colaborador=1`);
 assert.equal(await val("select revision=revision_procesada v from tb_compensacion_seguimiento_cola where periodo='2026-11-01' and id_colaborador=1"),true);
 const result=await val('select f_private_compensacion_seguimiento_ciclo(1) v');
 assert.equal(result.procesados,1);
 const persisted=await val("select resultado v from tb_compensacion_seguimiento_resultado where periodo='2026-11-01' and id_colaborador=1");
 assert.ok(persisted.detalles.every(d=>d.importe===9));
 assert.notDeepEqual(persisted,old);
 // Se inspecciona la tabla: un fallback de consulta no puede hacer pasar esta prueba.
}));

test('service_role ejecuta el ciclo real sin UI; authenticated y anon reciben denegacion',async()=>rollbackCase(async()=>{
 await db.exec('set local role service_role');
 try {
  const result=await val('select f_private_compensacion_seguimiento_ciclo(25) v');
  assert.equal(typeof result.procesados,'number');
  assert.equal(result.errores,0);
 } finally { await db.exec('reset role'); }
 // Cada error se revierte a un savepoint: no deja abortada la transaccion de prueba.
 for (const role of ['authenticated','anon']) {
  await db.exec('savepoint denied');
  await db.exec(`set local role ${role}`);
  await assert.rejects(val('select f_private_compensacion_seguimiento_ciclo(25) v'),{code:'42501'});
  await db.exec('rollback to savepoint denied');
 }
}));

test('referencia usa periodo del evento aunque la tabla fuente tenga columna datos',async()=>{
 await db.exec("insert into tb_compensacion_evento values(900,'2026-10-01',now(),'{}'); insert into tb_compensacion_evento_referencia values(900)");
 assert.equal(await pending('2026-10-01'),true);
});
