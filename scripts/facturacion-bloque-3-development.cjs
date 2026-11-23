'use strict';
// Solo desarrollo. Identidad, jornadas, bonos y sueldos sinteticos siempre ROLLBACK.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path'),os=require('node:os'),crypto=require('node:crypto');
const {connection,root,artifactDir,hash}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const sql=fs.readFileSync(path.join(root,'backend/backend_implementacion/87.compensaciones_facturacion_bonos_consolidacion.sql'),'utf8'),tests=[],apply=process.argv.includes('--apply');
const val=async(s,p=[])=>(await c.query(s,p)).rows[0]?.v;
const claim=async a=>c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
const rpc=async(s,p=[])=>{await c.query('set local role authenticated');try{return await val(s,p);}finally{await c.query('reset role').catch(()=>{});}};
const denied=async(s,p=[])=>{await c.query('savepoint denial');let error;try{await rpc(s,p);}catch(e){error=e;}finally{await c.query('rollback to savepoint denial');await c.query('release savepoint denial');}assert.ok(error,'debe rechazar');};
const clone=async(table,seed,patch)=>{const fields=await val("select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute where attrelid=$1::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'",['public.'+table]);return (await c.query(`insert into public.${table}(${fields}) select ${fields} from jsonb_populate_record(null::public.${table},$1::jsonb) returning *`,[JSON.stringify({...seed,...patch})])).rows[0];};
(async()=>{let open=false;await c.connect();try{
 assert.ok((c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
 const dir=artifactDir('facturacion-bloque-3-sql87'),names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(m=>m[1]);
 fs.writeFileSync(path.join(dir,'funciones-antes.json'),JSON.stringify((await c.query("select proname,pg_get_functiondef(oid) definicion,proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows,null,2));
 await c.query("begin;set local lock_timeout='3s';set local statement_timeout='60s'");open=true;await c.query(sql);
 const date=await val("select (now() at time zone 'America/Lima')::date::text v"),month=date.slice(0,7)+'-01',token='FACT3-'+crypto.randomUUID().slice(0,8);
 const real=(await c.query('select * from tb_usuario where id_rol=5 and auth_user_id is not null order by id limit 1')).rows[0];assert.ok(real);
 const admin=(await c.query('select * from tb_usuario where id_rol=1 and auth_user_id is not null order by id limit 1')).rows[0];assert.ok(admin);
 const reviewer=await clone('tb_usuario',admin,{username:token.toLowerCase()+'-review',email:token.toLowerCase()+'-review@example.test',nombre:token+' revision',auth_user_id:crypto.randomUUID()});
 const user=await clone('tb_usuario',real,{username:token.toLowerCase(),email:token.toLowerCase()+'@example.test',nombre:token,auth_user_id:crypto.randomUUID()});
 const realCol=(await c.query('select * from tb_compensacion_colaborador where id_usuario=$1',[real.id])).rows[0];
 const person=await clone('tb_compensacion_colaborador',realCol,{id_usuario:user.id,numero_documento:String(94000000+crypto.randomInt(999999)),codigo_huellero:null,nombre_completo:token,fecha_ingreso:month,fecha_cese:null});
 const template=(await c.query('select * from tb_compensacion_asignacion where id_colaborador=$1 and fecha_inicio<=$2 and (fecha_fin is null or fecha_fin>=$2) order by fecha_inicio desc,id desc limit 1',[realCol.id,date])).rows[0];assert.ok(template);
 const assignment=await clone('tb_compensacion_asignacion',template,{id_colaborador:person.id,fecha_inicio:month,fecha_fin:null});
 for(const row of (await c.query('select * from tb_permiso_usuario where id_usuario=$1',[real.id])).rows)await clone('tb_permiso_usuario',row,{id_usuario:user.id});
 const period=await val('select id v from tb_compensacion_periodo where periodo=$1',[month]);assert.ok(period,'falta periodo de desarrollo');
 await claim(user);
 const innovationSql='select f_post_compensacion_atc_innovacion_registrar($1,$2,$3,$4,true) v';
 const innovationArgs=[date,token+' idea','Prueba de implementacion '+token,crypto.randomUUID()];
 const idea=await rpc(innovationSql,innovationArgs);assert.equal((await rpc(innovationSql,innovationArgs)).id,idea.id);
 await denied("select f_post_tb_compensacion_evento_resolver($1,'APROBADO',null,null,null) v",[idea.id]);
 await claim(admin);await rpc("select f_post_tb_compensacion_evento_resolver($1,'APROBADO','Idea aprobada, pendiente de aplicacion',null,null) v",[idea.id]);
 await claim(user);
 const details=(code,view='SEGUIMIENTO')=>rpc('select f_get_compensacion_mis_bonos_descuentos_detalle($1,$2,$3,1,100) v',[month,view,code]);
 const pendingIdea=await details('BONO_INNOVACION');assert.equal(pendingIdea.items.length,1);assert.equal(pendingIdea.items[0].estado,'EN_IMPLEMENTACION');assert.equal(pendingIdea.items[0].importe,null);
 tests.push('Innovacion de Facturacion atomica, propia, sin autoaprobacion y sin ingreso hasta implementacion');
 await claim(admin);
 const version=await val('select fecha_actualizacion::text v from tb_compensacion_evento where id=$1',[idea.id]);
 await rpc('select f_post_compensacion_innovacion_implementar($1,$2,$3,$4,$5) v',[idea.id,version,date,'https://example.com/'+token,'Implementacion demostrada '+token]);
 await claim(user);const earnedIdea=await details('BONO_INNOVACION');assert.equal(earnedIdea.items.length,1);assert.ok(Number(earnedIdea.items[0].importe)>0);
 const customerSeed=(await c.query('select * from tb_cliente order by id desc limit 1')).rows[0];
 const dni=String(92000000+crypto.randomInt(999999)),customer=await clone('tb_cliente',customerSeed,{numero_documento:dni,nombre:token,nombre_completo:token});
 const opSeed=(await c.query("select * from tb_operacion_proceso where tipo_servicio='EFECTIVIZACION' and id_cliente is not null order by id desc limit 1")).rows[0];
 const operation=await clone('tb_operacion_proceso',opSeed,{id_cliente:customer.id,dni_cliente:dni,nombre_cliente:token,tipo_servicio:'EFECTIVIZACION',tipo_flujo_pago_deuda:null,
   id_operacion_padre:null,id_operacion_match:null,nombre_estado:'PAGADO',fecha_registro:new Date(Date.now()-3600000).toISOString(),fecha_pagado:new Date().toISOString(),monto_deposito_cliente:1000,codigo_operacion_deposito_cliente:token,ruta_origen:'bcp',ruta_destino:'bcp',id_usuario:admin.id});
 const report=await rpc("select f_post_compensacion_facturacion_auditoria_guardar('DETECCION_ERROR_PAGO',$1,null,$2,$3,'MONTO',$4,null,$5) v",[dni,'https://example.com/'+token,token,operation.id,crypto.randomUUID()]);
 const pendingAudit=await details('BONO_DETECCION_ERROR_PAGO');assert.equal(pendingAudit.items[0].importe,null);
 await claim(admin);await rpc("select f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','Fuente y evidencia contrastadas') v",[report.id]);
 assert.equal(await val('select f_private_compensacion_facturacion_auditoria_vigente($1) v',[report.id]),true);
 await claim(user);let audit=await details('BONO_DETECCION_ERROR_PAGO');assert.equal(audit.items.length,1);const amount=Number(audit.items[0].importe);assert.ok(amount>0);
 await c.query('savepoint changed_source');
 await c.query("update tb_operacion_proceso set nombre_estado='ANULADO' where id=$1",[operation.id]);
 const held=await details('BONO_DETECCION_ERROR_PAGO');assert.equal(held.items.length,1);assert.equal(held.items[0].estado,'EN_REVISION');assert.equal(held.items[0].importe,null);
 const heldList=await rpc('select f_get_compensacion_facturacion_auditoria($1,$1,null,$2,1,20) v',[date,dni]);assert.equal(heldList.items[0].requiere_revision,true);assert.equal(Number(heldList.aprobado),0);
 const blocked=await val('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,person.id]);assert.ok(blocked.bloqueos.some(x=>x.codigo==='FACTURACION_AUDITORIA_EN_REVISION'));
 await claim(admin);await denied('select f_post_tb_compensacion_liquidacion_calcular($1,$2,null) v',[period,person.id]);
 const reportVersion=await val('select fecha_actualizacion::text v from tb_compensacion_evento where id=$1',[report.id]);
 await claim(user);await denied("select f_post_compensacion_facturacion_auditoria_reabrir($1,$2,'Caso propio') v",[report.id,reportVersion]);
 await claim(admin);await denied("select f_post_compensacion_facturacion_auditoria_reabrir($1,null,'Version ausente') v",[report.id]);
 const reopened=await rpc("select f_post_compensacion_facturacion_auditoria_reabrir($1,$2,'Fuente requiere revision') v",[report.id,reportVersion]);assert.equal(reopened.estado_evento,'PENDIENTE');assert.equal(reopened.importe_aprobado,null);
 await denied("select f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','Fuente aun anulada') v",[report.id]);
 await c.query('rollback to savepoint changed_source');await c.query('release savepoint changed_source');await claim(user);
 tests.push('Auditoria aprobada suma una sola vez; fuente anulada retiene el bono y bloquea consolidacion sin ocultar el caso');
 const refDni=String(91000000+crypto.randomInt(999999)),refCustomer=await clone('tb_cliente',customerSeed,{numero_documento:refDni,nombre:token+' referido',nombre_completo:token+' referido'});
 const bank=opSeed.id_banco_deposito_cliente??await val("select id v from tb_banco order by id limit 1");
 await claim(user);const referred=await rpc('select f_post_compensacion_referido_declaracion($1,$2,$3,$4,1000,$5) v',[refDni,token,crypto.randomUUID(),token,bank]);
 const refOp=await clone('tb_operacion_proceso',opSeed,{id_cliente:refCustomer.id,dni_cliente:refDni,nombre_cliente:token,tipo_servicio:'EFECTIVIZACION',tipo_flujo_pago_deuda:null,
   id_operacion_padre:null,id_operacion_match:null,nombre_estado:'PAGADO',fecha_registro:await val('select clock_timestamp() v'),fecha_pagado:await val('select clock_timestamp() v'),monto_deposito_cliente:1000,
   comision_servicio:1,resultado_comision_servicio:10,codigo_operacion_deposito_cliente:token+'-REF',ruta_origen:'bcp',ruta_destino:'bcp',id_usuario:admin.id});
 await denied("select f_post_compensacion_referido_validar($1,$2,'https://example.com/proof','No autoaprobar') v",[referred.id,refOp.id]);
 await claim(admin);await rpc("select f_post_compensacion_referido_validar($1,$2,'https://example.com/proof','Comision contrastada') v",[referred.id,refOp.id]);
 await claim(user);const commission=await details('COMISION_REFERIDO');assert.equal(commission.items.length,1);assert.ok(Number(commission.items[0].importe)>0);
 tests.push('Referido de Facturacion vincula efectivizacion pagada, requiere revisor independiente y aparece una sola vez en su comision');
 // Hechos sinteticos para comprobar el criterio confirmado, no decisiones sobre personas reales.
 const penalties=(await c.query("select p.* from f_private_compensacion_penalidades_fecha($1,$2) p where p.codigo in('FAC_UNIFORME','FAC_INDISCIPLINA') and p.id_cargo=$3",[assignment.id_plan,date,assignment.id_cargo])).rows;
 const incident=async(code,instant,state='APROBADO')=>{const pt=penalties.find(p=>p.codigo===code);assert.ok(pt);return val(`insert into tb_compensacion_evento(id_tipo_evento,id_colaborador_responsable,id_sucursal_responsable,id_penalidad_tipo,
 fecha_evento,periodo_imputacion,fuente,descripcion,datos,evidencia,estado_evento,importe_aprobado,id_usuario_registra,criterios_validacion_snapshot)
 select id,$1,$2,$3,$4,$5,'MANUAL',$6,jsonb_build_object('penalidad_tipo_snapshot',$7::jsonb),'[]',$8,0,$9,
 jsonb_build_object('codigo_penalidad',$10::text,'id_concepto_descuento',$11::bigint) from tb_compensacion_evento_tipo where codigo='REPORTE_PENALIDAD' returning id v`,[person.id,assignment.id_sucursal,pt.id,instant,month,token,JSON.stringify(pt),state,admin.id,code,pt.id_concepto_descuento]);};
 const first=await incident('FAC_UNIFORME',month+'T14:00:00Z');assert.equal(Number(await val('select f_private_compensacion_facturacion_descuento_incidente($1) v',[first])),0);
 const later=await incident('FAC_INDISCIPLINA',month+'T15:00:00Z');assert.equal(Number(await val('select f_private_compensacion_facturacion_descuento_incidente($1) v',[later])),Number(penalties.find(p=>p.codigo==='FAC_INDISCIPLINA').monto_referencia));
 const duplicate=await incident('FAC_UNIFORME',month+'T18:00:00Z');assert.equal(Number(await val('select f_private_compensacion_facturacion_descuento_incidente($1) v',[duplicate])),0);
 await c.query('delete from tb_compensacion_evento where id=any($1::bigint[])',[[first,later,duplicate]]);
 const lateDate=date;await c.query(`insert into tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario,entrada_programada,entrada_real,salida_programada,salida_real)
 values($1,$2,$3,'COMPLETO','MANUAL',$4,($3::date+time '09:00') at time zone 'America/Lima',($3::date+time '09:06') at time zone 'America/Lima',($3::date+time '18:00') at time zone 'America/Lima',($3::date+time '18:00') at time zone 'America/Lima')`,[person.id,assignment.id,lateDate,admin.id]);
 const afterLate=await incident('FAC_UNIFORME',date+'T16:00:00Z');assert.equal(Number(await val('select f_private_compensacion_facturacion_descuento_incidente($1) v',[afterLate])),Number(penalties.find(p=>p.codigo==='FAC_UNIFORME').monto_referencia));
 await c.query('delete from tb_compensacion_evento where id=$1',[afterLate]);await c.query('delete from tb_asistencia_jornada where id_colaborador=$1',[person.id]);
 const unresolved=await incident('FAC_UNIFORME',month+'T14:00:00Z','PENDIENTE');const withoutAntecedent=await incident('FAC_INDISCIPLINA',month+'T15:00:00Z');
 assert.equal(Number(await val('select f_private_compensacion_facturacion_descuento_incidente($1) v',[withoutAntecedent])),0);
 await c.query('delete from tb_compensacion_evento where id=any($1::bigint[])',[[unresolved,withoutAntecedent]]);
 tests.push('Primer hecho sin multa, posteriores con tarifa registrada, uniforme sin duplicado diario, tardanza previa del mismo dia y pendientes sin valor de antecedente');
 // Completar calendario sintetico del periodo para probar el circuito de liquidacion existente.
 await c.query(`insert into tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario,entrada_programada,entrada_real,salida_programada,salida_real)
 select $1,$2,d::date,'COMPLETO','MANUAL',$3,(d::date+time '09:00') at time zone 'America/Lima',(d::date+time '09:00') at time zone 'America/Lima',
 (d::date+time '18:00') at time zone 'America/Lima',(d::date+time '18:00') at time zone 'America/Lima'
 from generate_series($4::date,($4::date+interval '1 month - 1 day')::date,interval '1 day') d
 cross join lateral public.f_private_compensacion_jornada_fecha($5,d::date) h
 where extract(isodow from d)::smallint=any(h.dias_semana)
   and not(d::date=any(public.f_private_compensacion_calendario_asignacion($2,d::date)))`,[person.id,assignment.id,admin.id,month,assignment.id_jornada]);
 const preview=await val('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,person.id]);
 assert.equal(preview.detalles.filter(x=>String(x.id_evento)===String(report.id)).length,1);assert.equal(preview.detalles.filter(x=>String(x.id_evento)===String(idea.id)).length,1);
 assert.equal(preview.puede_calcular,true,JSON.stringify(preview.bloqueos.map(b=>b.codigo)));
 await claim(admin);const calculated=await rpc('select f_post_tb_compensacion_liquidacion_calcular($1,$2,$3) v',[period,person.id,token]);
 const liq=calculated.id??calculated.id_liquidacion;assert.ok(liq,'calculo sin identificador');
 await denied('select f_patch_tb_compensacion_liquidacion_aprobar($1,$2) v',[liq,token]);
 await c.query('savepoint changed_draft');
 await rpc("select f_post_compensacion_facturacion_auditoria_reabrir($1,$2,'Cambio posterior al calculo') v",[report.id,await val('select fecha_actualizacion::text v from tb_compensacion_evento where id=$1',[report.id])]);
 await claim(reviewer);await denied('select f_patch_tb_compensacion_liquidacion_aprobar($1,$2) v',[liq,token]);
 await c.query('rollback to savepoint changed_draft');await c.query('release savepoint changed_draft');
 await claim(reviewer);await rpc('select f_patch_tb_compensacion_liquidacion_aprobar($1,$2) v',[liq,token]);
 await claim(user);const dashboard=()=>rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[month]);
 const frozen=await dashboard();assert.equal(frozen.seguimiento_consolidado,true);assert.equal(frozen.estado_liquidacion,'APROBADA');
 await claim(reviewer);await denied("select f_post_compensacion_facturacion_auditoria_reabrir($1,$2,'No alterar consolidado') v",[report.id,await val('select fecha_actualizacion::text v from tb_compensacion_evento where id=$1',[report.id])]);await claim(user);
 const before=(await details('BONO_DETECCION_ERROR_PAGO','LIQUIDADO')).items[0].importe;
 await c.query("update tb_operacion_proceso set nombre_estado='ANULADO' where id=$1",[operation.id]);
 const after=(await details('BONO_DETECCION_ERROR_PAGO','LIQUIDADO')).items[0].importe;assert.equal(after,before);
 assert.equal((await details('BONO_DETECCION_ERROR_PAGO')).items[0].importe,before);
 await denied('select f_post_tb_compensacion_liquidacion_calcular($1,$2,null) v',[period,person.id]);
 tests.push('Calculo y aprobacion reales de liquidacion sintetica: sin duplicados y snapshots inmutables ante cambios posteriores de fuente');
 await claim(reviewer);await rpc("select f_post_tb_compensacion_pago($1,'TOTAL',1,now(),$2,'PRUEBA_ROLLBACK',null,'Prueba transaccional') v",[liq,token+'-P1']);
 await claim(user);assert.equal((await dashboard()).estado_liquidacion,'PAGO_PARCIAL');
 const balance=await val('select total_pagar-total_pagado v from tb_compensacion_liquidacion where id=$1',[liq]);
 await claim(reviewer);await rpc("select f_post_tb_compensacion_pago($1,'TOTAL',$2,now(),$3,'PRUEBA_ROLLBACK',null,'Prueba transaccional') v",[liq,balance,token+'-P2']);
 await claim(user);assert.equal((await dashboard()).estado_liquidacion,'PAGADA');
 const payment=await val('select id v from tb_compensacion_pago where id_liquidacion=$1 and referencia=$2',[liq,token+'-P2']);
 await denied("select f_post_tb_compensacion_pago_reversar($1,$2,'No autorizado') v",[payment,token+'-REV']);
 await claim(reviewer);await rpc("select f_post_tb_compensacion_pago_reversar($1,$2,'Reversa de prueba transaccional') v",[payment,token+'-REV']);
 await claim(user);assert.equal((await dashboard()).estado_liquidacion,'PAGO_PARCIAL');assert.equal((await details('BONO_DETECCION_ERROR_PAGO','LIQUIDADO')).items[0].importe,before);
 tests.push('Aprobacion por revisor distinto, bloqueo de calculo obsoleto, pago parcial/total y reversa autorizada con estado correcto e importe consolidado intacto; todo ROLLBACK');
 await denied('select f_get_tb_compensacion_liquidacion() v');await denied('select f_private_compensacion_facturacion_auditoria_vigente($1) v',[report.id]);
 await c.query('rollback');open=false;assert.equal(await val('select exists(select 1 from tb_usuario where id=$1) v',[user.id]),false);
 if(apply){await c.query("begin;set local statement_timeout='60s';set local lock_timeout='3s'");open=true;await c.query(sql);await c.query('commit');open=false;}
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,applied:apply,sqlHash:hash(sql),fixturesRolledBack:true,tests},null,2));
 tests.forEach(t=>console.log('PASS '+t));console.log(JSON.stringify({passed:tests.length,applied:apply,dir}));
 }finally{if(open)await c.query('rollback').catch(()=>{});await c.end();}
})().catch(e=>{console.error(e.code||'ASSERT',e.message);console.error(e.stack?.split('\n').filter(x=>x.includes('facturacion-bloque-3-development')).join('\n'));process.exitCode=1;});
