// PostgreSQL embebido: sin red, credenciales ni escrituras fuera de memoria.
import {readFile} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {resolve,dirname} from 'node:path';
import {pathToFileURL,fileURLToPath} from 'node:url';
import {before,after,test} from 'node:test';
import assert from 'node:assert/strict';
const runtime=process.env.PGLITE_MODULE||resolve(tmpdir(),'codex-facturacion-auditoria-test/node_modules/@electric-sql/pglite/dist/index.js');
const {PGlite}=await import(pathToFileURL(runtime));
const db=new PGlite();
const root=resolve(dirname(fileURLToPath(import.meta.url)),'../backend_implementacion');
const source=n=>readFile(resolve(root,n),'utf8');
const files=['02.core_clientes_servicios_empresas_reglas.sql','03.operacion_proceso_y_excel.sql','17.compensaciones_personal_configuracion.sql','18.compensaciones_asistencia_evidencias.sql','19.compensaciones_liquidaciones_cierres_reportes.sql'];
const val=async(sql,args=[]) => (await db.query(sql,args)).rows[0]?.v;
const actor=id=>db.query("select set_config('test.actor',$1,false)",[String(id)]);
const save=(doc,type=1)=>val('select f_post_compensacion_cliente_nuevo($1,\'Cliente prueba\',$2) v',[doc,type]);
const edit=(id,doc,type=1)=>val('select f_patch_compensacion_cliente_nuevo($1,$2,\'Cliente editado\',$3) v',[id,doc,type]);
const list=()=>val("select f_get_compensacion_clientes_nuevos('2026-10-01') v");
const state=id=>val('select f_private_compensacion_cliente_nuevo_operacion_estado($1) v',[id]);
const op=async(id,client,paid,service='POS',parent=null,flow=null)=>db.query(`insert into tb_operacion_proceso(id,id_cliente,dni_cliente,tipo_servicio,nombre_estado,fecha_registro,fecha_pagado,fecha_deposito_cliente,id_operacion_padre,tipo_flujo_pago_deuda,monto_deposito_cliente) overriding system value values($1,$2,'', $4,'PAGADO','2026-10-01 14:00Z',$3,'2026-10-01 14:00Z',$5,$6,100)`,[id,client,paid,service,parent,flow]);
before(async()=>{
 await db.exec('create role anon; create role authenticated; create schema auth; create schema storage;');
 const all=(await Promise.all(files.map(source))).join('\n');
 for(const table of ['tb_cliente','tb_operacion_proceso','tb_compensacion_colaborador','tb_compensacion_asignacion','tb_compensacion_cargo','tb_compensacion_concepto','tb_compensacion_regla','tb_compensacion_evento','tb_compensacion_evento_tipo','tb_compensacion_evento_referencia','tb_compensacion_periodo']){
  const match=all.match(new RegExp(`CREATE TABLE IF NOT EXISTS public\\.${table} \\(([\\s\\S]*?)\\n\\);`));
  assert.ok(match,table);
  const columns=match[1].split(/\s+CONSTRAINT /)[0].trim().replace(/,\s*$/,'').replaceAll(' NOT NULL','');
  await db.exec(`create table ${table} (${columns}, primary key(id))`);
 }
 await db.exec(`
 create unique index on tb_cliente(tipo_documento,numero_documento);
 create table tb_cliente_his as table tb_cliente with no data;
 create function test_snapshot() returns trigger language plpgsql as $$ begin insert into tb_cliente_his select new.*; return new; end $$;
 create trigger snapshot after insert or update on tb_cliente for each row execute function test_snapshot();
 create table tb_usuario(id bigint primary key,id_estado bigint,id_rol bigint,id_sucursal bigint,auth_user_id uuid,flag_super_admin boolean default false);
 create table tb_estado(id bigint primary key,nombre text);
 create table tb_comunidad(id bigint,id_estado bigint);
 create table tb_permiso_usuario(id_usuario bigint,id_permiso_menu bigint,id_estado bigint);
 create table tb_permiso_menu(id bigint,ruta text,id_estado bigint);
 create table tb_operacion_proceso_eliminada(id_operacion_proceso bigint);
 create table tb_operacion_caja(id_operacion_proceso bigint,tipo_origen text,tipo_movimiento text,monto_ingreso numeric,fecha_registro timestamptz);
 create table storage.objects(bucket_id text,name text,metadata jsonb);
 create function auth.uid() returns uuid language sql stable as $$ select ('00000000-0000-0000-0000-'||lpad(current_setting('test.actor'),12,'0'))::uuid $$;
 create function f_private_compensacion_contexto(text,text) returns jsonb language sql stable as $$ select jsonb_build_object('id_usuario',current_setting('test.actor')::bigint,'id_colaborador',current_setting('test.actor')::bigint,'alcance','PROPIO') $$;
 create function f_private_compensacion_evento_validar_alcance(bigint,text,boolean) returns jsonb language sql as $$ select '{}'::jsonb $$;
 create function f_private_compensacion_tiktok_storage(text,text) returns boolean language sql as $$ select $2 like current_setting('test.actor')||'/%' $$;
 create function f_private_compensacion_reglas_fecha(bigint,date) returns setof tb_compensacion_regla language sql as $$ select * from tb_compensacion_regla $$;
 create function f_private_compensacion_reglas_colaborador_fecha(bigint,date,bigint) returns setof tb_compensacion_regla language sql as $$ select * from tb_compensacion_regla $$;
 insert into tb_estado values(1,'ACTIVO');
 insert into tb_usuario(id,id_estado,id_rol,id_sucursal,auth_user_id) select u,1,case when u=3 then 3 when u=9 then 1 else 4 end,1,('00000000-0000-0000-0000-'||lpad(u::text,12,'0'))::uuid from unnest(array[1,2,3,9]) u;
 insert into tb_compensacion_colaborador(id,id_usuario,id_estado) overriding system value select id,id,1 from tb_usuario;
 insert into tb_compensacion_cargo(id,codigo,id_estado) overriding system value values(1,'ATENCION_CLIENTE',1),(3,'JEFE_TIENDA',1);
 insert into tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_plan,id_estado,fecha_inicio) overriding system value select id,id,case when id=3 then 3 else 1 end,1,1,1,'2020-01-01' from tb_usuario;
 insert into tb_permiso_menu values(1,'/compensaciones/atenciones',1);
 insert into tb_permiso_usuario select id,1,1 from tb_usuario;
 insert into tb_compensacion_concepto(id,codigo,nombre,categoria,naturaleza) overriding system value values(1,'COMISION_REGISTRO_EFECTIVIZACION','General','COMISION','INGRESO'),(2,'COMISION_TIKTOK_LIVE','Live','COMISION','INGRESO');
 insert into tb_compensacion_evento_tipo(id,codigo,id_concepto,id_estado) overriding system value values(1,'TIKTOK_LIVE',2,1);
 insert into tb_compensacion_regla(id,id_concepto,id_cargo,tipo_calculo,monto,id_estado,configuracion) overriding system value values(1,1,1,'POR_UNIDAD',0.70,1,'{"fuente_operacion":"CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS"}'),(2,2,1,'POR_UNIDAD',0.70,1,'{}'),(3,2,3,'POR_UNIDAD',0.30,1,'{}');
 insert into tb_compensacion_periodo(id,fecha_inicio,fecha_fin,zona_horaria) overriding system value values(1,'2026-10-01','2026-10-31','America/Lima');
 `);
 // Contexto real de Atenciones; solo auth.uid usa identidad de prueba.
 const ctx=(await source('44.compensaciones_atenciones.sql')).match(/CREATE OR REPLACE FUNCTION public\.f_private_compensacion_atencion_contexto\([\s\S]*?\$\$;/);
 await db.exec(ctx[0]);
 for(const f of ['57.compensaciones_cliente_nuevo_operacion_final.sql','55.compensaciones_clientes_nuevos_atc.sql','56.compensaciones_cliente_nuevo_edicion.sql','58.compensaciones_tiktok_clientes_seguimiento.sql']) await db.exec(await source(f));
 await actor(1);
});
after(()=>db.close());
test('historia tipo/doc: snapshots de cambios y bajas; operaciones sin maestro; reintento',async()=>{
 const c=await save('12345678'); await edit(c.id,'22345678');
 assert.equal((await val("select f_get_compensacion_cliente_nuevo_validar('12345678') v")).existe,true);
 await assert.rejects(save('12345678'),/ya existe/);
 await db.query('delete from tb_cliente where id=$1',[c.id]);
 await assert.rejects(save('22345678'),/ya existe/);
 await db.exec("insert into tb_cliente_his(id,tipo_documento,numero_documento) values(900,2,'333333333');");
 await assert.rejects(save('333333333',2),/ya existe/);
 await op(1000,null,'2026-10-02Z'); await db.exec("update tb_operacion_proceso set dni_cliente='DNI 44556677' where id=1000");
 await assert.rejects(save('44556677'),/ya existe/);
 const fresh=await save('55556666'); await assert.rejects(save('55556666'),/ya existe/);
 assert.ok(fresh.id); await assert.rejects(save('55556666',2),/invalido/);
});
test('edicion: propietario, plazo, vinculo por ID/documento, identidad incompleta y permiso',async()=>{
 const c=await save('66667777'); await actor(2); await assert.rejects(edit(c.id,'66667778'),/propios/); await actor(1);
 await db.query("update tb_cliente set fecha_registro=now()-interval '168 hours 1 second' where id=$1",[c.id]);
 await assert.rejects(edit(c.id,'66667778'),/vencido/);
 await db.query('update tb_cliente set fecha_registro=now() where id=$1',[c.id]);
 await op(1001,c.id,null); await assert.rejects(edit(c.id,'66667778'),/vinculada/);
 const b=await save('66667779'); await op(1002,null,null); await db.exec("update tb_operacion_proceso set dni_cliente='66667779' where id=1002");
 await assert.rejects(edit(b.id,'66667780'),/vinculada/);
 await actor(9); await assert.rejects(save('66667781'),/exclusivo/); await actor(1);
 await db.exec('update tb_permiso_usuario set id_estado=9 where id_usuario=1'); await assert.rejects(save('66667782'),/Sin acceso/);
 await db.exec('update tb_permiso_usuario set id_estado=1 where id_usuario=1');
 await db.exec('update tb_compensacion_colaborador set id_estado=9 where id_usuario=1'); await assert.rejects(save('66667783'),/activo/);
 await db.exec('update tb_compensacion_colaborador set id_estado=1 where id_usuario=1');
});
test('paidAt real: 168h inclusive, +1 segundo fuera, primera entre dos pagos, sin fallback',async()=>{
 const c=await save('77778888'); await db.query("update tb_cliente set fecha_registro='2026-10-01 14:00Z' where id=$1",[c.id]);
 await op(1003,c.id,'2026-10-08 14:00:01Z'); assert.equal((await list()).items.find(x=>x.id===c.id).estado,'BLOQUEADO');
 await op(1004,c.id,'2026-10-08 14:00Z'); let item=(await list()).items.find(x=>x.id===c.id); assert.equal(item.estado,'BONO_HABILITADO'); assert.equal(item.ganancia,0.7);
 await op(1005,c.id,'2026-10-02 14:00Z'); item=(await list()).items.find(x=>x.id===c.id); assert.equal(item.ganancia,0.7); assert.equal(item.fecha_efectiva,'2026-10-02T14:00:00+00:00');
 await op(1006,c.id,null); assert.equal((await state(1006)).pagada,false); assert.equal((await state(1006)).fecha_pago,null);
 await db.exec('insert into tb_operacion_proceso_eliminada values(1005)'); assert.equal((await state(1005)).pagada,false);
});
test('PagoDeuda: solo banco final/raiz pagados y comision positiva cobrada; fecha final mas tardia',async()=>{
 await op(1100,null,'2026-10-02 14:00Z','PAGO DEUDA',null,'SOLICITUD');
 await op(1101,null,'2026-10-03 14:00Z','PAGO DEUDA',1100,'BANCO');
 await db.exec('update tb_operacion_proceso set resultado_comision_servicio=5 where id=1101'); assert.equal((await state(1100)).pagada,false); assert.equal((await state(1101)).pagada,false);
 await db.exec("insert into tb_operacion_caja values(1100,'PAGO_DEUDA_COMISION','INGRESO',0,'2026-10-04 14:00Z')"); assert.equal((await state(1101)).pagada,false);
 await db.exec('update tb_operacion_caja set monto_ingreso=1'); assert.equal((await state(1101)).pagada,false); await db.exec('update tb_operacion_caja set monto_ingreso=5'); assert.equal((await state(1101)).pagada,true); assert.equal((await state(1101)).fecha_pago,'2026-10-04T14:00:00+00:00');
 await op(1102,null,'2026-10-04 14:00Z','PAGO DEUDA',1100,'RETORNO'); assert.equal((await state(1102)).pagada,false);
 const debt=await save('88990011'); await db.query("update tb_cliente set fecha_registro='2026-10-01 14:00Z' where id=$1",[debt.id]); await db.query('update tb_operacion_proceso set id_cliente=$1 where id in(1100,1101)',[debt.id]);
 await db.exec("update tb_operacion_caja set fecha_registro='2026-10-08 14:00Z'"); assert.equal((await list()).items.find(x=>x.id===debt.id).estado,'BONO_HABILITADO');
 await db.exec("update tb_operacion_caja set fecha_registro='2026-10-08 14:00:01Z'"); assert.equal((await list()).items.find(x=>x.id===debt.id).estado,'BLOQUEADO');
 await db.exec("update tb_operacion_proceso set nombre_estado='PENDIENTE' where id=1100"); assert.equal((await state(1101)).pagada,false);
});
test('LIVE: evidencia propia al alta, sin cuota jefe, misma lista/importe y clave estable',async()=>{
 await actor(3);
 const ev={tipo:'IMAGEN_TIKTOK',bucket:'compensaciones-tiktok-live',path:'3/captura.png'};
 const create=doc=>val('select f_post_compensacion_tiktok_cliente($1,\'Cliente Live\',1,null,null,$2) v',[doc,ev]);
 await assert.rejects(create('88889999'),/captura/);
 await db.query('insert into storage.objects values($1,$2,$3)',[ev.bucket,ev.path,{mimetype:'image/png',size:128}]);
 const c=await create('88889999');
 await db.query("update tb_cliente set fecha_registro='2026-10-01 14:00Z' where id=$1",[c.id]);
 await op(1200,c.id,'2026-10-08 14:00Z');
 let rows=(await db.query('select j from f_private_compensacion_tiktok_clientes(3) j')).rows;
 assert.equal(rows.length,1); assert.equal(rows[0].j.requiere_cuota,false); assert.equal(rows[0].j.ganancia,0.3);
 const item=(await list()).items.find(x=>x.id===c.id); assert.equal(item.canal,'TIKTOK_LIVE'); assert.equal(item.ganancia,0.3);
 const details=(await db.query('select j from f_private_compensacion_tiktok_detalles(1,3) j')).rows;
 assert.equal(details.length,1); assert.equal(details[0].j.clave_origen,`CAPTACION:${c.id}:3`);
 await assert.rejects(val('select f_post_compensacion_tiktok_cuota_resolver($1,\'manual\',true) v',[c.id_evento]),/retirada/);
 await op(1201,c.id,'2026-10-03 14:00Z'); assert.equal((await db.query('select j from f_private_compensacion_tiktok_detalles(1,3) j')).rows.length,1);
 await actor(1);
});
test('datos incompletos permanecen en revision; limite inferior y cuota historica no alteran importes',async()=>{
 await actor(1);
 const c=await save('90112233'); await db.query("update tb_cliente set fecha_registro='2026-10-01 14:00Z' where id=$1",[c.id]);
 await op(1300,c.id,'2026-10-01 13:59:59Z'); assert.equal((await list()).items.find(x=>x.id===c.id).estado,'BLOQUEADO');
 await db.exec("update tb_operacion_proceso set fecha_pagado=null where id=1300"); let data=await list(); assert.equal(data.items.find(x=>x.id===c.id).estado,'EN_REVISION'); assert.equal(data.dataState,'partial'); assert.ok(data.asOf);
 await db.exec("update tb_operacion_proceso set fecha_pagado='2026-10-01 14:00Z' where id=1300"); assert.equal((await list()).items.find(x=>x.id===c.id).estado,'BONO_HABILITADO');
 await db.exec('update tb_compensacion_regla set id_estado=9 where id=1'); assert.equal((await list()).items.find(x=>x.id===c.id).estado,'EN_REVISION'); await db.exec('update tb_compensacion_regla set id_estado=1 where id=1');
 await db.exec("update tb_compensacion_evento set criterios_validacion_snapshot='{\"revision_cuota_tiktok\":{\"cuota_cumplida\":false}}'");
 const live=(await db.query('select j from f_private_compensacion_tiktok_clientes(3) j')).rows[0].j; assert.equal(live.estado,'BONO_HABILITADO'); assert.equal(live.ganancia,0.3); assert.equal(live.revision_cuota.cuota_cumplida,false); assert.equal(live.puede_editar,false);
 await db.exec('delete from storage.objects'); await actor(3); const missing=(await list()).items.find(x=>x.canal==='TIKTOK_LIVE'); assert.equal(missing.estado,'EN_REVISION'); assert.equal(missing.ganancia,null);
 await db.exec("insert into storage.objects values('compensaciones-tiktok-live','3/captura.png','{\"mimetype\":\"image/png\",\"size\":128}')");
 await actor(1);
});
test('grants y filtros: RPC autenticada sin acceso directo a auxiliares privados',async()=>{
 await actor(1); await db.exec('set role authenticated');
 try {
  assert.equal((await val("select f_get_compensacion_cliente_nuevo_validar('00998877') v")).existe,false);
  await assert.rejects(state(1004),/permission denied/);
  await assert.rejects(val("select f_get_compensacion_tiktok_clientes('2026-10-01',1,20,99) v"),/documento invalido/);
  await assert.rejects(val("select f_get_compensacion_cliente_nuevo_validar('00998877',1,(select 0)) v"),/no disponible/);
 } finally {await db.exec('reset role');}
});
test('adaptador motor real: idempotencia y exclusividad General/LIVE en CTE ejecutable',async()=>{
 const sql=(await source('30.compensaciones_preliquidacion_funciones.sql')).match(/CREATE OR REPLACE FUNCTION public\.f_private_compensacion_liquidacion_simular\([\s\S]*?\$\$;/)[0];
 // Compila el cuerpo completo sin resolver modulos ajenos al bloque.
 await db.exec('set check_function_bodies=off'); await db.exec(sql); await db.exec('set check_function_bodies=on');
 const patch=await source('74.compensaciones_clientes_nuevos_motor.sql');
 // El replace conserva SQL language: validar dependencias ajenas queda fuera del fixture.
 await db.exec('set check_function_bodies=off'); await db.exec(patch); const def=await val("select pg_get_functiondef('f_private_compensacion_liquidacion_simular(bigint,bigint)'::regprocedure) v"); await db.exec(patch); assert.equal(await val("select pg_get_functiondef('f_private_compensacion_liquidacion_simular(bigint,bigint)'::regprocedure) v"),def); await db.exec('set check_function_bodies=on');
 const second=def.match(/  SELECT\s+primera.id[\s\S]*?(?=\), reglas_operacion AS)/)[0];
 const query=`with periodo as(select 'America/Lima'::text zona_horaria,'2026-10-01'::date fecha_inicio,'2026-10-31'::date fecha_fin),colaborador as(select * from tb_compensacion_colaborador where id=$1) ${second}`;
 assert.equal((await db.query(query,[3])).rows.length,0); // LIVE del jefe no vuelve a aparecer como General.
 const general=(await db.query(query,[1])).rows; assert.equal(general.filter(row=>row.id_operacion===1004).length,1); assert.equal(new Set(general.map(row=>row.id_cliente)).size,general.length);
 assert.match(def,/THEN 'CAPTACION:'/); assert.match(def,/INTERVAL '168 hours'/);
 await db.exec('set check_function_bodies=off'); await db.exec("create or replace function f_private_compensacion_liquidacion_simular(p_id_periodo bigint,p_id_colaborador bigint) returns jsonb language sql as $$select '{}'::jsonb$$"); await assert.rejects(db.exec(patch),/Contrato del motor distinto/); await db.exec('set check_function_bodies=on');
});


