'use strict';
// Solo desarrollo. Toda captura, equipo y operacion sintetica se revierte.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const {connection,root,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const sql=fs.readFileSync(path.join(root,'backend/backend_implementacion/85.compensaciones_jefatura_bonos_propios.sql'),'utf8');
const apply=process.argv.includes('--apply'),tests=[];
const val=async(s,p=[])=>(await c.query(s,p)).rows[0]?.v;
const claim=async a=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
const rpc=async(s,p=[])=>{await c.query('set local role authenticated');try{return await val(s,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(s,p=[])=>{await c.query('savepoint denial');let error;try{await rpc(s,p);}catch(e){error=e;}finally{await c.query('rollback to savepoint denial');await c.query('release savepoint denial');}assert.ok(error,'el servidor debe rechazar');};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
 const dir=artifactDir('jefatura-bloque-3-sql85');
 const names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(m=>m[1]);
 fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify((await c.query("select proname,pg_get_functiondef(oid) definicion,proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows,null,2));
 await c.query("begin;set local lock_timeout='3s';set local statement_timeout='45s'");open=true;await c.query(sql);
 tests.push('SQL85 compila sin cambios de tablas, tarifas ni pagos');
 const actors=(await c.query(`select u.id,u.auth_user_id,u.id_rol,u.id_sucursal,c.id colaborador from tb_usuario u join tb_compensacion_colaborador c on c.id_usuario=u.id
 where u.id_rol in(1,3,4) and u.auth_user_id is not null order by u.id`)).rows;
 const chief=actors.find(x=>Number(x.id_rol)===3),admin=actors.find(x=>Number(x.id_rol)===1);
 const member=actors.find(x=>Number(x.id_rol)===4&&String(x.id_sucursal)===String(chief.id_sucursal));
 const outsider=actors.find(x=>Number(x.id_rol)===4&&x.id!==member.id);assert.ok(chief&&admin&&member&&outsider);
 const date=await val("select (now() at time zone 'America/Lima')::date::text v"),month=date.slice(0,7)+'-01';
 const payroll=await val('select count(*)::int v from tb_compensacion_liquidacion');
 await c.query('delete from tb_compensacion_equipo_liderazgo where id_jefe=$1 or id_subordinado in($2,$3)',[chief.colaborador,member.colaborador,outsider.colaborador]);
 await c.query('update tb_usuario set id_sucursal=$1 where id=$2',[chief.id_sucursal,outsider.id]);
 await c.query('update tb_compensacion_asignacion set id_sucursal=$1 where id_colaborador=$2 and fecha_inicio<=$3 and (fecha_fin is null or fecha_fin>=$3)',[chief.id_sucursal,outsider.colaborador,date]);
 assert.equal((await c.query('select * from f_private_compensacion_liderazgo_equipo($1,$2,$3)',[month,chief.colaborador,date])).rows.length,0);
 await c.query('insert into tb_compensacion_equipo_liderazgo(id_jefe,id_subordinado,fecha_desde,id_usuario) values($1,$2,$3,$4)',[chief.colaborador,member.colaborador,month,admin.id]);
 const team=(await c.query('select * from f_private_compensacion_liderazgo_equipo($1,$2,$3)',[month,chief.colaborador,date])).rows;
 assert.deepEqual(team.map(x=>String(x.id)),[String(member.colaborador)]);
 assert.equal(await val('select (fecha_desde>=$1::date) v from f_private_compensacion_liderazgo_equipo($1,$2,$3)',[month,chief.colaborador,date]),true);
 tests.push('Liderazgo exige equipo explicito; misma sede no agrega personas ni fechas anteriores a su asignacion');
 await claim(chief);const leader=await rpc('select f_get_compensacion_liderazgo($1,null) v',[month]);
 assert.equal(leader.seguimiento.provisional,true);assert.equal(leader.seguimiento.total_equipo,1);
 await denied('select f_get_compensacion_liderazgo($1,$2) v',[month,outsider.colaborador]);
 const duties=await rpc('select f_get_compensacion_jefatura($1) v',[month]);assert.equal(duties.equipo,1);
 tests.push('Jefatura consulta solo su Liderazgo y distingue seguimiento provisional; responsabilidades cuenta equipo asignado');
 const incident=await val(`insert into tb_compensacion_evento(id_tipo_evento,id_colaborador_responsable,id_sucursal_responsable,fecha_evento,periodo_imputacion,
   fuente,descripcion,datos,evidencia,estado_evento,id_usuario_registra,criterios_validacion_snapshot)
   select id,$1,$2,now(),$3,'MANUAL','JEF3 uniforme ROLLBACK','{}','[]','PENDIENTE',$4,'{"codigo_penalidad":"ATC_UNIFORME"}'
   from tb_compensacion_evento_tipo where categoria='PENALIDAD' order by id limit 1 returning id v`,[member.colaborador,chief.id_sucursal,month,admin.id]);
 assert.ok(incident);
 const pendingLeader=await rpc('select f_get_compensacion_liderazgo($1,null) v',[month]);
 const pendingMember=pendingLeader.seguimiento.miembros.find(x=>String(x.id)===String(member.colaborador));
 assert.equal(pendingMember.estado,'PENDIENTE');assert.equal(pendingMember.causas.some(x=>x.tipo==='UNIFORME'),false);
 await c.query("update tb_compensacion_evento set estado_evento='APROBADO',importe_aprobado=0 where id=$1",[incident]);
 const lostLeader=await rpc('select f_get_compensacion_liderazgo($1,null) v',[month]);
 const lostMember=lostLeader.seguimiento.miembros.find(x=>String(x.id)===String(member.colaborador));
 assert.equal(lostMember.estado,'NO_ELEGIBLE');assert.ok(lostMember.causas.some(x=>x.tipo==='UNIFORME'));
 assert.equal(lostLeader.seguimiento.perdidos,1);
 tests.push('Liderazgo: reporte pendiente no confirma incumplimiento; uniforme confirmado identifica persona y causa de perdida de su aporte');
 const query='select f_post_compensacion_atc_innovacion_registrar($1,$2,$3,$4,$5) v';
 const args=[date,'JEF3 ROLLBACK','Propuesta sintetica transaccional',crypto.randomUUID(),true];
 const proposal=await rpc(query,args),retry=await rpc(query,args);assert.equal(proposal.id,retry.id);assert.equal(retry.estado_evento,'PENDIENTE');
 assert.equal(await val('select importe_aprobado v from tb_compensacion_evento where id=$1',[proposal.id]),null);
 assert.equal(await val('select count(*)::int v from tb_compensacion_evento_revision where id_evento=$1',[proposal.id]),1);
 await denied(query,[date,'Otro titulo',args[2],args[3],true]);
 await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,null,null) v",[proposal.id]);
 tests.push('Innovacion propia atomica e idempotente; sin autoaprobacion ni importe por guardar');
 const draft=await rpc(query,[...args.slice(0,3),crypto.randomUUID(),false]);assert.equal(draft.estado_evento,'BORRADOR');
 await claim(member);const atc=await rpc(query,args);assert.notEqual(atc.id,proposal.id);
 await claim(admin);await denied(query,args);await claim(chief);
 tests.push('Borrador propio disponible; ATC mantiene captura y Administracion no suplanta al solicitante');
 const clients=[];
 for(const person of [chief,member,outsider]){
   await claim(person);const document=String(80000000+crypto.randomInt(9999999)),capture=person.auth_user_id+'/'+crypto.randomUUID()+'.png';
   await c.query("insert into storage.objects(bucket_id,name,metadata) values('compensaciones-tiktok-live',$1,'{\"mimetype\":\"image/png\",\"size\":100}')",[capture]);
   const context=await rpc('select f_get_compensacion_safetypay_registro_contexto() v');
   const client=await rpc('select f_post_compensacion_tiktok_cliente($1,$2,1,null,$3,$4) v',[document,'JEF3 '+document,context.comunidades[0].id,{tipo:'IMAGEN_TIKTOK',bucket:'compensaciones-tiktok-live',path:capture}]);
   clients.push({person,document,capture,...client});
 }
 await claim(chief);const tiktok=await rpc('select f_get_compensacion_tiktok_clientes($1,p_documento:=\'JEF3 \',p_tamano:=100) v',[month]);
 assert.equal(tiktok.total,2);assert.ok(!tiktok.items.some(x=>String(x.id)===String(clients[2].id)));
 assert.equal(await rpc("select f_private_compensacion_tiktok_storage('LEER',$1) v",[clients[2].capture]),false);
 assert.equal(await rpc("select f_private_compensacion_tiktok_storage('LEER',$1) v",[clients[1].capture]),true);
 await denied("select f_post_compensacion_tiktok_cuota_resolver($1,'Prueba',true) v",[clients[0].id_evento]);
 tests.push('TikTok registra con captura; filas, KPI y lectura privada excluyen ajenos de la misma sede; no cuota manual');
 const own=clients[0],paid=String(-8930000000000-crypto.randomInt(9999999));
 await c.query(`insert into tb_operacion_proceso(id,id_cliente,dni_cliente,nombre_cliente,tipo_servicio,nombre_estado,fecha_registro,fecha_pagado,
 fecha_deposito_cliente,monto_deposito_cliente,comision_servicio,codigo_operacion_deposito_cliente,id_usuario)
 overriding system value values($1,$2,$3,'JEF3','EFECTIVIZACION','PAGADO',now(),now(),now(),1000,1,$4,$5)`,[paid,own.id,own.document,'JEF3-'+crypto.randomUUID(),admin.id]);
 const converted=await rpc('select f_get_compensacion_tiktok_clientes($1,p_documento:=$2) v',[month,own.document]);
 assert.equal(converted.items[0].estado,'BONO_HABILITADO');
 await c.query("update tb_operacion_proceso set nombre_estado='PENDIENTE',fecha_pagado=null where id=$1",[paid]);
 const reversed=await rpc('select f_get_compensacion_tiktok_clientes($1,p_documento:=$2) v',[month,own.document]);assert.notEqual(reversed.items[0].estado,'BONO_HABILITADO');
 tests.push('TikTok habilita por pago real dentro de siete dias y retira habilitacion ante reversa; sin desembolso');
 const dashboard=await rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);assert.ok(dashboard);
 const reviews=await rpc('select f_get_compensacion_meta_sede_revisiones($1) v',[month]);assert.ok(Array.isArray(reviews.items));
 await denied("select f_post_compensacion_meta_sede_revision($1,'Revision','http://example.com') v",[month]);
 if(reviews.total===0){
   const request=await rpc("select f_post_compensacion_meta_sede_revision($1,'Solicitud sintetica ROLLBACK','https://example.com/proof') v",[month]);
   assert.ok(request.id);
   const ownReview=await rpc('select f_get_compensacion_meta_sede_revisiones($1) v',[month]);
   assert.equal(ownReview.total,1);assert.equal(ownReview.items[0].estado,'PENDIENTE');
   await denied("select f_post_compensacion_meta_sede_revision($1,'Repetida',null) v",[month]);
   await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,null,null) v",[request.id]);
   tests.push('SafetyPay: solicitud propia pendiente, resultado consultable, duplicado y autoaprobacion rechazados');
 }
 await denied('select f_private_compensacion_liderazgo_equipo($1,$2,null) v',[month,chief.colaborador]);
 tests.push('Dashboard propio accesible; sustento inseguro y acceso directo a auxiliares privados rechazados');
 assert.equal(await val('select count(*)::int v from tb_compensacion_liquidacion'),payroll);
 await c.query('rollback');open=false;
 assert.equal(await val('select exists(select 1 from tb_compensacion_evento where id=$1) v',[proposal.id]),false);
 if(apply){await c.query("begin;set local lock_timeout='3s';set local statement_timeout='45s'");open=true;await c.query(sql);await c.query('commit');open=false;}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,applied:apply,fixturesRolledBack:true,sqlHash:hash(sql),tests},null,2));
 tests.forEach(t=>console.log('PASS '+t));console.log(JSON.stringify({passed:tests.length,applied:apply,dir}));
 }finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}
})().catch(e=>{console.error(e.code||'ASSERT',e.message);process.exitCode=1;});
