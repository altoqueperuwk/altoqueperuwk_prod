'use strict';
// Desarrollo exclusivamente; clientes, operaciones y revisiones de prueba siempre ROLLBACK.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const {connection,root,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const sql=fs.readFileSync(path.join(root,'backend/backend_implementacion/84.compensaciones_jefatura_supervision_comercial.sql'),'utf8');
const apply=process.argv.includes('--apply'),tests=[];
const val=async(s,p=[])=>(await c.query(s,p)).rows[0]?.v;
const claim=async actor=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor.auth_user_id,JSON.stringify({sub:actor.auth_user_id,role:'authenticated'})]);
const rpc=async(s,p=[])=>{await c.query('set local role authenticated');try{return await val(s,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(s,p=[])=>{await c.query('savepoint denial');let error;try{await rpc(s,p);}catch(e){error=e;}finally{await c.query('rollback to savepoint denial');await c.query('release savepoint denial');}assert.ok(error,'el servidor debe rechazar');};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
 const dir=artifactDir('jefatura-bloque-2-sql84');
 const names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(m=>m[1]);
 fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify((await c.query("select proname,pg_get_functiondef(oid) definicion,proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows,null,2));
 await c.query("begin;set local lock_timeout='3s';set local statement_timeout='45s'");open=true;await c.query(sql);
 tests.push('SQL84 compila; sin ALTER TABLE, cambios de tarifas ni pagos');
 const actors=(await c.query(`select u.id,u.auth_user_id,u.id_rol,u.id_sucursal,c.id colaborador from tb_usuario u join tb_compensacion_colaborador c on c.id_usuario=u.id
 where u.id_rol in(1,3,4) and u.auth_user_id is not null order by u.id`)).rows;
 const chief=actors.find(x=>Number(x.id_rol)===3),admin=actors.find(x=>Number(x.id_rol)===1);
 const member=actors.find(x=>Number(x.id_rol)===4&&String(x.id_sucursal)===String(chief.id_sucursal));
 const outsider=actors.find(x=>Number(x.id_rol)===4&&x.id!==member.id);assert.ok(chief&&admin&&member&&outsider);
 const date=await val("select (now() at time zone 'America/Lima')::date::text v"),month=date.slice(0,7)+'-01';
 const payroll=await val('select count(*)::int v from tb_compensacion_liquidacion');
 await c.query('delete from tb_compensacion_equipo_liderazgo where id_subordinado in($1,$2)',[member.colaborador,outsider.colaborador]);
 await c.query('insert into tb_compensacion_equipo_liderazgo(id_jefe,id_subordinado,fecha_desde,id_usuario) values($1,$2,$3,$4)',[chief.colaborador,member.colaborador,month,admin.id]);
 // Mismo local no equivale a miembro. Estos cambios son fixtures revertidos.
 await c.query('update tb_usuario set id_sucursal=$1 where id=$2',[chief.id_sucursal,outsider.id]);
 await c.query('update tb_compensacion_asignacion set id_sucursal=$1 where id_colaborador=$2 and fecha_inicio<=$3 and (fecha_fin is null or fecha_fin>=$3)',[chief.id_sucursal,outsider.colaborador,date]);
 const bank=await val("select b.id v from tb_banco b join tb_estado e on e.id=b.id_estado where upper(btrim(e.nombre))='ACTIVO' order by b.id limit 1");
 const token='JEF2-'+crypto.randomUUID().slice(0,8),codePrefix=String(crypto.randomInt(100000000,999999999))+'731';
 const fixtures=[];
 for(const [index,person] of [chief,member,outsider].entries()){
   await claim(person);const document=String(80000000+crypto.randomInt(9999999));
   const client=await rpc("select f_post_compensacion_cliente_nuevo($1,$2,1,null,null) v",[document,token+' CLIENT '+index]);assert.ok(client.id);
   const call=await rpc("select f_post_compensacion_llamada_trazable($1,$2,$3,null,null,'https://example.com/proof') v",[document,token,crypto.randomUUID()]);
   let card;
   if(index===0){
     const ownCardContext=await rpc('select f_get_compensacion_tarjeta_contexto() v');
     assert.equal(ownCardContext.puede_registrar,false);
     // Un caso historico propio permite probar el bloqueo sin crear una tarifa no autorizada.
     card={id:await val(`insert into tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,fuente,descripcion,datos,evidencia,estado_evento,id_usuario_registra)
       select id,$1,$2,now(),$3,'MANUAL',$4,'{}','[]','PENDIENTE',$5 from tb_compensacion_evento_tipo where codigo='SEGURIDAD_TARJETA' returning id v`,[person.colaborador,chief.id_sucursal,month,token,person.id])};
   }else card=await rpc("select f_post_compensacion_tarjeta_trazable($1,$2,$3,$4,$5,'https://example.com/proof',null) v",[document,token,date,token,crypto.randomUUID()]);
   const referred=await rpc('select f_post_compensacion_referido_declaracion($1,$2,$3,$4,1000,$5) v',[document,token,crypto.randomUUID(),token,bank]);
   const rating=await val(`insert into tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,fuente,descripcion,datos,evidencia,estado_evento,id_usuario_registra,criterios_validacion_snapshot)
    select id,$1,$2,now(),$3,'MANUAL',$4,jsonb_build_object('estrellas',5,'cliente_documento',$5::text),'[]'::jsonb,'PENDIENTE',$6,public.f_private_compensacion_evento_tarifa_registro(id,$1,now())
    from tb_compensacion_evento_tipo where codigo='CALIFICACION_PRESENCIAL' returning id v`,[person.colaborador,chief.id_sucursal,month,token,document,person.id]);
   const config=await rpc('select f_get_compensacion_safetypay_registro_contexto() v');
   const safetyArgs=[codePrefix+String(index).padStart(4,'0'),document,1,1000,config.comunidades[0].id,date,index===0?'481559':'481558','4521','CMR'];
   const safety=await rpc('select f_post_compensacion_atc_safetypay_codigo($1,$2,$3,$4,$5,$6,$7,$8,$9) v',safetyArgs);
   fixtures.push({person,document,client:client.id,call:call.id,card:card.id,referred:referred.id,referredEvent:referred.id_evento,rating,safety:safety.id,safetyArgs});
 }
 const [own,team,alien]=fixtures;await claim(chief);
 const reported=await rpc("select f_post_compensacion_llamada_trazable($1,$2,$3,null,$4,'https://example.com/proof') v",[team.document,token,crypto.randomUUID(),member.colaborador]);
 await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,null,1) v",[reported.id]);
 tests.push('El jefe no aprueba un registro creado por él aunque el beneficiario sea otro miembro');
 for(const category of ['LLAMADA','TARJETA_TERCERO']){
   const data=await rpc('select f_get_tb_compensacion_evento(p_categoria:=$1,p_busqueda:=$2,p_tamano_pagina:=100) v',[category,token]);
   const field=category==='LLAMADA'?'call':'card';assert.ok(data.items.some(x=>String(x.id)===String(own[field])));assert.ok(data.items.some(x=>String(x.id)===String(team[field])));
   assert.ok(!data.items.some(x=>String(x.id)===String(alien[field])));
   await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,null,1) v",[own[field]]);
   await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,null,1) v",[alien[field]]);
   await rpc("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,null,1) v",[team[field]]);
 }
 tests.push('Llamadas/Tarjetas: listas del equipo y aprobación autorizada; casos propios/ajenos rechazados');
 const ratings=await rpc('select f_get_compensacion_calificaciones(p_busqueda:=$1,p_tamano:=100) v',[token]);assert.equal(ratings.total,2);
 assert.ok(!ratings.items.some(x=>String(x.id)===String(alien.rating)));
 await denied('select f_get_compensacion_calificacion_operaciones($1) v',[alien.rating]);
 await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,null,1) v",[own.rating]);
 tests.push('Calificaciones filtra filas/KPI/selectores; no permite abrir operaciones de una calificación ajena');
 const paid=String(-8920000000000-crypto.randomInt(9999999));
 await c.query(`insert into tb_operacion_proceso(id,id_cliente,dni_cliente,nombre_cliente,tipo_servicio,nombre_estado,fecha_registro,fecha_pagado,
   fecha_deposito_cliente,monto_deposito_cliente,comision_servicio,codigo_operacion_deposito_cliente,id_usuario)
   overriding system value values($1,$2,$3,$4,'EFECTIVIZACION','PAGADO',now(),now(),now(),1000,1,$5,$6)`,[paid,team.client,team.document,token,token+'-PAGADA',admin.id]);
 const managerOps=await rpc('select f_get_compensacion_calificacion_operaciones($1) v',[team.rating]);assert.equal(managerOps.puede_guardar,false);
 await denied('select f_post_compensacion_calificacion_operaciones($1,$2::bigint[],null) v',[team.rating,[paid]]);
 await claim(member);await rpc('select f_post_compensacion_calificacion_operaciones($1,$2::bigint[],null) v',[team.rating,[paid]]);
 await claim(chief);await rpc("select f_post_tb_compensacion_evento_resolver($1,'APROBADO','Atencion y operacion verificadas',null,1) v",[team.rating]);
 assert.equal(await val('select estado_evento v from tb_compensacion_evento where id=$1',[team.rating]),'APROBADO');
 assert.equal(String(await val('select id_colaborador_beneficiario v from tb_compensacion_evento where id=$1',[team.rating])),String(member.colaborador));
 tests.push('Calificación: el asesor vincula su operación pagada por Administración; el jefe consulta y aprueba sin cambiar beneficiario');
 const filtered=await rpc("select f_get_tb_compensacion_evento(p_id_colaborador:=$1,p_categoria:='LLAMADA') v",[outsider.colaborador]);assert.equal(filtered.items.length,0);
 await c.query('delete from tb_compensacion_equipo_liderazgo where id_subordinado=$1',[member.colaborador]);
 await denied('select f_get_compensacion_calificacion_operaciones($1) v',[team.rating]);
 await c.query('insert into tb_compensacion_equipo_liderazgo(id_jefe,id_subordinado,fecha_desde,id_usuario) values($1,$2,$3,$4)',[chief.colaborador,member.colaborador,month,admin.id]);
 tests.push('Un filtro por persona no amplía permisos y una relación revocada bloquea un detalle ya conocido');
 const refs=await rpc('select f_get_tb_compensacion_referido(p_busqueda:=$1,p_tamano_pagina:=100) v',[token]);assert.equal(refs.items.length,2);
 await denied('select f_get_compensacion_referido_efectivizaciones($1) v',[alien.referred]);
 const approveRef='select f_post_compensacion_referido_validar($1,$2,$3,$4) v';
 await denied(approveRef,[own.referred,paid,'https://example.com/pancake','Caso propio']);
 const operations=await rpc('select f_get_compensacion_referido_operaciones($1,null) v',[team.referred]);assert.ok(operations.items.some(x=>String(x.id)===paid));
 await denied('select f_get_compensacion_referido_operaciones(null,$1) v',[team.document]);
 await denied('select f_get_compensacion_referido_operaciones($1,null) v',[alien.referred]);
 await denied(approveRef,[team.referred,paid,null,'Falta sustento']);
 await denied(approveRef,[team.referred,team.safety,'https://example.com/pancake','Operacion pendiente']);
 assert.equal(await val("select count(*)::int v from tb_compensacion_evento_referencia where id_evento=$1 and tipo_referencia='PANCAKE'",[team.referredEvent]),0);
 const refContext=await rpc('select f_get_compensacion_referido_contexto() v');
 assert.equal(refContext.puede_aprobar,true);assert.equal(refContext.puede_revertir,false);assert.equal(refContext.puede_agregar_efectivizacion,false);
 await rpc(approveRef,[team.referred,paid,'https://example.com/pancake','Validado con evidencia']);
 await denied(approveRef,[team.referred,paid,'https://example.com/pancake','No duplicar']);
 assert.equal(await val('select count(*)::int v from tb_compensacion_referido_operacion where id_evento=$1',[team.referredEvent]),1);
 assert.equal(await val('select estado_referido v from tb_compensacion_referido where id=$1',[team.referred]),'VALIDADO');
 await denied('select f_post_compensacion_referido_efectivizacion($1,$2) v',[team.referred,paid]);
 await denied("select f_post_compensacion_referido_revertir($1,null,'No autorizado') v",[team.referred]);
 const extraPaid=String(Number(paid)-1);
 await c.query(`insert into tb_operacion_proceso(id,id_cliente,dni_cliente,nombre_cliente,tipo_servicio,nombre_estado,fecha_registro,fecha_pagado,
   fecha_deposito_cliente,monto_deposito_cliente,comision_servicio,codigo_operacion_deposito_cliente,id_usuario)
   overriding system value values($1,$2,$3,$4,'EFECTIVIZACION','PAGADO',now(),now(),now(),500,1,$5,$6)`,[extraPaid,team.client,team.document,token,token+'-EXTRA',admin.id]);
 await claim(admin);const adminContext=await rpc('select f_get_compensacion_referido_contexto() v');
 assert.equal(adminContext.puede_revertir,true);assert.equal(adminContext.puede_agregar_efectivizacion,true);
 const extra=await rpc('select f_post_compensacion_referido_efectivizacion($1,$2) v',[team.referred,extraPaid]);
 await claim(chief);await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,500,1) v",[extra.id]);
 tests.push('Referidos: jefe valida la primera operación del equipo con evidencia; propios, adicionales y reversas quedan protegidos');
 tests.push('Referidos: evidencia y decisión atómicas; rechazo revierte el enlace y el reintento no duplica comisión');
 const clients=await rpc('select f_get_compensacion_clientes_nuevos($1,p_documento:=$2,p_tamano:=100) v',[month,token]);assert.equal(clients.total,2);
 assert.ok(clients.items.some(x=>String(x.id)===String(team.client)&&x.puede_editar===false&&x.propio===false));
 assert.ok(!clients.items.some(x=>String(x.id)===String(alien.client)));
 await denied('select f_patch_compensacion_cliente_nuevo($1,$2,$3,1,null,null) v',[team.client,team.document,'No editar al compañero']);
 tests.push('Registro de Clientes incluye autor; equipo solo consulta y no puede editar clientes de otro usuario');
 const panel=await rpc('select f_get_compensacion_atc_safetypay_panel($1,p_busqueda:=$2,p_tamano:=100) v',[month,codePrefix]);
 assert.ok(panel.items.some(x=>String(x.id)===String(own.safety)));assert.ok(panel.items.some(x=>String(x.id)===String(team.safety)));
 assert.ok(!panel.items.some(x=>String(x.id)===String(alien.safety)));
 const duplicate=panel.items.find(x=>String(x.id)===String(team.safety));assert.equal(duplicate.duplicado,true);
 assert.equal(duplicate.puede_modificar,false);
 assert.equal(panel.items.find(x=>String(x.id)===String(own.safety)).puede_modificar,true);
 const ownEdit=[own.safety,...own.safetyArgs];ownEdit[4]=1250;
 const updateSafety='select f_patch_compensacion_atc_safetypay_codigo($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) v';
 await rpc(updateSafety,ownEdit);assert.equal(Number(await val('select monto_deposito_cliente v from tb_operacion_proceso where id=$1',[own.safety])),1250);
 await c.query("update tb_operacion_proceso set nombre_estado='PAGADO',fecha_pagado=now() where id=$1",[own.safety]);
 await denied(updateSafety,ownEdit);await denied('select f_delete_compensacion_atc_safetypay_codigo($1) v',[own.safety]);
 await denied('select f_delete_compensacion_atc_safetypay_codigo($1) v',[team.safety]);
 await denied('select f_patch_compensacion_atc_safetypay_codigo($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) v',[team.safety,...team.safetyArgs]);
 tests.push('SafetyPay permite editar el pendiente propio; bloquea pagados y operaciones ajenas, conservando riesgo de sede');
 const options=await rpc('select f_get_compensacion_evidencia_colaboradores() v');assert.ok(!options.some(x=>String(x.id)===String(outsider.colaborador)));
 await claim(member);const ownClients=await rpc('select f_get_compensacion_clientes_nuevos($1,p_documento:=$2) v',[month,token]);assert.equal(ownClients.total,1);assert.equal(String(ownClients.items[0].id),String(team.client));
 const supervisedClient=clients.items.find(x=>String(x.id)===String(team.client));
 assert.equal(supervisedClient.estado,ownClients.items[0].estado);assert.equal(Number(supervisedClient.ganancia),Number(ownClients.items[0].ganancia));
 const personal=await rpc('select f_get_tb_compensacion_evento(p_categoria:=\'LLAMADA\',p_busqueda:=$1) v',[token]);assert.equal(personal.items.length,2);
 await claim(admin);const global=await rpc('select f_get_tb_compensacion_evento(p_categoria:=\'LLAMADA\',p_busqueda:=$1) v',[token]);assert.equal(global.items.length,4);
 tests.push('Selectores protegen el equipo; ATC conserva acceso propio, su comisión no cambia al supervisar y Administración conserva acceso global');
 assert.equal(await val('select count(*)::int v from tb_compensacion_liquidacion'),payroll);
 await c.query('rollback');open=false;
 assert.equal(await val('select exists(select 1 from tb_cliente where id=$1) v',[own.client]),false);
 if(apply){await c.query("begin;set local lock_timeout='3s';set local statement_timeout='45s'");open=true;await c.query(sql);await c.query("notify pgrst,'reload schema'");await c.query('commit');open=false;}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,applied:apply,fixturesRolledBack:true,sqlHash:hash(sql),tests},null,2));
 tests.forEach(t=>console.log('PASS '+t));console.log(JSON.stringify({passed:tests.length,applied:apply,dir}));
}finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}})().catch(e=>{console.error(e.code||'ASSERT',e.message,e.where||'');process.exitCode=1;});
