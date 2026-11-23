const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const {connection,root,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const file='backend/backend_implementacion/91.compensaciones_marketing_accesos_personales.sql',sql=fs.readFileSync(path.join(root,file),'utf8'),tests=[];
const val=async(s,p=[])=>(await c.query(s,p)).rows[0]?.v;
const claim=async a=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
const rpc=async(s,p=[])=>{await c.query('set local role authenticated');try{return await val(s,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(s,p=[])=>{await c.query('savepoint deny');let err;try{await rpc(s,p);}catch(e){err=e;}finally{await c.query('rollback to savepoint deny');await c.query('release savepoint deny');}assert.ok(err,'Debe denegar '+s);};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
 const dir=artifactDir('marketing-bloque-1-sql91'),names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(x=>x[1]);
 fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify((await c.query("select proname,pg_get_functiondef(oid) definicion,proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows,null,2));
 const permissionHash=()=>val("select md5(coalesce(string_agg(to_jsonb(p)::text,'|' order by p.id),'')) v from tb_permiso_usuario p");
 const before=await permissionHash();
 await c.query("begin;set local lock_timeout='3s';set local statement_timeout='45s'");open=true;await c.query(sql);
 const actors=(await c.query('select u.id,u.username,u.auth_user_id,u.id_rol,c.id colaborador from tb_usuario u join tb_compensacion_colaborador c on c.id_usuario=u.id where u.auth_user_id is not null and u.id_rol in(1,2,4,6) order by u.id')).rows;
 const actor=actors.find(x=>x.username==='marketing'&&Number(x.id_rol)===6),other=actors.find(x=>Number(x.id_rol)===4),admin=actors.find(x=>Number(x.id_rol)===1),pagos=actors.find(x=>x.username==='bcp_uno');assert.ok(actor&&other&&admin&&pagos);
 const date=await val("select (now() at time zone 'America/Lima')::date::text v"),month=date.slice(0,7)+'-01',token='MKT1-'+crypto.randomUUID();
 const assignment=await val("select a.id v from tb_compensacion_asignacion a join tb_estado e on e.id=a.id_estado and upper(btrim(e.nombre))='ACTIVO' where a.id_colaborador=$1 and $2::date between a.fecha_inicio and coalesce(a.fecha_fin,'infinity'::date) order by a.id desc limit 1",[actor.colaborador,date]);assert.ok(assignment);
 await claim(actor);const nav=await rpc('select f_get_tb_navegacion_x_usuario($1) v',[actor.id]);
 for(const route of ['/compensaciones/resumen','/compensaciones/asistencia'])assert.ok(nav.rutas_permitidas.includes(route));
 for(const route of nav.rutas_permitidas)assert.ok(await val('select f_private_compensacion_marketing_ruta_permitida($1) v',[route]),route);
 for(const route of ['/compensaciones/configuracion','/compensaciones/liquidaciones','/compensaciones/colaboradores','/compensaciones/referidos','/compensaciones/otros-bonos/alerta_temprana','/dashboard','/reportes/metricas-bancarias'])assert.ok(!nav.rutas_permitidas.includes(route));
 await denied('select f_get_tb_navegacion_x_usuario($1) v',[admin.id]);
 tests.push('Navegacion propia por permiso exacto; sin administracion, reportes globales ni capturas posteriores');
 const own=await rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);
 assert.equal(own.cargo_actual.codigo,'DISENO_MARKETING');assert.equal(own.conceptos.length,9);
 for(const warning of own.advertencias??[])if(warning.codigo==='ASISTENCIA_INCOMPLETA')assert.equal(warning.mensaje,'Faltan jornadas de asistencia consolidadas para este periodo.');
 assert.deepEqual(own.conceptos.map(x=>x.codigo).sort(),['BONO_PUNTUALIDAD','BONO_VIDEO_VIRAL','BONO_INNOVACION','BONO_RECUPERACION','COMISION_ALERTA_TEMPRANA','COMISION_REFERIDO','COMISION_TIKTOK_LIVE','MKT_UNIFORME','MKT_INDISCIPLINA'].sort());
 for(const forbidden of ['BONO_LIDERAZGO','BONO_META_AREA','COMISION_REGISTRO_EFECTIVIZACION'])await denied("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,$2,1,20) v",[month,forbidden]);
 await denied('select f_private_compensacion_marketing_perfil($1) v',[actor.colaborador]);
 await denied('select f_private_compensacion_mis_bonos_datos($1,$2) v',[month,'SEGUIMIENTO']);
 await denied('select f_get_tb_compensacion_liquidacion() v');
 await denied('select f_get_tb_compensacion_colaborador() v');
 for(const resource of ['CONFIGURACION','CIERRES','REPORTES','INCIDENCIAS','AUDITORIA','REFERIDOS','BONO:TIKTOK_LIVE','BONO:VIDEO_VIRAL'])await denied("select f_private_compensacion_contexto($1,'CONSULTAR') v",[resource]);
 tests.push('Catalogo de nueve conceptos Marketing, cargo vigente, sin conceptos ATC/Pagos ni lectura de salarios o helpers privados');
 const journals=[];
 for(const person of [actor,other]){
  const a=await val("select id v from tb_compensacion_asignacion where id_colaborador=$1 and $2::date between fecha_inicio and coalesce(fecha_fin,'infinity'::date) order by id desc limit 1",[person.colaborador,date]);
  journals.push(await val("insert into tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario) values($1,$2,$3,'PENDIENTE','MANUAL',$4) on conflict(id_colaborador,fecha) do update set observacion='MKT1 ROLLBACK' returning id v",[person.colaborador,a,date,admin.id]));
 }
 const panel=await rpc('select f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1,p_tamano_pagina:=100) v',[date]);
 assert.equal(panel.cabecera.alcance,'PROPIO');assert.equal(panel.items.length,1);assert.equal(String(panel.items[0].id_colaborador),String(actor.colaborador));
 await denied('select f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1,p_id_colaborador:=$2) v',[date,other.colaborador]);
 await denied('select f_get_tb_asistencia_carga() v');
 await c.query("delete from tb_asistencia_solicitud where id_jornada=$1 and estado_solicitud='PENDIENTE'",[journals[0]]);
 const request=await rpc("select f_post_tb_asistencia_solicitud($1,'{\"observacion\":\"MKT1 prueba\"}'::jsonb,'Correccion sintetica Marketing') v",[journals[0]]);assert.ok(request.id);
 const requests=await rpc('select f_get_tb_asistencia_solicitud(p_fecha_desde:=$1,p_fecha_hasta:=$1) v',[date]);assert.ok(requests.items.every(x=>!x.puede_resolver));
 await denied("select f_post_tb_asistencia_solicitud_resolver($1,'APROBADA','Intento propio') v",[request.id]);
 await denied("select f_post_tb_asistencia_solicitud($1,'{\"observacion\":\"Ajena\"}'::jsonb,'No autorizado') v",[journals[1]]);
 tests.push('Asistencia y agregados propios; solicitud de correccion, sin cargas, correccion ajena ni autoaprobacion');
 await c.query('savepoint profile');await c.query('update tb_compensacion_asignacion set fecha_inicio=$1::date-2,fecha_fin=$1::date-1 where id=$2',[date,assignment]);
 await denied("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);
 await denied('select f_get_tb_asistencia_panel(p_fecha_desde:=$1,p_fecha_hasta:=$1) v',[date]);
 await c.query('rollback to savepoint profile');await c.query('release savepoint profile');
 await c.query('savepoint cargo');await c.query("update tb_compensacion_asignacion set id_cargo=(select id from tb_compensacion_cargo where codigo='ATENCION_CLIENTE') where id=$1",[assignment]);
 await denied("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);
 await c.query('rollback to savepoint cargo');await c.query('release savepoint cargo');
 await c.query('savepoint permission');await c.query("update tb_permiso_usuario set id_estado=(select id from tb_estado where upper(btrim(nombre))='INACTIVO' limit 1) where id_usuario=$1 and id_permiso_menu in(select id from tb_permiso_menu where ruta='/compensaciones/resumen')",[actor.id]);
 await denied("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);
 await c.query('rollback to savepoint permission');await c.query('release savepoint permission');
 tests.push('Cargo incorrecto/vencido y permiso revocado deniegan lectura aun con sesion previa');
 const period=await val('select id v from tb_compensacion_periodo where periodo=$1',[month]);assert.ok(period);
 assert.equal(Number(await val("select count(*) v from tb_compensacion_liquidacion where id_colaborador=$1 and id_periodo=$2 and estado_liquidacion not in('ANULADA','REEMPLAZADA')",[actor.colaborador,period])),0);
 const liq=await val(`insert into tb_compensacion_liquidacion(id_periodo,id_colaborador,numero_calculo,estado_liquidacion,colaborador_snapshot,total_bonos,total_pagar,fecha_calculo,fecha_aprobacion,id_usuario_calcula)
 values($1,$2,1,'APROBADA','{}',50,50,now(),now(),$3) returning id v`,[period,actor.colaborador,admin.id]);
 await c.query(`insert into tb_compensacion_liquidacion_detalle(id_liquidacion,id_concepto,tipo_origen,clave_origen,concepto_codigo_snapshot,concepto_nombre_snapshot,categoria_snapshot,naturaleza_snapshot,importe,datos_origen_snapshot)
 select $1,id,'MANUAL',$2,codigo,nombre,categoria,naturaleza,50,'{"nombre_cliente":"NO_EXPONER","dni_cliente":"99999999","sueldo":999999}' from tb_compensacion_concepto where codigo='BONO_PUNTUALIDAD'`,[liq,token]);
 const detail=()=>rpc("select f_get_compensacion_mis_bonos_descuentos_detalle($1,'LIQUIDADO','BONO_PUNTUALIDAD',1,20) v",[month]);
 const frozen=await detail();assert.equal(frozen.items.length,1);assert.equal(Number(frozen.items[0].importe),50);assert.equal(frozen.items[0].documento,null);assert.ok(!JSON.stringify(frozen).includes('NO_EXPONER'));
 const consolidated=await rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);assert.equal(consolidated.seguimiento_consolidado,true);
 assert.equal(Number(consolidated.items.find(x=>x.codigo==='BONO_PUNTUALIDAD').importe),50);
 await c.query("update tb_compensacion_asignacion set observacion='Cambio posterior sintetico' where id=$1",[assignment]);assert.deepEqual(await detail(),frozen);
 tests.push('Liquidado y seguimiento consolidado leen snapshot propio, ocultan datos internos y no recalculan importes aprobados');
 for(const [person,code] of [[other,'COMISION_LLAMADA'],[pagos,'BONO_CUADRE_PERFECTO']]){
  await claim(person);const data=await rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);assert.ok(data.conceptos.some(x=>x.codigo===code));
 }
 await c.query('rollback');open=false;assert.equal(await val('select exists(select 1 from tb_asistencia_solicitud where id=$1) v',[request.id]),false);assert.equal(await permissionHash(),before);
 tests.push('Contratos ATC/Pagos conservados; solicitudes, liquidacion y cambios de prueba revertidos; permisos intactos');
 let applied=false;if(process.argv.includes('--apply')){await c.query('begin');open=true;await c.query(sql);await c.query('commit');open=false;applied=true;assert.equal(await permissionHash(),before);}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,applied,sqlHash:hash(sql),fixturesRolledBack:true,permissionsChanged:false,tests},null,2));console.log(JSON.stringify({passed:tests.length,applied,dir}));
}finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}})().catch(e=>{console.error(e.code||'ASSERT',e.message,e.where||'');process.exitCode=1;});
