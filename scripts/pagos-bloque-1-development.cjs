'use strict';
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const tests=[],file='backend/backend_implementacion/88.compensaciones_pagos_accesos_personales.sql',sql=fs.readFileSync(path.join(root,file),'utf8');
const names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(x=>x[1]);
const val=async(s,p=[])=>(await c.query(s,p)).rows[0]?.v;
const claim=async a=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
const rpc=async(s,p=[])=>{await c.query('set local role authenticated');try{return await val(s,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(s,p=[])=>{await c.query('savepoint denied');let error;try{await rpc(s,p);}catch(e){error=e;}finally{await c.query('rollback to savepoint denied');await c.query('release savepoint denied');}assert.ok(error,'El servidor debe rechazar: '+s);};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
 const dir=artifactDir('pagos-bloque-1-sql88');
 const previous=(await c.query("select p.proname,pg_get_function_identity_arguments(p.oid) argumentos,pg_get_functiondef(p.oid) definicion,p.proacl from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname=any($1)",[names])).rows;
 fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify(previous,null,2));
 await c.query("begin;set local statement_timeout='45s';set local lock_timeout='3s'");open=true;await c.query(sql);
 const date=await val("select (now() at time zone 'America/Lima')::date::text v"),month=date.slice(0,7)+'-01';
 const actors=(await c.query(`select u.id,u.username,u.id_rol,u.auth_user_id,c.id colaborador from tb_usuario u
 join tb_estado e on e.id=u.id_estado and upper(btrim(e.nombre))='ACTIVO'
 join tb_compensacion_colaborador c on c.id_usuario=u.id where u.auth_user_id is not null and u.id_rol in(1,2,4) order by u.id`)).rows;
 const actor=actors.find(x=>Number(x.id_rol)===2&&x.username==='bcp_uno'),other=actors.find(x=>Number(x.id_rol)===4),admin=actors.find(x=>Number(x.id_rol)===1);assert.ok(actor&&other&&admin);
 await claim(actor);
 const nav=await rpc('select f_get_tb_navegacion_x_usuario($1) v',[actor.id]);
 for(const r of ['/compensaciones/resumen','/compensaciones/asistencia'])assert.ok(nav.rutas_permitidas.includes(r),'Falta menu asignado '+r);
 for(const r of ['/compensaciones/liquidaciones','/compensaciones/configuracion','/compensaciones/incidencias','/compensaciones/referidos'])assert.ok(!nav.rutas_permitidas.includes(r),'Bloque 1 no debe conceder '+r);
 await denied('select f_get_tb_navegacion_x_usuario($1) v',[admin.id]);
 tests.push('Navegacion propia por permiso exacto; sin rutas administrativas ni capturas de bloques posteriores');
 const assignment=await val(`select a.id v from tb_compensacion_asignacion a join tb_estado e on e.id=a.id_estado and upper(btrim(e.nombre))='ACTIVO' where a.id_colaborador=$1 and $2 between a.fecha_inicio and coalesce(a.fecha_fin,'infinity'::date) order by a.id desc limit 1`,[actor.colaborador,date]);assert.ok(assignment);
 for(const code of ['JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS']){
   await c.query('savepoint cargo');await c.query('update tb_compensacion_asignacion set id_cargo=(select id from tb_compensacion_cargo where codigo=$1) where id=$2',[code,assignment]);
   const data=await rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);
   assert.equal(data.cargo_actual.codigo,code);assert.ok(Array.isArray(data.items));
   assert.ok(data.conceptos.some(x=>x.codigo==='BONO_CUADRE_PERFECTO'));
   assert.ok(!data.conceptos.some(x=>['BONO_META_AREA','BONO_SEGURIDAD_TARJETA','BONO_LIDERAZGO','BONO_COLABORADOR_MES','COMISION_LLAMADA'].includes(x.codigo)));
   await c.query('rollback to savepoint cargo');await c.query('release savepoint cargo');
 }
 const liquidated=await rpc("select f_get_compensacion_mis_bonos_descuentos($1,'LIQUIDADO',null,null,1,20) v",[month]);assert.ok(Array.isArray(liquidated.items));
 await denied("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,'BONO_LIDERAZGO',1,20) v",[month]);
 await denied('select f_private_compensacion_pagos_perfil($1) v',[actor.colaborador]);
 await denied('select f_get_tb_compensacion_liquidacion(p_id_colaborador:=$1) v',[other.colaborador]);
 await denied('select f_get_tb_compensacion_liquidacion() v');
 tests.push('Los cuatro cargos consultan contrato propio y catalogo de Pagos; no exponen salarios, conceptos ATC ni helper privado');
 for(const recurso of ['CONFIGURACION','CIERRES','REPORTES','LIQUIDACIONES','INCIDENCIAS','AUDITORIA','REFERIDOS'])
   await denied("select f_private_compensacion_contexto($1,'CONSULTAR') v",[recurso]);
 const daily=[];
 for(const person of [actor,other]){
  const asig=await val(`select a.id v from tb_compensacion_asignacion a join tb_estado e on e.id=a.id_estado and upper(btrim(e.nombre))='ACTIVO' where a.id_colaborador=$1 and $2 between a.fecha_inicio and coalesce(a.fecha_fin,'infinity'::date) order by a.id desc limit 1`,[person.colaborador,date]);assert.ok(asig);
  daily.push(await val(`insert into tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario) values($1,$2,$3,'PENDIENTE','MANUAL',$4) on conflict(id_colaborador,fecha) do update set observacion='PAG1 ROLLBACK' returning id v`,[person.colaborador,asig,date,admin.id]));
 }
 const panel=await rpc('select f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1,p_tamano_pagina:=100) v',[date]);
 assert.equal(panel.items.length,1);assert.equal(String(panel.items[0].id_colaborador),String(actor.colaborador));assert.equal(panel.cabecera.alcance,'PROPIO');
 await denied('select f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1,p_id_colaborador:=$2) v',[date,other.colaborador]);
 await denied('select f_get_tb_asistencia_carga() v');
 await c.query("delete from tb_asistencia_solicitud where id_jornada=$1 and estado_solicitud='PENDIENTE'",[daily[0]]);
 const request=await rpc("select f_post_tb_asistencia_solicitud($1,'{\"observacion\":\"PAG1 ROLLBACK\"}'::jsonb,'Correccion sintetica Pagos') v",[daily[0]]);assert.ok(request.id);
 const requests=await rpc('select f_get_tb_asistencia_solicitud(p_fecha_desde:=$1,p_fecha_hasta:=$1) v',[date]);assert.ok(requests.items.every(x=>!x.puede_resolver));
 await denied("select f_post_tb_asistencia_solicitud_resolver($1,'APROBADA','No autoaprobar') v",[request.id]);
 await denied("select f_post_tb_asistencia_solicitud($1,'{\"observacion\":\"Ajena\"}'::jsonb,'Intento ajeno') v",[daily[1]]);
 tests.push('Asistencia, agregados y solicitudes propias; sin cargas, correccion ajena, autoaprobacion ni gestion general');
 await c.query('savepoint vigencia');await c.query('update tb_compensacion_asignacion set fecha_fin=$1::date-1 where id=$2',[date,assignment]);
 await denied("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);
 await denied('select f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1) v',[date]);
 await c.query('rollback to savepoint vigencia');await c.query('release savepoint vigencia');
 await c.query('savepoint permiso');await c.query(`update tb_permiso_usuario set id_estado=(select id from tb_estado where upper(btrim(nombre))='INACTIVO' order by id limit 1) where id_usuario=$1 and id_permiso_menu in(select id from tb_permiso_menu where ruta='/compensaciones/resumen')`,[actor.id]);
 await denied("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);
 await c.query('rollback to savepoint permiso');await c.query('release savepoint permiso');
 tests.push('Cargo vencido o permiso revocado deniegan la consulta aunque exista sesion previa');
 await claim(other);const atc=await rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);assert.ok(atc.conceptos.some(x=>x.codigo==='COMISION_LLAMADA'));
 await c.query('rollback');open=false;assert.equal(await val('select exists(select 1 from tb_asistencia_solicitud where id=$1) v',[request.id]),false);
 tests.push('Contrato ATC conservado y fixtures de jornadas/solicitudes revertidos');
 let applied=false;if(process.argv.includes('--apply')){await c.query('begin');open=true;await c.query(sql);await c.query("notify pgrst,'reload schema'");await c.query('commit');open=false;applied=true;}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,applied,sqlHash:hash(sql),fixturesRolledBack:true,permissionsChanged:false,tests},null,2));
 console.log(JSON.stringify({passed:tests.length,applied,dir}));
 }finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}
})().catch(e=>{console.error(e.code||'ASSERT',e.message);process.exitCode=1;});
