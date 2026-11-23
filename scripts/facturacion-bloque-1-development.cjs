'use strict';
// Verifica contratos instalados, sin reinstalar parches antiguos ni cambiar permisos.
// Toda jornada y solicitud sintetica se revierte. No escribe sueldos ni pagos.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root,artifactDir}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const tests=[];const val=async(s,p=[])=>(await c.query(s,p)).rows[0]?.v;
const claim=async a=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
const rpc=async(s,p=[])=>{await c.query('set local role authenticated');try{return await val(s,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(s,p=[])=>{await c.query('savepoint denied');let error;try{await rpc(s,p);}catch(e){error=e;}finally{await c.query('rollback to savepoint denied');await c.query('release savepoint denied');}assert.ok(error,'el servidor debe rechazar');};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
 const dir=artifactDir('facturacion-bloque-1');
 await c.query("begin;set local statement_timeout='45s';set local lock_timeout='3s'");open=true;
 const date=await val("select (now() at time zone 'America/Lima')::date::text v"),month=date.slice(0,7)+'-01';
 const actors=(await c.query(`select u.id,u.id_rol,u.auth_user_id,c.id colaborador from tb_usuario u
   join tb_estado e on e.id=u.id_estado and upper(btrim(e.nombre))='ACTIVO'
   join tb_compensacion_colaborador c on c.id_usuario=u.id
   where u.id_rol in(1,4,5) and u.auth_user_id is not null order by u.id`)).rows;
 const fact=actors.find(x=>Number(x.id_rol)===5),other=actors.find(x=>Number(x.id_rol)===4),admin=actors.find(x=>Number(x.id_rol)===1);assert.ok(fact&&other&&admin,'se requieren perfiles reales de desarrollo');
 const payroll=await val('select count(*)::int v from tb_compensacion_liquidacion');
 await claim(fact);
 const nav=await rpc('select f_get_tb_navegacion_x_usuario($1) v',[fact.id]);
 for(const route of ['/compensaciones/resumen','/compensaciones/asistencia','/compensaciones/mis-bonos-descuentos'])assert.ok(nav.rutas_permitidas.includes(route),'falta acceso personal '+route);
 for(const route of ['/compensaciones/liquidaciones','/compensaciones/configuracion','/compensaciones/cierres','/compensaciones/otros-bonos/liderazgo_subordinado'])assert.ok(!nav.rutas_permitidas.includes(route),'no debe recibir '+route);
 await denied('select f_get_tb_navegacion_x_usuario($1) v',[admin.id]);
 tests.push('Menu personal asignado; sin Sueldos, configuracion, cierres ni Liderazgo; no consulta navegacion de otro usuario');
 const own=await rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);assert.ok(Array.isArray(own.items));
 const approved=await rpc("select f_get_compensacion_mis_bonos_descuentos($1,'LIQUIDADO',null,null,1,20) v",[month]);assert.ok(Array.isArray(approved.items));
 await denied("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,'BONO_LIDERAZGO',1,20) v",[month]);
 const duties=await rpc('select f_get_compensacion_facturacion($1) v',[month]);assert.equal(String(duties.id_colaborador),String(fact.colaborador));
 tests.push('Dashboard propio distingue seguimiento/liquidado y rechaza conceptos ajenos; responsabilidades corresponden al actor');
 await denied('select f_get_tb_compensacion_liquidacion(p_id_colaborador:=$1) v',[other.colaborador]);
 await denied('select f_get_tb_compensacion_liquidacion() v');
 tests.push('Las RPC administrativas de Sueldos bloquean tanto consulta global como intento de salario ajeno');
 const people=await rpc('select f_get_tb_compensacion_colaborador(p_tamano_pagina:=100) v');
 assert.equal(people.items.length,1);assert.equal(String(people.items[0].id),String(fact.colaborador));
 tests.push('Colaboradores muestra exclusivamente ficha propia, no personal de la sede');
 const daily=[];
 for(const person of [fact,other]){
   const assignment=await val(`select a.id v from tb_compensacion_asignacion a join tb_estado e on e.id=a.id_estado and upper(btrim(e.nombre))='ACTIVO'
     where a.id_colaborador=$1 and a.fecha_inicio<=$2 and (a.fecha_fin is null or a.fecha_fin>=$2) order by a.fecha_inicio desc,a.id desc limit 1`,[person.colaborador,date]);assert.ok(assignment,'falta asignacion vigente');
   const id=await val(`insert into tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario)
     values($1,$2,$3,'PENDIENTE','MANUAL',$4) on conflict(id_colaborador,fecha) do update set observacion='FACT1 ROLLBACK' returning id v`,[person.colaborador,assignment,date,admin.id]);
   daily.push(id);await c.query("delete from tb_asistencia_solicitud where id_jornada=$1 and estado_solicitud='PENDIENTE'",[id]);
 }
 const panel=await rpc('select f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1,p_tamano_pagina:=100) v',[date]);
 assert.equal(panel.items.length,1);assert.equal(String(panel.items[0].id_colaborador),String(fact.colaborador));
 await denied('select f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1,p_id_colaborador:=$2) v',[date,other.colaborador]);
 tests.push('Asistencia y agregados no exponen jornadas ajenas; filtro manipulado por colaborador rechazado');
 const request=await rpc("select f_post_tb_asistencia_solicitud($1,'{\"observacion\":\"Sustento FACT1 ROLLBACK\"}'::jsonb,'Correccion sintetica FACT1') v",[daily[0]]);assert.ok(request.id);
 const requests=await rpc('select f_get_tb_asistencia_solicitud(p_fecha_desde:=$1,p_fecha_hasta:=$1) v',[date]);
 assert.ok(requests.items.some(x=>String(x.id)===String(request.id)));assert.ok(requests.items.every(x=>!x.puede_resolver));
 await denied("select f_post_tb_asistencia_solicitud_resolver($1,'APROBADA','No autoaprobar') v",[request.id]);
 await denied("select f_post_tb_asistencia_solicitud($1,'{\"observacion\":\"Ajena\"}'::jsonb,'Intento ajeno') v",[daily[1]]);
 await denied('select f_get_tb_asistencia_carga() v');
 tests.push('Puede solicitar su correccion, no resolverla, editar al companero ni consultar cargas administrativas');
 await c.query('update tb_usuario set id_estado=(select id from tb_estado where upper(btrim(nombre))=\'INACTIVO\' order by id limit 1) where id=$1',[fact.id]);
 await denied('select f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1) v',[date]);
 await denied("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);
 tests.push('La inactivacion del usuario bloquea RPC aunque conserve una sesion previa');
 assert.equal(await val('select count(*)::int v from tb_compensacion_liquidacion'),payroll);
 await c.query('rollback');open=false;
 assert.equal(await val('select exists(select 1 from tb_asistencia_solicitud where id=$1) v',[request.id]),false);
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,sqlChanged:false,permissionsChanged:false,fixturesRolledBack:true,tests},null,2));
 tests.forEach(x=>console.log('PASS '+x));console.log(JSON.stringify({passed:tests.length,dir}));
 }finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}
})().catch(e=>{console.error(e.code||'ASSERT',e.message);process.exitCode=1;});
