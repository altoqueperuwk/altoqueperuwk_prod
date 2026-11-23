const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const {connection,root,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const file='backend/backend_implementacion/89.compensaciones_pagos_actividad_detecciones.sql',sql=fs.readFileSync(path.join(root,file),'utf8'),tests=[];
const val=async(s,p=[])=>(await c.query(s,p)).rows[0]?.v;
const claim=async a=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
const rpc=async(s,p=[])=>{await c.query('set local role authenticated');try{return await val(s,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(s,p=[])=>{await c.query('savepoint deny');let error;try{await rpc(s,p);}catch(e){error=e;}finally{await c.query('rollback to savepoint deny');await c.query('release savepoint deny');}assert.ok(error,'Debe rechazar '+s);};
const clone=async(table,seed,patch)=>{const fields=await val("select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute where attrelid=$1::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'",['public.'+table]);return (await c.query(`insert into public.${table}(${fields}) select ${fields} from jsonb_populate_record(null::public.${table},$1::jsonb) returning *`,[JSON.stringify({...seed,...patch})])).rows[0];};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
 const dir=artifactDir('pagos-bloque-2-sql89'),names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(x=>x[1]);
 fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify((await c.query("select proname,pg_get_functiondef(oid) definicion,proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows,null,2));
 await c.query("begin;set local lock_timeout='3s';set local statement_timeout='45s'");open=true;await c.query(sql);
 const actors=(await c.query(`select u.id,u.username,u.auth_user_id,u.id_rol,c.id colaborador from tb_usuario u join tb_compensacion_colaborador c on c.id_usuario=u.id where u.auth_user_id is not null and u.id_rol in(1,2,4,5) order by u.id`)).rows;
 const actor=actors.find(x=>x.username==='bcp_uno'&&Number(x.id_rol)===2),admin=actors.find(x=>Number(x.id_rol)===1),other=actors.find(x=>Number(x.id_rol)===4);assert.ok(actor&&admin&&other);
 const date=await val("select (now() at time zone 'America/Lima')::date::text v"),month=date.slice(0,7)+'-01',token='PAG2-'+crypto.randomUUID().slice(0,9),dni=String(92000000+crypto.randomInt(999999));
 await claim(actor);
 const nav=await rpc('select f_get_tb_navegacion_x_usuario($1) v',[actor.id]);
 for(const route of ['/compensaciones/atenciones','/compensaciones/referidos','/compensaciones/calificaciones','/compensaciones/otros-bonos/tiktok_live','/compensaciones/otros-bonos/propuesta_innovacion','/compensaciones/auditoria-activa','/compensaciones/otros-bonos/reporte_abandono'])assert.ok(nav.rutas_permitidas.includes(route),'Falta permiso ya autorizado '+route);
 assert.ok(!nav.rutas_permitidas.includes('/compensaciones/incidencias'));
 tests.push('Menu exacto de capturas asignadas; sin supervision laboral');
 const client=await rpc('select f_post_compensacion_cliente_nuevo($1,$2,1,null,null) v',[dni,token]);assert.ok(client.id);
 const clients=await rpc('select f_get_compensacion_clientes_nuevos($1,1,20,null,$2) v',[month,dni]);assert.ok(clients.items.some(x=>String(x.id)===String(client.id)));
 await denied('select f_post_compensacion_cliente_nuevo($1,$2,1,null,null) v',[dni,token]);
 const innovArgs=[date,token,'Propuesta sintetica de desarrollo; siempre rollback.',crypto.randomUUID(),true];
 const innovation=await rpc('select f_post_compensacion_atc_innovacion_registrar($1,$2,$3,$4,$5) v',innovArgs);
 assert.equal(innovation.id,(await rpc('select f_post_compensacion_atc_innovacion_registrar($1,$2,$3,$4,$5) v',innovArgs)).id);
 await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO','Autoaprobacion',0,1) v",[innovation.id]);
 const link=await rpc('select f_post_compensacion_calificacion_propia(false) v');assert.ok(link.token);
 const ratingKey=crypto.randomUUID();
 // El formulario publico entra por Edge con service_role, nunca con JWT del empleado.
 await c.query('set local role service_role');
 try {await val('select f_post_compensacion_calificacion_publica($1,$2,5,$3,$4) v',[link.token,ratingKey,dni,token]);}
 finally {await c.query('reset role');}
 const ratings=await rpc('select f_get_compensacion_calificaciones(p_busqueda:=$1) v',[token]);assert.equal(ratings.items.length,1);assert.equal(ratings.items[0].tipo_codigo,'REGISTRO_PRESENCIAL');
 const rating=ratings.items[0];assert.ok(Number(rating.criterios_validacion_snapshot.regla_registro.monto)===0.3,'Pagos no hereda tarifa ATC');
 const bank=await val('select id v from tb_banco order by id limit 1');
 const referral=await rpc('select f_post_compensacion_referido_declaracion($1,$2,$3,$4,1000,$5) v',[dni,token,crypto.randomUUID(),token,bank]);assert.ok(referral.id);
 tests.push('Cliente nuevo propio, duplicado rechazado, innovacion idempotente sin autoaprobar, referido y QR con concepto/tarifa presencial propios');
 const seed=(await c.query("select * from tb_operacion_proceso where tipo_servicio='EFECTIVIZACION' and id_cliente is not null order by id desc limit 1")).rows[0];assert.ok(seed);
 const make=async(suffix,patch={})=>clone('tb_operacion_proceso',seed,{id_cliente:client.id,dni_cliente:dni,nombre_cliente:token,id_usuario:admin.id,id_operacion_padre:null,id_operacion_match:null,
   tipo_servicio:'EFECTIVIZACION',tipo_flujo_pago_deuda:null,ruta_origen:'bcp',ruta_destino:'bcp',nombre_estado:'PENDIENTE',fecha_registro:new Date().toISOString(),fecha_pagado:null,monto_deposito_cliente:1000,codigo_operacion_deposito_cliente:token+suffix,...patch});
 const op=await make('-VISIBLE'),hidden=await make('-HIDDEN',{ruta_origen:'banbif',ruta_destino:'banbif'});
 const liveDni=String(93000000+crypto.randomInt(999999)),imagePath=actor.auth_user_id+'/'+crypto.randomUUID()+'.png';
 await c.query("insert into storage.objects(bucket_id,name,metadata) values('compensaciones-tiktok-live',$1,'{\"mimetype\":\"image/png\",\"size\":100}')",[imagePath]);
 const live=await rpc('select f_post_compensacion_tiktok_cliente($1,$2,1,null,null,$3) v',[liveDni,token+' LIVE',{tipo:'IMAGEN_TIKTOK',bucket:'compensaciones-tiktok-live',path:imagePath}]);assert.ok(live.id);
 const liveOp=await make('-LIVE',{id_cliente:live.id,dni_cliente:liveDni,nombre_estado:'PAGADO',fecha_pagado:new Date().toISOString(),id_usuario_gestor:admin.id});
 const liveQuery='select f_get_compensacion_tiktok_clientes($1,1,20,null,$2) v';
 assert.notEqual((await rpc(liveQuery,[month,liveDni])).items[0].estado,'BONO_HABILITADO','Capturar no acredita procesar');
 await c.query('update tb_operacion_proceso set id_usuario_gestor=$1 where id=$2',[actor.id,liveOp.id]);
 const liveItems=await rpc(liveQuery,[month,liveDni]);assert.equal(liveItems.items[0].estado,'BONO_HABILITADO');assert.equal(Number(liveItems.items[0].ganancia),1);
 await c.query('savepoint live_reversa');await c.query("update tb_operacion_proceso set nombre_estado='PENDIENTE',fecha_pagado=null where id=$1",[liveOp.id]);
 assert.notEqual((await rpc(liveQuery,[month,liveDni])).items[0].estado,'BONO_HABILITADO');
 await c.query('rollback to savepoint live_reversa');await c.query('release savepoint live_reversa');
 tests.push('TikTok exige evidencia propia y gestor operativo real; respeta tarifa de Pagos y retira elegibilidad al revertir el pago');
 // Banca oculta temporalmente: nunca se persiste la prueba de permisos.
 await c.query(`update tb_permiso_usuario set id_estado=(select id from tb_estado where upper(btrim(nombre))='INACTIVO' order by id limit 1) where id_usuario=$1 and id_permiso_menu in(select id from tb_permiso_menu where ruta='/operaciones/banbif')`,[actor.id]);
 const lookup=await rpc("select f_get_compensacion_pagos_operaciones($1,'DETECCION_ERROR_MANUAL') v",[dni]);assert.ok(lookup.items.some(x=>String(x.id)===String(op.id)));assert.ok(!lookup.items.some(x=>String(x.id)===String(hidden.id)));
 const save='select f_post_compensacion_pagos_deteccion($1,$2,$3,$4,$5) v';
 const values=['DETECCION_ERROR_MANUAL',op.id,{original:'Codigo A',corregido:'Codigo B',motivo:token+' corregido antes de transferir'},'https://example.com/'+token,crypto.randomUUID()];
 await c.query('savepoint transferred');
 const cashSeed=(await c.query('select * from tb_operacion_caja order by id desc limit 1')).rows[0];assert.ok(cashSeed);
 await clone('tb_operacion_caja',cashSeed,{id_operacion_proceso:op.id,tipo_movimiento:'SALIDA',monto_salida:1,monto_ingreso:0,id_caja_cierre:null,fecha_caja_cierre:null});
 await denied(save,values);
 assert.ok(!(await rpc("select f_get_compensacion_pagos_operaciones($1,'DETECCION_ERROR_MANUAL') v",[dni])).items.some(x=>String(x.id)===String(op.id)));
 await c.query('rollback to savepoint transferred');await c.query('release savepoint transferred');
 const detection=await rpc(save,values);assert.equal(detection.id,(await rpc(save,values)).id);
 assert.equal(await val('select importe_aprobado v from tb_compensacion_evento where id=$1',[detection.id]),null);
 await denied(save,[...values.slice(0,4),crypto.randomUUID()]);
 await denied(save,[values[0],hidden.id,values[2],values[3],crypto.randomUUID()]);
 await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO','Autoaprobar',0,1) v",[detection.id]);
 const tipo=await val("select id v from tb_compensacion_evento_tipo where codigo='REPORTE_ABANDONO'");
 await denied("select f_post_tb_compensacion_evento($1,now(),$2) v",[tipo,actor.colaborador]);
 await denied("select f_private_compensacion_pagos_operacion($1,$2) v",[op.id,actor.id]);
 tests.push('Deteccion: cartera exacta, originales conservados, idempotencia y duplicados por hecho, sin importe pendiente ni bypass generico/privado');
 const chat={chat:token,motivo:token+' se asume la atencion abandonada',sin_respuesta_desde:new Date(Date.now()-3600000).toISOString(),atencion_asumida:new Date(Date.now()-1200000).toISOString()};
 const abandoned=await rpc(save,['REPORTE_ABANDONO',op.id,chat,values[3],crypto.randomUUID()]);assert.ok(abandoned.id);
 await denied(save,['REPORTE_ABANDONO',op.id,{...chat,sin_respuesta_desde:chat.atencion_asumida},values[3],crypto.randomUUID()]);
 await c.query("update tb_operacion_proceso set nombre_estado='PAGADO',fecha_pagado=clock_timestamp() where id=$1",[op.id]);
 await denied(save,['DETECCION_ERROR_MANUAL',op.id,values[2],values[3],crypto.randomUUID()]);
 const paidClients=await rpc('select f_get_compensacion_clientes_nuevos($1,1,20,null,$2) v',[month,dni]);
 // La configuracion vigente de Pagos atribuye al gestor. No prometer la tarifa ATC por capturar un cliente.
 assert.equal(paidClients.items[0].estado,'EN_REVISION');assert.equal(paidClients.items[0].ganancia,null);
 await rpc('select f_post_compensacion_calificacion_operaciones($1,$2,null) v',[rating.id,[op.id]]);
 tests.push('Abandono exige mas de 20 minutos; error posterior al pago rechazado; atribucion del cliente queda en revision, calificacion enlaza fuente');
 await claim(other);await denied('select f_get_compensacion_calificacion_operaciones($1) v',[rating.id]);await denied(save,values);
 await claim(admin);await rpc("select f_post_tb_compensacion_evento_resolver($1,'APROBADO','Sustento verificado de forma independiente',0,1) v",[detection.id]);
 assert.equal(Number(await val('select importe_aprobado v from tb_compensacion_evento where id=$1',[detection.id])),1);
 await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO','Repetido',0,1) v",[detection.id]);
 await rpc("select f_post_tb_compensacion_evento_resolver($1,'APROBADO','Atencion presencial calificada y fuente verificada',0,1) v",[rating.id]);
 assert.equal(Number(await val('select importe_aprobado v from tb_compensacion_evento where id=$1',[rating.id])),0.3);
 tests.push('Lectura ajena denegada, revision independiente reconoce una unidad por deteccion y S/0.30 por calificacion de Pagos');
 await claim(actor);
 const assignment=await val(`select a.id v from tb_compensacion_asignacion a join tb_estado e on e.id=a.id_estado and upper(btrim(e.nombre))='ACTIVO' where a.id_colaborador=$1 and $2 between a.fecha_inicio and coalesce(a.fecha_fin,'infinity'::date) order by a.id desc limit 1`,[actor.colaborador,date]);
 for(const cargo of ['JEFE_SUPERIOR_PAGOS','OPERADOR_ALTA_DEMANDA','ENCARGADO_CARTERA_MEDIA','ASISTENTE_VIRTUAL_PAGOS']){
   await c.query('savepoint cargo');await c.query('update tb_compensacion_asignacion set id_cargo=(select id from tb_compensacion_cargo where codigo=$1) where id=$2',[cargo,assignment]);
   const own=await rpc('select f_post_compensacion_atc_innovacion_registrar($1,$2,$3,$4,false) v',[date,token+' '+cargo,'Propuesta temporal por cargo, pendiente de implementar.',crypto.randomUUID()]);assert.ok(own.id);
   await c.query('rollback to savepoint cargo');await c.query('release savepoint cargo');
 }
 await c.query('savepoint expired');await c.query('update tb_compensacion_asignacion set fecha_fin=$1::date-1 where id=$2',[date,assignment]);
 await denied('select f_get_compensacion_pagos_operaciones($1,$2) v',[dni,'REPORTE_ABANDONO']);
 await denied('select f_post_compensacion_atc_innovacion_registrar($1,$2,$3,$4,false) v',[date,token,'Sin cargo vigente no debe registrar.',crypto.randomUUID()]);
 await c.query('rollback to savepoint expired');await c.query('release savepoint expired');
 tests.push('Los cuatro cargos registran innovacion propia; asignacion vencida impide nuevas capturas y lecturas operativas');
 await c.query('rollback');open=false;assert.equal(await val('select exists(select 1 from tb_compensacion_evento where id=$1) v',[detection.id]),false);
 let applied=false;if(process.argv.includes('--apply')){await c.query('begin');open=true;await c.query(sql);await c.query('commit');open=false;applied=true;}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,applied,sqlHash:hash(sql),fixturesRolledBack:true,permissionsChanged:false,tests},null,2));console.log(JSON.stringify({passed:tests.length,applied,dir}));
}finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}})().catch(e=>{console.error(e.code||'ASSERT',e.message);process.exitCode=1;});
