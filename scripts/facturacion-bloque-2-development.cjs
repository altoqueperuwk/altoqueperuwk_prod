'use strict';
// Desarrollo exclusivamente; fixtures siempre ROLLBACK. --apply instala solo SQL86 tras el preflight.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const {connection,root,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const sql=fs.readFileSync(path.join(root,'backend/backend_implementacion/86.compensaciones_facturacion_auditoria_operativa.sql'),'utf8'),tests=[],apply=process.argv.includes('--apply');
const val=async(s,p=[])=>(await c.query(s,p)).rows[0]?.v;
const claim=async a=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
const rpc=async(s,p=[])=>{await c.query('set local role authenticated');try{return await val(s,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(s,p=[])=>{await c.query('savepoint denial');let error;try{await rpc(s,p);}catch(e){error=e;}finally{await c.query('rollback to savepoint denial');await c.query('release savepoint denial');}assert.ok(error,'el servidor debe rechazar');};
const clone=async(table,seed,patch)=>{
 const fields=await val("select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute where attrelid=$1::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'",['public.'+table]);
 return (await c.query(`insert into public.${table}(${fields}) select ${fields} from jsonb_populate_record(null::public.${table},$1::jsonb) returning *`,[JSON.stringify({...seed,...patch})])).rows[0];
};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
 const dir=artifactDir('facturacion-bloque-2-sql86'),names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(m=>m[1]);
 fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify((await c.query("select proname,pg_get_functiondef(oid) definicion,proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows,null,2));
 await c.query("begin;set local lock_timeout='3s';set local statement_timeout='45s'");open=true;await c.query(sql);
 const actors=(await c.query(`select u.id,u.auth_user_id,u.id_rol,c.id colaborador from tb_usuario u join tb_compensacion_colaborador c on c.id_usuario=u.id
   where u.id_rol in(1,3,4,5) and u.auth_user_id is not null order by u.id`)).rows;
 const fact=actors.find(a=>Number(a.id_rol)===5),admin=actors.find(a=>Number(a.id_rol)===1),member=actors.find(a=>Number(a.id_rol)===4);assert.ok(fact&&admin&&member);
 const date=await val("select (now() at time zone 'America/Lima')::date::text v"),payroll=await val('select count(*)::int v from tb_compensacion_liquidacion');
 await claim(fact);const nav=await rpc('select f_get_tb_navegacion_x_usuario($1) v',[fact.id]);
 const allowed=nav.rutas_permitidas.find(x=>/^\/operaciones\/(bcp|bbva|interbank|scotiabank|banbif)$/.test(x));assert.ok(allowed,'falta ruta operativa de lectura autorizada');
 const route=allowed.split('/').at(-1),hidden=route==='bcp'?'bbva':'bcp';
 // Retiro temporal de un permiso para probar la existencia global sin exponer la operacion.
 await c.query(`update tb_permiso_usuario set id_estado=(select id from tb_estado where upper(btrim(nombre))='INACTIVO' order by id limit 1)
   where id_usuario=$1 and id_permiso_menu in(select id from tb_permiso_menu where ruta=$2)`,[fact.id,'/operaciones/'+hidden]);
 const customerSeed=(await c.query('select * from tb_cliente order by id desc limit 1')).rows[0];
 const operationSeed=(await c.query("select * from tb_operacion_proceso where tipo_servicio='EFECTIVIZACION' and id_cliente is not null order by id desc limit 1")).rows[0];assert.ok(customerSeed&&operationSeed);
 const dni=String(96000000+crypto.randomInt(999999)),token='FACT2-'+crypto.randomUUID().slice(0,10);
 const customer=await clone('tb_cliente',customerSeed,{numero_documento:dni,nombre:token,nombre_completo:token});
 const operation=async(code,patch={})=>clone('tb_operacion_proceso',operationSeed,{id_cliente:customer.id,dni_cliente:dni,nombre_cliente:token,id_usuario:admin.id,
   id_operacion_padre:null,id_operacion_match:null,tipo_servicio:'EFECTIVIZACION',tipo_flujo_pago_deuda:null,ruta_origen:route,ruta_destino:route,
   nombre_estado:'PENDIENTE',fecha_registro:await val("select clock_timestamp()-interval '1 hour' v"),fecha_pagado:null,
   monto_deposito_cliente:1000,codigo_operacion_deposito_cliente:code,...patch});
 const visible=await operation(token+'-VISIBLE'),invisible=await operation(token+'-HIDDEN',{ruta_origen:hidden,ruta_destino:hidden});
 const debt=await operation(token+'-DEBT',{tipo_servicio:'PAGO_DEUDA',tipo_flujo_pago_deuda:'SOLICITUD',ruta_origen:'pagodeuda',ruta_destino:'pagodeuda',nombre_estado:'PAGADO',fecha_pagado:new Date().toISOString()});
 // La prueba de fuentes usa una ruta ya autorizada; no concede Pago Deuda si no existe.
 const debtRoute=nav.rutas_permitidas.includes('/operaciones/pagodeuda');
 const leaf=await operation(token+'-BANK',{id_operacion_padre:debt.id,tipo_servicio:'PAGO_DEUDA',tipo_flujo_pago_deuda:'BANCO',ruta_origen:'pagodeuda',ruta_destino:'pagodeuda',nombre_estado:'PAGADO',fecha_pagado:new Date().toISOString(),resultado_comision_servicio:12});
 const returned=await operation(token+'-RETURN',{id_operacion_padre:debt.id,tipo_servicio:'PAGO_DEUDA',tipo_flujo_pago_deuda:'RETORNO',ruta_origen:'pagodeuda',ruta_destino:'pagodeuda'});
 const sources=await rpc('select f_get_compensacion_facturacion_auditoria_operaciones($1) v',[dni]);
 assert.ok(sources.items.some(x=>String(x.id)===String(visible.id)));assert.ok(sources.items.some(x=>String(x.id)===String(invisible.id)));
 assert.ok(!sources.items.some(x=>[String(debt.id),String(returned.id)].includes(String(x.id))));
 const debtItem=sources.items.find(x=>String(x.id)===String(leaf.id));assert.ok(debtItem);assert.equal(debtItem.pagada,false);
 await c.query('savepoint audit_access');
 await c.query(`update tb_permiso_usuario set id_estado=(select id from tb_estado where upper(btrim(nombre))='INACTIVO' order by id limit 1)
   where id_usuario=$1 and id_permiso_menu in(select id from tb_permiso_menu where ruta='/compensaciones/auditoria-activa')`,[fact.id]);
 await denied('select f_get_compensacion_facturacion_auditoria_operaciones($1) v',[dni]);await c.query('rollback to savepoint audit_access');await c.query('release savepoint audit_access');
 tests.push('Consulta funcional por DNI exige permiso de Auditoria; no concede banca; Pago Deuda excluye solicitud/retorno y no declara pago sin comision');
 const query='select f_post_compensacion_facturacion_auditoria_guardar($1,$2,$3,$4,$5,$6,$7,$8,$9) v';
 const args=(type,code=null,op=null,id=null,key=crypto.randomUUID())=>[type,dni,code,'https://example.com/'+token,token,type==='DETECCION_ERROR_PAGO'?'MONTO':null,op,id,key];
 const initial=args('DETECCION_ERROR_PAGO',null,visible.id),report=await rpc(query,initial),retry=await rpc(query,initial);assert.equal(report.id,retry.id);assert.equal(report.estado_evento,'PENDIENTE');assert.equal(report.importe_aprobado,null);
 await denied(query,args('DETECCION_ERROR_PAGO',null,visible.id));
 await claim(member);await denied(query,args('DETECCION_ERROR_PAGO',null,invisible.id));await claim(fact);
 await denied("select f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','No autoaprobar') v",[report.id]);
 tests.push('Deteccion atomica con clave estable, sin doble expediente por operacion, sin autoaprobacion ni acceso de otro rol');
 await c.query("update tb_operacion_proceso set nombre_estado='PAGADO',fecha_pagado=clock_timestamp() where id=$1",[visible.id]);
 const live=await rpc('select f_get_compensacion_facturacion_auditoria($1,$1,null,$2,1,20) v',[date,dni]);
 assert.equal(live.items[0].operacion_actual.pagada,true);assert.equal(live.items[0].datos.operacion.pagada,false);
 await c.query("update tb_operacion_proceso set nombre_estado='PENDIENTE',fecha_pagado=null where id=$1",[visible.id]);
 const reversed=await rpc('select f_get_compensacion_facturacion_auditoria($1,$1,null,$2,1,20) v',[date,dni]);assert.equal(reversed.items[0].operacion_actual.pagada,false);
 tests.push('Listado muestra pago y reversa actuales conservando la evidencia declarada antes del pago');
 await denied(query,args('OPERACION_EXTRA',token+'-HIDDEN'));
 const external=token+'-NEW',extraArgs=args('OPERACION_EXTRA',external),extra=await rpc(query,extraArgs);assert.equal((await rpc(query,extraArgs)).id,extra.id);
 const matching=await operation(external,{fecha_registro:await val('select clock_timestamp() v')});
 await rpc(query,args('OPERACION_EXTRA',external,matching.id,extra.id));
 await claim(admin);await denied(query,args('OPERACION_EXTRA',token+'-ADMIN'));
 const prior=await operation(external,{ruta_origen:hidden,ruta_destino:hidden});
 await denied("select f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','Revalidar fuente') v",[extra.id]);
 await c.query("update tb_operacion_proceso set nombre_estado='ANULADO' where id=$1",[prior.id]);
 await rpc("select f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','Operacion y sustento verificados') v",[extra.id]);
 await rpc("select f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','Error contrastado') v",[report.id]);
 await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO','Atajo generico',null,1) v",[report.id]);
 tests.push('Operacion Extra rechaza codigos existentes incluso en ruta bancaria no asignada; regularizacion conserva reporte y revision administrativa independiente');
 await claim(member);await denied('select f_get_compensacion_facturacion_auditoria_contexto() v');
 await claim(fact);await denied(query,args('DETECCION_ERROR_PAGO',null,visible.id,report.id));
 const catalogue=await rpc('select f_get_tb_compensacion_incidencia_catalogo(p_fecha_evento:=$1,p_id_colaborador_responsable:=$2) v',[date,member.colaborador]);
 assert.ok(catalogue.penalidades.every(p=>!/(UNIFORME|INDISCIPLINA|FAC_ERROR)/.test(p.codigo)));
 const penalty=catalogue.penalidades.find(p=>p.codigo==='ATC_ERROR_DATOS'),type=catalogue.tipos.find(t=>t.codigo==='REPORTE_PENALIDAD');assert.ok(penalty&&type);
 const incidentQuery='select f_post_tb_compensacion_incidencia($1,$2,$3,clock_timestamp(),$4,null,null,$5,$6) v';
 const incidentArgs=[type.id,penalty.id,member.colaborador,token,JSON.stringify([{tipo:'ENLACE',url:'https://example.com/'+token}]),JSON.stringify([{tipo_referencia:'OPERACION',id_operacion:visible.id}])];
 await denied(incidentQuery,[...incidentArgs.slice(0,5),'[]']);
 await denied(incidentQuery,[...incidentArgs.slice(0,5),JSON.stringify([{tipo_referencia:'OPERACION',id_operacion:visible.id},{tipo_referencia:'CLIENTE',id_cliente:customer.id,identificador_externo:'00000000'}])]);
 const incident=await rpc(incidentQuery,incidentArgs);assert.ok(incident.id);
 await rpc("select f_post_tb_compensacion_incidencia_enviar($1,'Hallazgo operativo') v",[incident.id]);
 await denied(incidentQuery,incidentArgs);
 await denied("select f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','No autoaprobar') v",[incident.id]);
 tests.push('Catalogo operativo excluye supervision laboral y sanciones gerenciales; requiere fuente, conserva un expediente y no autoriza descuentos propios');
 const final=await rpc('select f_get_compensacion_facturacion_auditoria($1,$1,null,$2,1,20) v',[date,dni]);assert.equal(final.total,2);
 await denied('select f_get_compensacion_facturacion_auditoria($1,$1,null,null,0,20) v',[date]);
 assert.equal(await val('select count(*)::int v from tb_compensacion_liquidacion'),payroll);
 await c.query('rollback');open=false;assert.equal(await val('select exists(select 1 from tb_cliente where id=$1) v',[customer.id]),false);
 if(apply){await c.query("begin;set local lock_timeout='3s';set local statement_timeout='45s'");open=true;await c.query(sql);await c.query('commit');open=false;}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,applied:apply,sqlHash:hash(sql),fixturesRolledBack:true,debtBankMenuAssigned:debtRoute,debtAuditVerified:true,tests},null,2));
 tests.forEach(t=>console.log('PASS '+t));console.log(JSON.stringify({passed:tests.length,applied:apply,dir}));
 }finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}
})().catch(e=>{console.error(e.code||'ASSERT',e.message);process.exitCode=1;});
