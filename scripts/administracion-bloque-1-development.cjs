const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const {connection,root,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const sql=fs.readFileSync(path.join(root,'backend/backend_implementacion/94.compensaciones_administracion_accesos_dashboard.sql'),'utf8');
const val=async(q,p=[])=>(await c.query(q,p)).rows[0]?.v;
const claim=async(a)=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
const rpc=async(q,p=[])=>{await c.query('set local role authenticated');try{return await val(q,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(q,p=[])=>{await c.query('savepoint denied');let err;try{await rpc(q,p);}catch(e){err=e;}finally{await c.query('rollback to savepoint denied');await c.query('release savepoint denied');}assert.ok(err,'Debe denegar');};
const clone=async(table,seed,patch)=>{const cols=await val("select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute where attrelid=$1::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'",['public.'+table]);return(await c.query(`insert into public.${table}(${cols}) select ${cols} from jsonb_populate_record(null::public.${table},$1::jsonb) returning *`,[JSON.stringify({...seed,...patch})])).rows[0];};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));const dir=artifactDir('administracion-bloque-1-sql94'),tests=[];
 const users=(await c.query('select id,id_rol,username,auth_user_id,flag_super_admin from tb_usuario where auth_user_id is not null order by id')).rows,admin=users.find(x=>Number(x.id_rol)===1&&x.username==='administrador');assert.ok(admin);assert.equal(admin.flag_super_admin,false);
 const before=await val("select md5(string_agg(to_jsonb(p)::text,'|' order by p.id)) v from tb_permiso_usuario p");
 fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify((await c.query("select proname,pg_get_functiondef(oid) definicion,proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname in('f_get_compensacion_administracion_panel','f_get_tb_navegacion_x_usuario')")).rows,null,2));
 await c.query("begin;set local lock_timeout='10s';set local statement_timeout='30s'");open=true;await c.query(sql);
 const mes=await val("select date_trunc('month',now() at time zone 'America/Lima')::date::text v");
 for(const rol of [2,3,4,5,6]){const person=users.find(x=>Number(x.id_rol)===rol);if(person){await claim(person);await denied('select f_get_compensacion_administracion_panel($1) v',[mes]);}}
 await claim(admin);let panel=await rpc('select f_get_compensacion_administracion_panel($1) v',[mes]);assert.equal(panel.ambito,'GLOBAL');assert.ok(!JSON.stringify(panel).match(/total_pagar|total_pagado|sueldo_base|auth_user_id|password/));
 await denied('select f_get_compensacion_administracion_panel($1,null,null,0,20) v',[mes]);await denied('select f_get_compensacion_administracion_panel($1,null,null,1,500) v',[mes]);
 tests.push('Solo Administracion activa y Dashboard asignado; roles2/3/4/5/6 denegados; sin importes salariales ni datos de cuentas');
 const actorCol=await val('select id v from tb_compensacion_colaborador where id_usuario=$1',[admin.id]);
 const source=(await c.query('select * from tb_compensacion_evento order by id desc limit 1')).rows[0];assert.ok(source);
 const type=(await c.query("select * from tb_compensacion_evento_tipo where codigo='PROPUESTA_INNOVACION'")).rows[0];
 const collab=(await c.query('select c.id,u.id_rol,u.id_sucursal from tb_compensacion_colaborador c join tb_usuario u on u.id=c.id_usuario where u.id_rol=4 order by c.id limit 1')).rows[0];
 const token='ADMIN1-'+crypto.randomUUID(),day=mes.slice(0,8)+'02T15:00:00Z';
 const event=await clone('tb_compensacion_evento',source,{id_tipo_evento:type.id,id_penalidad_tipo:null,id_colaborador_beneficiario:collab.id,id_colaborador_responsable:null,id_sucursal_origen:collab.id_sucursal,
  fecha_evento:day,periodo_imputacion:mes,fuente:'MANUAL',clave_origen:token,titulo:token,estado_evento:'PENDIENTE',id_usuario_registra:admin.id,
  id_regla_aplicada:null,importe_aprobado:null,datos:{},criterios_validacion_snapshot:{}});
 panel=await rpc('select f_get_compensacion_administracion_panel($1,$2,4) v',[mes,collab.id_sucursal]);
 const row=panel.items.find(x=>x.tipo===type.nombre);assert.ok(row);assert.ok(Number(row.pendientes)>0);assert.ok(Number(row.otro_revisor)>0);
 assert.ok(panel.items.every(x=>x.rol===panel.catalogos.roles.find(x=>Number(x.id)===4).nombre));
 const last=await rpc('select f_get_compensacion_administracion_panel($1,null,null,1000,20) v',[mes]);assert.equal(last.items.length,0);
 assert.ok(panel.items.every(x=>String(x.destino).startsWith('/compensaciones/')));
 const unchanged=await val('select estado_evento v from tb_compensacion_evento where id=$1',[event.id]);assert.equal(unchanged,'PENDIENTE');
 tests.push('Pendientes agrupados por tipo/sede/rol, autor requiere otro revisor, filtrado y paginacion sin aprobar ni registrar desde consultas');
 // Sin permisos del modulo no devolver sus casos, ni siquiera como un contador indirecto.
 await c.query('savepoint restricted');await c.query('update tb_permiso_usuario set id_estado=2 where id_usuario=$1 and id_permiso_menu in(select id from tb_permiso_menu where ruta in(\'/compensaciones/otros-bonos/propuesta_innovacion\',\'/compensaciones/evidencias\',\'/compensaciones/liquidaciones\',\'/compensaciones/asistencia\'))',[admin.id]);
 panel=await rpc('select f_get_compensacion_administracion_panel($1) v',[mes]);assert.equal(panel.kpis.liquidaciones_pendientes,null);assert.equal(panel.kpis.correcciones_pendientes,null);assert.ok(!panel.items.some(x=>x.tipo===type.nombre));
 await c.query('rollback to savepoint restricted');await c.query('release savepoint restricted');
 await c.query('savepoint no_dashboard');await c.query("update tb_permiso_usuario set id_estado=2 where id_usuario=$1 and id_permiso_menu in(select id from tb_permiso_menu where ruta='/compensaciones/resumen')",[admin.id]);
 await denied('select f_get_compensacion_administracion_panel($1) v',[mes]);await c.query('rollback to savepoint no_dashboard');await c.query('release savepoint no_dashboard');
 tests.push('Retirar acceso oculta contador y tareas; retirar Dashboard deniega RPC incluso para rol Administrador');
 await c.query('rollback');open=false;assert.equal(await val('select exists(select 1 from tb_compensacion_evento where id=$1) v',[event.id]),false);
 assert.equal(await val("select md5(string_agg(to_jsonb(p)::text,'|' order by p.id)) v from tb_permiso_usuario p"),before);
 let applied=false;if(process.argv.includes('--apply')){await c.query('begin');open=true;await c.query(sql);await c.query('commit');open=false;applied=true;}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,applied,sqlHash:hash(sql),fixturesRolledBack:true,permissionsChanged:false,tests},null,2));console.log(JSON.stringify({passed:tests.length,applied,dir}));
}finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}})().catch(e=>{console.error(e.code||'ASSERT',e.message,e.where||'');process.exitCode=1;});
