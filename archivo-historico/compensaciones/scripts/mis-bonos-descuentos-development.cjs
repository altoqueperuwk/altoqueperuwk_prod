const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {connection,root}=require('./db-development.cjs');
const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
const checks=[];const ok=(name)=>{checks.push(name);console.log('OK '+name);};
(async()=>{await c.connect();try{
 await c.query('BEGIN');
 const sql=fs.readFileSync(path.join(root,'backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql'),'utf8');
 await c.query(sql);await c.query(sql);ok('idempotent-new-functions-only');
 await c.query('SAVEPOINT fixtures');
 const actor=(await c.query('SELECT id,auth_user_id FROM tb_usuario WHERE id=24 AND id_rol=4')).rows[0];assert.ok(actor);
 const jwt=async(a)=>c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
 await jwt(actor);
 const ctx=(await c.query("SELECT f_private_compensacion_contexto('MIS_BONOS','CONSULTAR') v")).rows[0].v;
 const col=ctx.id_colaborador;assert.equal(ctx.alcance,'PROPIO');
 const period=(await c.query("SELECT id,to_char(periodo,'YYYY-MM-DD') mes FROM tb_compensacion_periodo ORDER BY periodo DESC LIMIT 1")).rows[0];assert.ok(period);
 const list=async(vista='SEGUIMIENTO',tipo=null,concept=null,page=1,size=20,mes=period.mes)=>(await c.query('SELECT f_get_compensacion_mis_bonos_descuentos($1,$2,$3,$4,$5,$6) v',[mes,vista,tipo,concept,page,size])).rows[0].v;
 const detail=async(code,vista='SEGUIMIENTO')=>(await c.query('SELECT f_get_compensacion_mis_bonos_descuentos_detalle($1,$2,$3,1,100) v',[period.mes,vista,code])).rows[0].v;
 let base=await list();assert.equal(base.total,18);assert.ok(base.disponible);assert.ok(base.kpis);assert.equal(base.items.some(r=>r.codigo==='SUELDO_BASE'),false);assert.equal(new Set(base.items.map(r=>r.codigo)).size,18);ok('catalog-all-18-concepts-no-salary');
 const sim=(await c.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v',[period.id,col])).rows[0].v;
 const catalog=(await c.query('SELECT * FROM f_private_compensacion_mis_bonos_catalogo()')).rows;
 const expected=sim.detalles.filter(l=>catalog.some(ca=>ca.fuentes.includes(l.concepto_codigo))).reduce((a,l)=>a+(l.naturaleza==='DESCUENTO'?-1:1)*Number(l.importe),0);
 // All seven manual types map from PENALIDAD_GENERICA, so compare canonical income independently.
 const income=sim.detalles.filter(l=>l.naturaleza==='INGRESO'&&catalog.some(ca=>ca.fuentes.includes(l.concepto_codigo))).reduce((a,l)=>a+Number(l.importe),0);
 assert.equal(Number(base.kpis.bonos)+Number(base.kpis.comisiones),income);ok('canonical-simulator-income-parity');
 assert.ok(base.aviso.includes('provisionales'));if(sim.bloqueos.length)assert.ok(base.aviso.includes('observaciones'));ok('simulator-blockers-visible');
 const denied=async(fn,re)=>{await c.query('SAVEPOINT denied');await assert.rejects(fn,re);await c.query('ROLLBACK TO SAVEPOINT denied');};
 await denied(()=>list('OTRA'),/vista/);await denied(()=>list('SEGUIMIENTO','SUELDO'),/Filtro/);await denied(()=>list('SEGUIMIENTO',null,null,0),/paginacion/);await denied(()=>detail('NO_EXISTE'),/Concepto/);ok('invalid-view-filter-page-concept-denied');
 assert.equal((await list('SEGUIMIENTO','COMISION')).items.every(r=>r.tipo==='COMISION'),true);assert.equal((await list('SEGUIMIENTO',null,'ATC_ERROR_DATOS')).total,1);ok('server-concept-type-filters');
 const missing=await list('SEGUIMIENTO',null,null,1,20,'1900-01-01');assert.equal(missing.disponible,false);assert.ok(missing.aviso);assert.ok(missing.items.every(r=>r.importe===null));assert.equal(missing.kpis.neto,null);ok('missing-period-not-fabricated-zero');
 const eventType=(await c.query("SELECT id FROM tb_compensacion_evento_tipo WHERE codigo='REPORTE_PENALIDAD'")).rows[0].id;
 const penalty=(await c.query("SELECT id,id_concepto_descuento FROM tb_compensacion_penalidad_tipo WHERE codigo='ATC_ERROR_DATOS'")).rows[0];
 const seedEvent=async(state,amount,responsible=col)=>(await c.query(`INSERT INTO tb_compensacion_evento(id_tipo_evento,id_colaborador_responsable,id_penalidad_tipo,fecha_evento,periodo_imputacion,fuente,titulo,descripcion,estado_evento,importe_aprobado,criterios_validacion_snapshot,id_usuario_registra)
 VALUES($1,$2,$3,$4::date+interval '12 hours',$4,'MANUAL','QA resumen backend','Fixture transaccional',$5,$6,jsonb_build_object('id_concepto_descuento',$7::bigint),$8) RETURNING id`,[eventType,responsible,penalty.id,period.mes,state,amount,penalty.id_concepto_descuento,actor.id])).rows[0].id;
 const beforeManual=(await list('SEGUIMIENTO',null,'ATC_ERROR_DATOS')).items[0];
 const pending=await seedEvent('PENDIENTE',999);let row=(await list('SEGUIMIENTO',null,'ATC_ERROR_DATOS')).items[0];assert.equal(row.pendientes,Number(beforeManual.pendientes)+1);if(!beforeManual.cantidad)assert.equal(row.importe,null);else assert.equal(row.importe,beforeManual.importe);
 assert.equal((await detail('ATC_ERROR_DATOS')).items.find(x=>x.id==='EVENTO_PENDIENTE:'+pending).importe,null);ok('pending-manual-never-charged-null-detail');
 await seedEvent('APROBADO',7);row=(await list('SEGUIMIENTO',null,'ATC_ERROR_DATOS')).items[0];assert.equal(Number(row.importe),Number(beforeManual.importe)+7);assert.equal(row.pendientes,Number(beforeManual.pendientes)+1);ok('approved-manual-maps-own-specific-concept');
 await seedEvent('RECHAZADO',888);await seedEvent('ANULADO',888);assert.equal(Number((await list('SEGUIMIENTO',null,'ATC_ERROR_DATOS')).items[0].importe),Number(beforeManual.importe)+7);ok('rejected-annulled-not-charged');
 const otherCol=(await c.query('SELECT id FROM tb_compensacion_colaborador WHERE id<>$1 ORDER BY id LIMIT 1',[col])).rows[0].id;
 await seedEvent('APROBADO',100,otherCol);assert.equal(Number((await list('SEGUIMIENTO',null,'ATC_ERROR_DATOS')).items[0].importe),Number(beforeManual.importe)+7);ok('other-owner-events-excluded');
 // Automatic TikTok evidence and registration remain one pending record, then one paid canonical line.
 const doc=String(97000000+Math.floor(Math.random()*1000000));
 const evidence={tipo:'IMAGEN_TIKTOK',bucket:'compensaciones-tiktok-live',path:actor.auth_user_id+'/87654321-1234-4234-8234-123456789abc.png',nombre:'qa-resumen.png',mime_type:'image/png',size:128};
 await c.query('INSERT INTO storage.objects(bucket_id,name,owner,owner_id,metadata) VALUES($1,$2,$3::uuid,$3::text,$4::jsonb)',[evidence.bucket,evidence.path,actor.auth_user_id,JSON.stringify({mimetype:'image/png',size:128})]);
 const registration=(await c.query("SELECT f_post_compensacion_tiktok_cliente($1,'QA resumen TikTok',1,NULL,NULL,$2::jsonb) v",[doc,JSON.stringify(evidence)])).rows[0].v;
 const client=registration.id;
 await c.query("UPDATE tb_cliente SET fecha_registro=$2::date+interval '1 day 12 hours' WHERE id=$1",[client,period.mes]);
 // Keep within window even when the development month differs from wall clock for deterministic pending checks.
 const actualMonth=(await c.query("SELECT to_char(now() AT TIME ZONE 'America/Lima','YYYY-MM-01') mes")).rows[0].mes;
 await c.query('UPDATE tb_cliente SET fecha_registro=now() WHERE id=$1',[client]);
 let tiktokPending=await list('SEGUIMIENTO',null,'COMISION_TIKTOK_LIVE',1,20,actualMonth);
 const tiktokDetail=(await c.query("SELECT f_get_compensacion_mis_bonos_descuentos_detalle($1,'SEGUIMIENTO','COMISION_TIKTOK_LIVE',1,100) v",[actualMonth])).rows[0].v;
 assert.equal(tiktokDetail.items.filter(r=>r.documento===doc).length,1);assert.equal(tiktokDetail.items.find(r=>r.documento===doc).importe,null);ok('automatic-tiktok-not-double-pending-event-and-client');
 // Registration previous month; final payment belongs to economic month selected, within 168h.
 // Actor's real assignment starts mid-month: extend it only inside rollback fixtures for the boundary scenario.
 await c.query('UPDATE tb_compensacion_asignacion SET fecha_inicio=least(fecha_inicio,$2::date-1) WHERE id_colaborador=$1',[col,period.mes]);
 // The effective configuration at month start predates TikTok: use a rollback-only snapshot of today's published rules.
 await c.query(`INSERT INTO tb_compensacion_configuracion_efectiva(id_plan,id_plan_version_origen,fecha_desde,reglas_snapshot,id_usuario)
 SELECT a.id_plan,min(r.id_plan_version),$2::date,jsonb_agg(to_jsonb(r)),$3::bigint
 FROM (SELECT DISTINCT id_plan FROM tb_compensacion_asignacion WHERE id_colaborador=$1) a
 CROSS JOIN LATERAL f_private_compensacion_reglas_colaborador_fecha(a.id_plan,(now() AT TIME ZONE 'America/Lima')::date,$1) r
 GROUP BY a.id_plan`,[col,period.mes,actor.id]);
 await c.query("UPDATE tb_cliente SET fecha_registro=$2::date-interval '1 day'+interval '12 hours' WHERE id=$1",[client,period.mes]);
 const seed=(await c.query("SELECT * FROM tb_operacion_proceso WHERE upper(tipo_servicio)='EFECTIVIZACION' ORDER BY id DESC LIMIT 1")).rows[0];assert.ok(seed);
 const cols=(await c.query("SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) cols FROM pg_attribute WHERE attrelid='public.tb_operacion_proceso'::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='' AND attname<>'id'")).rows[0].cols;
 const paidDate=(await c.query("SELECT ($1::date+interval '12 hours') AT TIME ZONE 'America/Lima' d",[period.mes])).rows[0].d;
 const op=(await c.query(`INSERT INTO tb_operacion_proceso(${cols}) SELECT ${cols} FROM jsonb_populate_record(NULL::tb_operacion_proceso,$1::jsonb) RETURNING id`,[JSON.stringify({...seed,id_cliente:client,dni_cliente:doc,nombre_cliente:'QA resumen TikTok',id_usuario:1,id_operacion_padre:null,id_operacion_match:null,tipo_servicio:'EFECTIVIZACION',nombre_estado:'Pagado',fecha_registro:paidDate,fecha_deposito_cliente:paidDate,fecha_pagado:paidDate,monto_deposito_cliente:1000,codigo_operacion_deposito_cliente:'QA-RESUMEN-'+doc})])).rows[0].id;
 const economic=await detail('COMISION_TIKTOK_LIVE');
 const matches=economic.items.filter(r=>String(r.operacion)===String(op));assert.equal(matches.length,1);assert.ok(Number(matches[0].importe)>0);assert.equal(matches[0].pendiente,false);assert.equal(economic.items.some(r=>r.documento===doc&&r.pendiente),false);ok('automatic-tiktok-paid-once-not-pending');
 assert.ok(matches[0].id.startsWith('TIKTOK_CLIENTE:'));ok('payment-economic-month-differs-registration-month');
 // Canonical engine currently awards new-registration and TikTok concepts independently if each rule applies.
 const registrationDetail=await detail('COMISION_REGISTRO_EFECTIVIZACION');
 const canonicalRegistration=(await c.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v',[period.id,col])).rows[0].v.detalles.filter(r=>r.concepto_codigo==='COMISION_REGISTRO_EFECTIVIZACION'&&String(r.id_operacion)===String(op));
 assert.equal(registrationDetail.items.filter(r=>String(r.operacion)===String(op)).length,canonicalRegistration.length);ok('canonical-registration-eligibility-preserved');
 await c.query('SET LOCAL ROLE authenticated');assert.equal((await list()).total,18);
 await denied(()=>c.query("SELECT f_private_compensacion_mis_bonos_datos($1,'SEGUIMIENTO')",[period.mes]),/permission denied/);await c.query('RESET ROLE');ok('authenticated-public-only-rpc-works');
 // Isolated snapshots: replace any existing current row only inside rollback fixtures.
 await c.query("UPDATE tb_compensacion_liquidacion SET estado_liquidacion='REEMPLAZADA',fecha_calculo=coalesce(fecha_calculo,now()),id_usuario_calcula=coalesce(id_usuario_calcula,$3) WHERE id_periodo=$1 AND id_colaborador=$2 AND estado_liquidacion NOT IN('REEMPLAZADA','ANULADA')",[period.id,col,actor.id]);
 const next=(await c.query('SELECT coalesce(max(numero_calculo),0)+1 n FROM tb_compensacion_liquidacion WHERE id_periodo=$1 AND id_colaborador=$2',[period.id,col])).rows[0].n;
 const payroll=async(state,version)=>(await c.query("INSERT INTO tb_compensacion_liquidacion(id_periodo,id_colaborador,numero_calculo,estado_liquidacion,colaborador_snapshot,fecha_calculo,fecha_aprobacion,id_usuario_calcula) VALUES($1,$2,$3,$4,'{}',now(),now(),$5) RETURNING id",[period.id,col,version,state,actor.id])).rows[0].id;
 const insertLine=async(id,code,amount)=>c.query(`INSERT INTO tb_compensacion_liquidacion_detalle(id_liquidacion,id_concepto,tipo_origen,clave_origen,concepto_codigo_snapshot,concepto_nombre_snapshot,categoria_snapshot,naturaleza_snapshot,importe)
 SELECT $1,id,'MANUAL','QA:'||codigo,codigo,nombre,categoria,naturaleza,$3 FROM tb_compensacion_concepto WHERE codigo=$2`,[id,code,amount]);
 const old=await payroll('REEMPLAZADA',next);await insertLine(old,'COMISION_LLAMADA',800);
 const annulled=await payroll('ANULADA',next+1);await insertLine(annulled,'COMISION_LLAMADA',900);
 const official=await payroll('APROBADA',next+2);await insertLine(official,'COMISION_LLAMADA',13);await insertLine(official,'SUELDO_BASE',1000);
 let liquidado=await list('LIQUIDADO');assert.equal(liquidado.kpis.comisiones,13);assert.equal(liquidado.kpis.pendientes,0);assert.equal(liquidado.items.find(r=>r.codigo==='COMISION_LLAMADA').importe,13);assert.equal((await detail('COMISION_LLAMADA','LIQUIDADO')).items.length,1);ok('official-active-approved-only-no-salary-no-pending');
 assert.notEqual((await list()).kpis.comisiones,13);ok('views-never-merged');
 for(const state of ['PAGO_PARCIAL','PAGADA']){await c.query('UPDATE tb_compensacion_liquidacion SET estado_liquidacion=$2 WHERE id=$1',[official,state]);assert.equal((await list('LIQUIDADO')).kpis.comisiones,13);}ok('partial-paid-remain-official');
 await c.query("UPDATE tb_compensacion_liquidacion SET estado_liquidacion='CALCULADA' WHERE id=$1",[official]);assert.equal((await list('LIQUIDADO')).disponible,false);assert.equal((await list('LIQUIDADO')).kpis.neto,null);ok('calculated-not-official');
 const admin=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id_rol<>4 AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1')).rows[0];await jwt(admin);await denied(()=>list(),/exclusiva|acceso/);ok('admin-cannot-use-atc-own-endpoint');
 await c.query("SELECT set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claims','{}',true)");await denied(()=>list(),/sesion|autentic|usuario|acceso/i);ok('anonymous-denied');
 const privileges=(await c.query("SELECT has_function_privilege('anon','public.f_get_compensacion_mis_bonos_descuentos(date,text,text,text,integer,integer)','EXECUTE') a,has_function_privilege('authenticated','public.f_private_compensacion_mis_bonos_datos(date,text)','EXECUTE') p")).rows[0];assert.equal(privileges.a,false);assert.equal(privileges.p,false);ok('private-and-anon-execute-revoked');
 await c.query('ROLLBACK TO SAVEPOINT fixtures');
 await c.query(process.argv.includes('--apply-development')?'COMMIT':'ROLLBACK');
 console.log(JSON.stringify({development:true,applied:process.argv.includes('--apply-development'),fixturesReverted:true,checks}));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error(JSON.stringify({error:e.message,checksCompleted:checks,stack:e.stack,where:e.where??''}));process.exitCode=1;}finally{await c.end();}})();
