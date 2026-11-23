const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {root,connection,artifactDir}=require('./db-development.cjs');const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
const definitions={
 '20.compensaciones_seguridad_personal_funciones.sql':['f_private_compensacion_contexto','f_private_compensacion_evento_contexto'],
 '26.compensaciones_asistencia_correcciones_funciones.sql':['f_get_tb_asistencia_solicitud','f_post_tb_asistencia_solicitud_resolver'],
 '27.compensaciones_evidencias_funciones.sql':['f_private_compensacion_evento_validar_alcance','f_get_compensacion_evidencia_colaboradores','f_post_tb_compensacion_evento','f_post_tb_compensacion_evento_resolver'],
 '29.compensaciones_incidencias_funciones.sql':['f_private_compensacion_incidencia_validar_alcance','f_get_tb_compensacion_incidencia_catalogo','f_get_tb_compensacion_incidencia','f_post_tb_compensacion_incidencia','f_post_tb_compensacion_incidencia_resolver'],
 '30.compensaciones_preliquidacion_funciones.sql':['f_private_compensacion_liquidacion_simular'],
 '35.compensaciones_calificaciones_publicas.sql':['f_private_compensacion_calificacion_propia'],
 '44.compensaciones_atenciones.sql':['f_private_compensacion_atencion_contexto'],
 '48.compensaciones_safetypay_registro_atc.sql':['f_private_compensacion_safetypay_usuario'],
 '53.compensaciones_safetypay_panel_sede.sql':['f_private_compensacion_atc_safetypay_filas','f_get_compensacion_atc_safetypay_panel'],
 '55.compensaciones_clientes_nuevos_atc.sql':['f_private_compensacion_cliente_nuevo_usuario'],
 '58.compensaciones_tiktok_clientes_seguimiento.sql':['f_private_compensacion_tiktok_clientes','f_get_compensacion_tiktok_cuota','f_post_compensacion_tiktok_cuota_resolver'],
 '59.compensaciones_mis_bonos_descuentos.sql':['f_private_compensacion_mis_bonos_catalogo','f_private_compensacion_mis_bonos_datos','f_get_compensacion_mis_bonos_descuentos','f_get_compensacion_mis_bonos_descuentos_detalle'],
 '62.compensaciones_calificaciones_operaciones.sql':['f_get_compensacion_calificacion_operaciones'],
};
(async()=>{await c.connect();try{
 await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ');await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-jefatura'))");
 const dir=artifactDir('jefatura'),checks=[];const ok=n=>{checks.push(n);console.log('OK '+n);};
 const users=(await c.query('SELECT id,id_rol,id_sucursal,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL ORDER BY id')).rows;
 const admin=users.find(u=>Number(u.id_rol)===1),head=users.find(u=>Number(u.id)===15),atc=users.find(u=>Number(u.id)===24);assert.ok(admin&&head&&atc);
 const actor=async a=>{await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);};
 const deny=async(sql,args=[],pattern=/permiso|acceso|propio|Jefatura|jefatura|Jefe|sede|administraci|responsabil|personal|calificacion/i)=>{await c.query('SAVEPOINT forbidden');await assert.rejects(()=>c.query(sql,args),pattern);await c.query('ROLLBACK TO SAVEPOINT forbidden');};
 const economic=()=>c.query('SELECT count(*)::int n,coalesce(sum(importe_aprobado),0)::text importe FROM tb_compensacion_evento');
 const before=(await economic()).rows;const versionsBefore=(await c.query('SELECT * FROM tb_compensacion_plan_version ORDER BY id')).rows;
 const atcPermissions=(await c.query('SELECT * FROM tb_permiso_usuario WHERE id_usuario=$1 ORDER BY id',[atc.id])).rows;
 const old=(await c.query('SELECT pg_get_functiondef(p.oid) d FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname=\'public\' AND p.proname=ANY($1::text[])',[[...Object.values(definitions).flat(),'f_private_compensacion_jefatura_ruta_permitida','f_private_compensacion_jefatura_registro_presencial','f_get_compensacion_jefatura','f_private_compensacion_jefatura_descuento_incidente','f_private_compensacion_jefatura_cuadro']])).rows;
 fs.writeFileSync(path.join(dir,'functions-before.sql'),old.map(x=>x.d).join('\n'));
 const source=f=>fs.readFileSync(path.join(root,'backend/backend_implementacion',f),'utf8');
 await c.query(source('63.compensaciones_jefatura.sql'));
 await c.query(source('65.compensaciones_jefatura_descuentos.sql'));
 for(const[file,names] of Object.entries(definitions)) for(const name of names){
   const found=[...source(file).matchAll(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;','g'))].map(m=>m[0]);
   assert.ok(found.length,name);for(const sql of found){if(name==='f_private_compensacion_mis_bonos_catalogo'&&/catalogo\(\)/.test(sql.split('RETURNS')[0]))continue;await c.query(sql);}
 }
 await c.query('REVOKE ALL ON FUNCTION public.f_private_compensacion_mis_bonos_catalogo(bigint) FROM PUBLIC,anon,authenticated');
 await c.query('REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_clientes(bigint) FROM PUBLIC,anon,authenticated');
 for(const signature of ['f_get_compensacion_tiktok_cuota(bigint)','f_post_compensacion_tiktok_cuota_resolver(bigint,text,boolean)']){
   await c.query('REVOKE ALL ON FUNCTION public.'+signature+' FROM PUBLIC,anon,authenticated');
   await c.query('GRANT EXECUTE ON FUNCTION public.'+signature+' TO authenticated');
 }
 await actor(admin);const migration=source('64.compensaciones_jefatura_permisos.sql');await c.query(migration);
 const perms=(await c.query('SELECT * FROM tb_permiso_usuario ORDER BY id')).rows;await c.query(migration);assert.deepEqual((await c.query('SELECT * FROM tb_permiso_usuario ORDER BY id')).rows,perms);ok('permission-migration-idempotent');
 assert.deepEqual((await c.query('SELECT * FROM tb_permiso_usuario WHERE id_usuario=$1 ORDER BY id',[atc.id])).rows,atcPermissions);ok('atc-permissions-unchanged');
 await actor(head);
 for(const resource of ['LIQUIDACIONES','CIERRES','CONFIGURACION','REPORTES'])await deny('SELECT f_private_compensacion_contexto($1,\'CONSULTAR\')',[resource]);
 await deny("SELECT f_private_compensacion_contexto('COLABORADORES','EDITAR')");ok('administrator-only-resources-denied');
 const own=(await c.query("SELECT f_private_compensacion_contexto('MIS_BONOS','CONSULTAR') v")).rows[0].v;assert.equal(own.alcance,'PROPIO');
 const team=(await c.query("SELECT f_private_compensacion_contexto('CALIFICACIONES','CONSULTAR') v")).rows[0].v;assert.equal(team.alcance,'SEDE');assert.equal(Number(team.id_sucursal_alcance),Number(head.id_sucursal));ok('own-summary-and-store-supervision-separated');
 await c.query("SELECT f_private_compensacion_contexto('ASISTENCIA','APROBAR')");
 await deny("SELECT f_private_asistencia_validar_colaborador(8,'CONSULTAR','2026-10-01')");ok('attendance-review-and-foreign-store-denial');
 const dashboard=(await c.query("SELECT f_get_compensacion_jefatura('2026-10-01') v")).rows[0].v;assert.ok(['OK','MATRIZ_PENDIENTE','SIN_ASIGNACION'].includes(dashboard.estado));assert.ok(dashboard.reglas.length);ok('pdf-concepts-and-draft-matrix-visible');
 for(const user of users.filter(u=>[14,21].includes(Number(u.id)))){
   await actor(user);
   const granted=(await c.query(`SELECT EXISTS(SELECT 1 FROM tb_permiso_usuario pu JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu
     JOIN tb_estado e ON e.id=pu.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE pu.id_usuario=$1 AND pm.ruta='/compensaciones/resumen') v`,[user.id])).rows[0].v;
   if(granted){const missing=(await c.query("SELECT f_get_compensacion_jefatura('2026-10-01') v")).rows[0].v;assert.equal(missing.estado,'SIN_ASIGNACION');}
   else await deny("SELECT f_get_compensacion_jefatura('2026-10-01')");
   await deny('SELECT f_private_compensacion_cliente_nuevo_usuario()',[],/acceso|colaborador|ficha|asignaci|personal|cargo/i);
 }await actor(head);ok('missing-labor-record-fails-closed');
 await c.query("SELECT f_get_compensacion_mis_bonos_descuentos('2026-10-01','SEGUIMIENTO')");ok('head-own-bonus-summary');
 assert.equal(Number((await c.query('SELECT f_private_compensacion_cliente_nuevo_usuario() v')).rows[0].v),Number(head.id));ok('head-new-client-flow');
 assert.ok((await c.query('SELECT f_private_compensacion_calificacion_propia() v')).rows[0].v);ok('head-own-qr-eligible');
 await c.query("SELECT f_get_compensacion_atc_safetypay_panel('2026-10-01')");ok('safetypay-head-store-scope');
 const catalog=(await c.query('SELECT f_get_tb_compensacion_incidencia_catalogo() v')).rows[0].v;
 assert.ok(catalog);assert.equal(catalog.reportantes.length,1);assert.equal(Number(catalog.reportantes[0].id),Number(own.id_colaborador));
 assert.ok(catalog.responsables.every(person=>Number(person.id_sucursal)===Number(head.id_sucursal)));ok('incident-catalog-scoped');
 await c.query('SAVEPOINT economics_fixture');
 await c.query("UPDATE tb_compensacion_plan_version SET estado_version='PUBLICADA',fecha_publicacion=now(),id_usuario_publica=$1 WHERE id=1",[admin.id]);
 const fixture=async code=>(await c.query(`INSERT INTO tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,fuente,estado_evento,importe_aprobado,id_usuario_registra,datos)
 SELECT id,$1,$2,'2026-10-15 15:00:00+00','2026-10-01','MANUAL','APROBADO',2,$3,'{"cliente_documento":"QA_JEFATURA_ROLLBACK"}'::jsonb FROM tb_compensacion_evento_tipo WHERE codigo=$4 RETURNING id`,[own.id_colaborador,head.id_sucursal,admin.id,code])).rows[0];
 const rating=await fixture('CALIFICACION_PRESENCIAL');assert.ok(rating);
 const period=(await c.query("SELECT id FROM tb_compensacion_periodo WHERE periodo='2026-10-01'")).rows[0];assert.ok(period);
 let lines=(await c.query('SELECT x FROM f_private_compensacion_jefatura_registro_presencial($1,$2) x',[period.id,own.id_colaborador])).rows.filter(r=>Number(r.x.id_evento)===Number(rating.id));
 assert.equal(lines.length,1);assert.equal(Number(lines[0].x.importe),0.30);assert.equal(lines[0].x.concepto_codigo,'BONO_REGISTRO_PRESENCIAL');
 await fixture('REGISTRO_PRESENCIAL');lines=(await c.query('SELECT x FROM f_private_compensacion_jefatura_registro_presencial($1,$2) x',[period.id,own.id_colaborador])).rows.filter(r=>Number(r.x.id_evento)===Number(rating.id));assert.equal(lines.length,0);
 await c.query('ROLLBACK TO SAVEPOINT economics_fixture');ok('presential-published-rate-and-no-double-payment');
 await c.query('SAVEPOINT penalty_fixture');
 const futurePeriod=(await c.query(`INSERT INTO tb_compensacion_periodo(periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre)
 VALUES('2040-01-01','QA REVERTIR','2040-01-01','2040-01-31',$1) RETURNING id`,[admin.id])).rows[0];
 const penalty=async(code,day,approved=false)=>(await c.query(`INSERT INTO tb_compensacion_evento(id_tipo_evento,id_colaborador_responsable,id_sucursal_responsable,id_penalidad_tipo,fecha_evento,periodo_imputacion,estado_evento,importe_aprobado,id_usuario_registra,datos,criterios_validacion_snapshot)
 SELECT t.id,$1,$2,p.id,('2040-01-'||$3||' 12:00:00-05')::timestamptz,'2040-01-01',CASE WHEN $4 THEN 'APROBADO' ELSE 'PENDIENTE' END,0,$5,
 jsonb_build_object('penalidad_tipo_snapshot',to_jsonb(p)),jsonb_build_object('codigo_penalidad',p.codigo,'id_concepto_descuento',p.id_concepto_descuento,'configuracion_penalidad',p.configuracion,'revision_admin_confirmada',true)
 FROM tb_compensacion_penalidad_tipo p CROSS JOIN LATERAL (SELECT id FROM tb_compensacion_evento_tipo WHERE codigo='REPORTE_PENALIDAD' LIMIT 1)t WHERE p.codigo=$6 ORDER BY p.id DESC LIMIT 1 RETURNING id,id_penalidad_tipo`,[own.id_colaborador,head.id_sucursal,day,approved,head.id,code])).rows[0];
 const amount=async id=>Number((await c.query('SELECT f_private_compensacion_jefatura_descuento_incidente($1) v',[id])).rows[0].v);
 const uniform1=await penalty('JEFE_UNIFORME','05');assert.ok(uniform1);assert.equal(await amount(uniform1.id),0);
 await c.query("UPDATE tb_compensacion_evento SET estado_evento='APROBADO' WHERE id=$1",[uniform1.id]);
 const uniform2=await penalty('JEFE_UNIFORME','07');assert.equal(await amount(uniform2.id),20);
 await c.query("UPDATE tb_compensacion_evento SET estado_evento='APROBADO',importe_aprobado=20 WHERE id=$1",[uniform2.id]);
 const sameDay=await penalty('JEFE_UNIFORME','07');assert.equal(await amount(sameDay.id),0);
 const discipline=await penalty('JEFE_INDISCIPLINA','08');assert.equal(await amount(discipline.id),15);
 const earlier=await penalty('JEFE_UNIFORME','03',true);assert.equal(await amount(earlier.id),0);assert.equal(await amount(uniform1.id),20);ok('uniform-discipline-first-loss-chronology-and-daily-uniqueness');
 const preview=(await c.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v',[futurePeriod.id,own.id_colaborador])).rows[0].v;
 assert.equal(Number(preview.detalles.find(x=>x.clave_origen==='INCIDENCIA_DESCUENTO:'+uniform1.id).importe),20);ok('preliquidation-recalculates-chronology-without-changing-history');
 const cuadroRows=()=>c.query('SELECT x FROM f_private_compensacion_jefatura_cuadro($1,$2,100::numeric) x',[futurePeriod.id,own.id_colaborador]);
 let cuadro;
 for(let count=1;count<=3;count++){
   cuadro=await penalty('JEFE_ERROR_CUADRO',String(10+count),true);const rows=(await cuadroRows()).rows;
   assert.equal(rows.length,1);assert.equal(Number(rows[0].x.importe),30*count);assert.equal(Number(rows[0].x.cantidad),count);
 }ok('one-monthly-configured-commission-error-bracket');
 await c.query(`INSERT INTO tb_compensacion_ajuste(id_periodo_destino,id_colaborador,id_concepto,naturaleza,monto,motivo,estado_ajuste,id_usuario_solicita,id_usuario_aprueba,fecha_aprobacion)
 SELECT $1,$2,id_concepto_descuento,'DESCUENTO',40,'JEFE_ERROR_CUADRO','APROBADO',$3,$3,now() FROM tb_compensacion_penalidad_tipo WHERE id=$4`,[futurePeriod.id,own.id_colaborador,admin.id,cuadro.id_penalidad_tipo]);
 assert.equal(Number((await cuadroRows()).rows[0].x.importe),50);ok('explicit-manual-adjustment-not-double-charged');
 await c.query('ROLLBACK TO SAVEPOINT penalty_fixture');
 await c.query('SAVEPOINT tiktok_fixture');
 await c.query("UPDATE tb_compensacion_plan_version SET estado_version='PUBLICADA',fecha_publicacion=now(),id_usuario_publica=$1 WHERE id=1",[admin.id]);
 await actor(head);
 const doc=String(98000000+Math.floor(Math.random()*1000000));
 const evidence={tipo:'IMAGEN_TIKTOK',bucket:'compensaciones-tiktok-live',path:head.auth_user_id+'/'+require('node:crypto').randomUUID()+'.png',nombre:'qa-jefatura.png',mime_type:'image/png',size:128};
 await c.query('INSERT INTO storage.objects(bucket_id,name,owner,owner_id,metadata) VALUES($1,$2,$3::uuid,$3::text,$4::jsonb)',[evidence.bucket,evidence.path,head.auth_user_id,JSON.stringify({mimetype:'image/png',size:128})]);
 const registration=(await c.query("SELECT f_post_compensacion_tiktok_cliente($1,'QA JEFATURA REVERTIR',1,NULL,NULL,$2::jsonb) v",[doc,JSON.stringify(evidence)])).rows[0].v;
 const tiktokRow=async()=>(await c.query('SELECT j FROM f_private_compensacion_tiktok_clientes($1) j WHERE (j->>\'id\')::bigint=$2',[own.id_colaborador,registration.id])).rows[0].j;
 assert.equal((await tiktokRow()).requiere_cuota,true);
 const seed=(await c.query("SELECT * FROM tb_operacion_proceso WHERE upper(tipo_servicio)='EFECTIVIZACION' ORDER BY id DESC LIMIT 1")).rows[0];assert.ok(seed);
 const cols=(await c.query("SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) cols FROM pg_attribute WHERE attrelid='public.tb_operacion_proceso'::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='' AND attname<>'id'")).rows[0].cols;
 const registrationDate=(await c.query('SELECT fecha_registro FROM tb_cliente WHERE id=$1',[registration.id])).rows[0].fecha_registro;
 const paid=new Date(new Date(registrationDate).getTime()+3600000);
 await c.query(`INSERT INTO tb_operacion_proceso(${cols}) SELECT ${cols} FROM jsonb_populate_record(NULL::tb_operacion_proceso,$1::jsonb)`,[JSON.stringify({...seed,id_cliente:registration.id,dni_cliente:doc,nombre_cliente:'QA JEFATURA REVERTIR',id_usuario:admin.id,id_operacion_padre:null,id_operacion_match:null,tipo_servicio:'EFECTIVIZACION',nombre_estado:'Pagado',fecha_registro:registrationDate,fecha_deposito_cliente:registrationDate,fecha_pagado:paid,monto_deposito_cliente:1000,codigo_operacion_deposito_cliente:'QA-JEFATURA-'+doc})]);
 assert.equal((await tiktokRow()).estado,'OPERACION_PENDIENTE');assert.equal(Number((await tiktokRow()).ganancia),0);
 const conversionPeriod=(await c.query("SELECT id FROM tb_compensacion_periodo WHERE ($1::timestamptz AT TIME ZONE 'America/Lima')::date BETWEEN fecha_inicio AND fecha_fin",[paid])).rows[0];assert.ok(conversionPeriod);
 const tiktokPreview=async()=>(await c.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v',[conversionPeriod.id,own.id_colaborador])).rows[0].v;
 assert.ok((await tiktokPreview()).bloqueos.some(x=>x.codigo==='CUOTA_TIKTOK_PENDIENTE'));
 await deny('SELECT f_post_compensacion_tiktok_cuota_resolver($1,\'QA\',true)',[registration.id_evento]);
 await actor(admin);assert.equal((await c.query('SELECT f_get_compensacion_tiktok_cuota($1) v',[registration.id_evento])).rows[0].v.requiere_cuota,true);
 await c.query('SELECT f_post_compensacion_tiktok_cuota_resolver($1,\'QA cuota no acreditada\',false)',[registration.id_evento]);assert.equal(Number((await tiktokRow()).ganancia),0);
 await c.query('SELECT f_post_compensacion_tiktok_cuota_resolver($1,\'QA cuota acreditada con sustento\',true)',[registration.id_evento]);
 const earned=await tiktokRow();assert.equal(earned.estado,'BONO_HABILITADO');assert.equal(Number(earned.ganancia),0.30);
 const finalPreview=await tiktokPreview();assert.ok(!finalPreview.bloqueos.some(x=>x.codigo==='CUOTA_TIKTOK_PENDIENTE'));
 assert.equal(finalPreview.detalles.filter(x=>x.clave_origen.startsWith('TIKTOK_CLIENTE:'+registration.id+':')).length,1);
 const captureEvent=(await c.query('SELECT estado_evento,importe_aprobado FROM tb_compensacion_evento WHERE id=$1',[registration.id_evento])).rows[0];
 assert.equal(captureEvent.estado_evento,'PENDIENTE');assert.equal(captureEvent.importe_aprobado,null);
 await c.query('ROLLBACK TO SAVEPOINT tiktok_fixture');await actor(head);ok('tiktok-paid-conversion-independent-quota-and-no-manual-money');
 await c.query('SAVEPOINT innovation_fixture');
 const innovation=async(state,amount)=>(await c.query(`INSERT INTO tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,fecha_evento,periodo_imputacion,estado_evento,importe_aprobado,id_usuario_registra,titulo,descripcion,evidencia,criterios_validacion_snapshot)
 SELECT id,$1,$2,'2026-10-15 15:00:00+00','2026-10-01',$3,$4,$5,'QA INNOVACION REVERTIR','Propuesta de prueba con resultado y evidencia', '[{"url":"https://example.test/qa-jefatura","tipo":"ENLACE"}]'::jsonb,
 f_private_compensacion_evento_tarifa_registro(id,$1,'2026-10-15 15:00:00+00')
 FROM tb_compensacion_evento_tipo WHERE codigo='PROPUESTA_INNOVACION' RETURNING id`,[own.id_colaborador,head.id_sucursal,state,amount,head.id])).rows[0].id;
 for(let i=0;i<7;i++)await innovation('APROBADO',50);const atCap=await innovation('PENDIENTE',null);await actor(admin);
 await c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','QA resultado revisado')",[atCap]);
 const overCap=await innovation('PENDIENTE',null);
 await deny("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','QA resultado revisado')",[overCap],/tope/i);
 await c.query('ROLLBACK TO SAVEPOINT innovation_fixture');await actor(head);ok('configured-meta-innovation-cap-boundary');
 const self=(await c.query("SELECT e.id FROM tb_compensacion_evento e JOIN tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id_colaborador_beneficiario=$1 AND t.categoria IN('CALIFICACION','LLAMADA','OTRO') LIMIT 1",[own.id_colaborador])).rows[0];
 if(self){await deny("SELECT f_private_compensacion_evento_validar_alcance($1,'APROBAR')",[self.id]);ok('head-self-approval-denied');}
 const foreign=(await c.query("SELECT e.id FROM tb_compensacion_evento e JOIN tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE e.id_sucursal_origen<>$1 AND e.id_sucursal_responsable<>$1 AND t.categoria='LLAMADA' LIMIT 1",[head.id_sucursal])).rows[0];
 if(foreign){await deny("SELECT f_private_compensacion_evento_validar_alcance($1,'CONSULTAR')",[foreign.id]);ok('foreign-store-denied');}
 await actor(atc);await deny("SELECT f_get_compensacion_jefatura('2026-10-01')");await c.query("SELECT f_get_compensacion_mis_bonos_descuentos('2026-10-01','SEGUIMIENTO')");ok('atc-own-flow-preserved');
 await actor(admin);assert.equal((await c.query("SELECT f_private_compensacion_contexto('CONFIGURACION','CONFIGURAR') v")).rows[0].v.alcance,'GLOBAL');ok('administrator-authority-preserved');
 assert.deepEqual((await economic()).rows,before);assert.deepEqual((await c.query('SELECT * FROM tb_compensacion_plan_version ORDER BY id')).rows,versionsBefore);ok('no-economic-records-or-matrix-publication-mutated');
 await actor(head);await c.query('SET LOCAL ROLE authenticated');await c.query("SELECT f_get_compensacion_jefatura('2026-10-01')");
 await c.query('RESET ROLE');await c.query('SET LOCAL ROLE anon');await deny("SELECT f_get_compensacion_jefatura('2026-10-01')",[],/permission denied/i);await c.query('RESET ROLE');ok('authenticated-and-anonymous-boundaries');
 const apply=process.argv.includes('--apply-development');await c.query(apply?'COMMIT':'ROLLBACK');const result={development:true,applied:apply,checks,fixturesReverted:true};
 fs.writeFileSync(path.join(dir,'report.json'),JSON.stringify(result,null,2));console.log(JSON.stringify(result));
}catch(e){await c.query('ROLLBACK');console.error(e.message,e.where??'');process.exitCode=1;}finally{await c.end();}})();
