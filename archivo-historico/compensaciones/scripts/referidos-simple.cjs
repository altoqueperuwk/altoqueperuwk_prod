// Desarrollo exclusivamente. Datos ficticios y cambios de permisos bajo ROLLBACK.
const fs=require('node:fs');const path=require('node:path');const crypto=require('node:crypto');
const {root,connection,artifactDir}=require('./db-development.cjs');
const names=['f_private_compensacion_referido_elegible','f_private_compensacion_referido_validar','f_private_compensacion_referido_confirmar',
 'f_get_tb_compensacion_referido','f_post_compensacion_referido','f_get_compensacion_referido_operacion','f_post_tb_compensacion_referido_resolver',
 'f_post_compensacion_referido_efectivizacion','f_post_compensacion_referido_efectivizacion_resolver','f_get_compensacion_referido_efectivizaciones','f_post_tb_compensacion_evento_resolver','f_private_compensacion_tiktok_validar','f_private_compensacion_validacion_hallazgos','f_private_compensacion_liquidacion_decidir'];
async function run(){
 const c=connection(process.argv[2]);const checks=[];
 const check=(name,a,b)=>{if(JSON.stringify(a)!==JSON.stringify(b))throw Error(name+': resultado inesperado '+JSON.stringify(a));checks.push({name,ok:true});};
 const source=['27.compensaciones_evidencias_funciones.sql','28.compensaciones_referidos_funciones.sql','31.compensaciones_aprobaciones_pagos_funciones.sql','34.compensaciones_validacion_integral_funciones.sql'].map(file=>fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8')).join('\n');
 const schema=fs.readFileSync(path.join(root,'backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql'),'utf8');
 const schemaPatch=schema.slice(schema.indexOf('-- Cada efectivizacion tiene su propio evento'),schema.indexOf('CREATE INDEX IF NOT EXISTS idx_compensacion_referido_operacion_referido'));
 const apply=async()=>{
  // Evitar ALTER no-op (ACCESS EXCLUSIVE) durante las regresiones de desarrollo.
  const ready=(await c.query("SELECT EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='tb_compensacion_referido_operacion' AND column_name='id_evento' AND data_type='bigint') AND to_regclass('public.uq_compensacion_referido_operacion_evento') IS NOT NULL AS ready")).rows[0].ready;
  await c.query(ready?schemaPatch.slice(schemaPatch.indexOf('UPDATE public.tb_compensacion_referido_operacion')):schemaPatch);
  for(const name of names){const match=source.match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;'));if(!match)throw Error('Falta '+name);await c.query(match[0]);const sigs=await c.query("SELECT oid::regprocedure::text sig FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name]);for(const {sig} of sigs.rows){await c.query(`REVOKE ALL ON FUNCTION ${sig} FROM PUBLIC,anon,authenticated`);if(!name.startsWith('f_private'))await c.query(`GRANT EXECUTE ON FUNCTION ${sig} TO authenticated`);}}
 };
 try{
  await c.connect();
  const baseline=(await c.query("SELECT oid::regprocedure::text signature,pg_get_functiondef(oid) definition,proacl::text acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1)",[names])).rows;
  await c.query('BEGIN');await apply();
  const fixtureChecks=await require('./pruebas-b02.cjs')(c,async(c,ctx)=>{
   await c.query("UPDATE tb_compensacion_asignacion SET fecha_inicio='2020-01-01',fecha_fin=NULL,id_cargo=$1 WHERE id=-92004",[ctx.cargo]);
   await c.query("UPDATE tb_compensacion_plan_version SET fecha_inicio='2020-01-01',fecha_fin=NULL WHERE id=-92002");
   await c.query("UPDATE tb_compensacion_colaborador SET fecha_ingreso='2020-01-01',fecha_cese=NULL WHERE id=-92003");
   await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,porcentaje,id_estado,id_usuario)
    OVERRIDING SYSTEM VALUE SELECT -421001,-92002,id,'PORCENTAJE',0.4,$1,$2 FROM tb_compensacion_concepto WHERE codigo='COMISION_REFERIDO'`,[ctx.estado,ctx.actor]);
   const actor=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[ctx.actor])).rows[0];
   await c.query('UPDATE tb_usuario SET id_rol=1 WHERE id=$1',[ctx.actor]);await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor.auth_user_id]);
   await c.query(`INSERT INTO tb_cliente(id,tipo_documento,numero_documento,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
    VALUES(-421001,1,'99994201','Cliente ficticio Referidos',$1,$2),(-421002,1,'99994202','Segundo ficticio Referidos',$1,$2),(-421004,1,'99994204','Cliente referido tardio',$1,$2)`,[ctx.estado,ctx.actor]);
   const key=crypto.randomUUID();
   const register=async(dni='99994201',notes='FICTICIO REFERIDOS',token=key)=>(await c.query('SELECT f_post_compensacion_referido($1,$2,$3) v',[dni,notes,token])).rows[0].v;
   const operation=async(id)=>(await c.query('SELECT f_get_compensacion_referido_operacion($1) v',[id])).rows[0].v;
   const error=async(name,fn,re)=>{await c.query('SAVEPOINT expected');let msg='';try{await fn();}catch(e){msg=e.message;}finally{await c.query('ROLLBACK TO SAVEPOINT expected');}if(!re.test(msg))throw Error(`${name}: se esperaba ${re}, recibido ${msg||'sin error'}`);check(name,true,true);};
   const result=await register();check('envio_atomico',result.estado_evento,'PENDIENTE');
   const event=(await c.query('SELECT * FROM tb_compensacion_evento WHERE id=$1',[result.id_evento])).rows[0];
   check('beneficiario_sesion',Number(event.id_colaborador_beneficiario),-92003);
   check('nombre_canonico',(await c.query('SELECT nombre_referido_snapshot FROM tb_compensacion_referido WHERE id=$1',[result.id])).rows[0].nombre_referido_snapshot,'Cliente ficticio Referidos');
   check('reintento_misma_id',(await register()).id,result.id);
   check('declaracion_no_adjunta',event.evidencia[0].tipo,'DECLARACION_REFERIDO');
   await error('payload_distinto',()=>register('99994202'),/otro referido/);
   await error('cliente_no_existe',()=>register('99994299','',crypto.randomUUID()),/cliente registrado/);
   await error('dni_invalido',()=>register('1'),/8 dígitos/);
   await error('notas_excesivas',()=>register('99994201','x'.repeat(2001)),/2000/);
   await error('cliente_duplicado',()=>register('99994201','',crypto.randomUUID()),/atribuido/);
   check('sin_operacion',await operation(result.id),null);
   await c.query(`INSERT INTO tb_operacion_proceso(id,id_cliente,dni_cliente,nombre_cliente,nombre_estado,comision_servicio,monto_deposito_cliente,fecha_pagado,nombre_banco_cliente,codigo_operacion_deposito_cliente)
    OVERRIDING SYSTEM VALUE VALUES
    (-422001,-421001,'99994201','FICTICIO','PAGADO',1,1000,now()+interval '1 second','BCP','FICTICIO-REF-1'),
    (-422002,-421001,'99994201','FICTICIO','PAGADO',1,2000,now()+interval '2 seconds','BBVA','FICTICIO-REF-2'),
    (-422003,-421001,'99994201','FICTICIO','PENDIENTE',1,3000,now(),'Interbank','FICTICIO-PENDIENTE'),
    (-422004,-421001,'99994201','FICTICIO','PAGADO',2,3000,now(),'Interbank','FICTICIO-OTRA-TASA'),
    (-422005,-421001,'99994201','FICTICIO','PENDIENTE',1,3000,now()-interval '1 day','Interbank','FICTICIO-NO-PAGADA')`);
   await c.query("UPDATE tb_operacion_proceso SET tipo_servicio='EFECTIVIZACION' WHERE id BETWEEN -422005 AND -422001");
   // Compatibilidad con el nombre sembrado por SQL 18.
   await c.query(`UPDATE tb_compensacion_evento_tipo SET configuracion=(configuracion-'porcentaje_operacion_requerido')||'{"tasa_operacion_requerida":1}'::jsonb WHERE codigo='REFERIDO'`);
   check('primera_elegible',Number((await operation(result.id)).id),-422001);
   await error('autoaprobacion',()=>c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',-422001)",[result.id]),/propios|registr/i);
   const second=await register('99994202','Segundo ficticio',crypto.randomUUID());
   await c.query(`INSERT INTO tb_operacion_proceso(id,id_cliente,dni_cliente,nombre_cliente,nombre_estado,tipo_servicio,comision_servicio,monto_deposito_cliente,fecha_pagado,nombre_banco_cliente,codigo_operacion_deposito_cliente)
    OVERRIDING SYSTEM VALUE VALUES(-422009,-421004,'99994204','FICTICIO TARDIO','PAGADO','EFECTIVIZACION',1,500,now()-interval '365 days','BCP','FICTICIO-REF-TARDIO')`);
   const late=await register('99994204','Referido ingresado despues del pago',crypto.randomUUID());
   check('referido_posterior_al_pago_sin_limite_mensual',Number((await operation(late.id)).id),-422009);
   await c.query('SAVEPOINT fallo_envio');
   await c.query(`INSERT INTO tb_cliente(id,tipo_documento,numero_documento,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-421003,1,'99994203','Tercero ficticio',$1,$2)`,[ctx.estado,ctx.actor]);
   await c.query("UPDATE tb_compensacion_evento_tipo SET requiere_responsable=true WHERE codigo='REFERIDO'");
   const before=Number((await c.query('SELECT count(*) n FROM tb_compensacion_evento')).rows[0].n);
   await error('envio_invalido_revierte',()=>register('99994203','',crypto.randomUUID()),/responsable/);
   check('sin_borrador_residual',Number((await c.query('SELECT count(*) n FROM tb_compensacion_evento')).rows[0].n),before);
   check('sin_referido_residual',Number((await c.query('SELECT count(*) n FROM tb_compensacion_referido WHERE id_cliente=-421003')).rows[0].n),0);
   await c.query('ROLLBACK TO SAVEPOINT fallo_envio');
   const reviewer=(await c.query('SELECT id,auth_user_id FROM tb_usuario WHERE id<>$1 AND auth_user_id IS NOT NULL AND id_estado=$2 ORDER BY id LIMIT 1',[ctx.actor,ctx.estado])).rows[0];
   await c.query('UPDATE tb_usuario SET id_rol=1 WHERE id=$1',[reviewer.id]);await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[reviewer.auth_user_id]);
   await error('segunda_operacion_denegada',()=>c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',-422002)",[result.id]),/primera/);
   await error('operacion_no_pagada',()=>c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',-422005)",[result.id]),/no elegible/);
   await error('otra_tasa',()=>c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',-422004)",[result.id]),/porcentaje/);
   await c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',-422001)",[result.id]);
   check('comision_0_4_por_ciento',Number((await c.query('SELECT importe_aprobado FROM tb_compensacion_evento WHERE id=$1',[result.id_evento])).rows[0].importe_aprobado),4);
   check('siguiente_candidato',Number((await operation(result.id)).id),-422002);
   await error('no_doble_aprobacion',()=>c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',-422001)",[result.id]),/pendientes/);
   await error('rechazo_sin_motivo',()=>c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'RECHAZADO')",[second.id]),/motivo/);
   await c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'RECHAZADO',NULL,'No corresponde')",[second.id]);
   // Cada adicional se registra por una persona y se revisa por otra.
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor.auth_user_id]);
   const add=async(op)=>(await c.query('SELECT f_post_compensacion_referido_efectivizacion($1,$2) v',[result.id,op])).rows[0].v;
   const extra=await add(-422002);check('adicional_pendiente',extra.estado_evento,'PENDIENTE');
   check('adicional_idempotente',(await add(-422002)).id,extra.id);
   check('candidato_no_repite_pendiente',await operation(result.id),null);
   await error('adicional_autoaprobacion',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','',2000,1)",[extra.id]),/registr/i);
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[reviewer.auth_user_id]);
   await error('base_manual_denegada',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','',9999,1)",[extra.id]),/base/);
   await c.query('UPDATE tb_compensacion_regla SET porcentaje=9 WHERE id=-421001');
   await c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','',2000,1)",[extra.id]);
   check('comision_adicional_8',Number((await c.query('SELECT importe_aprobado FROM tb_compensacion_evento WHERE id=$1',[extra.id])).rows[0].importe_aprobado),8);
   await c.query('UPDATE tb_compensacion_regla SET porcentaje=0.4 WHERE id=-421001');
   check('dos_snapshots',Number((await c.query('SELECT count(*) n FROM tb_compensacion_referido_operacion WHERE id_referido=$1',[result.id])).rows[0].n),2);
   const history=(await c.query('SELECT f_get_compensacion_referido_efectivizaciones($1,1,1) v',[result.id])).rows[0].v;
   check('historial_paginado',history.items.length,1);check('historial_total',Number(history.total),2);
   for(const type of ['PAGO DEUDA','PAGO_DEUDA','POS','LINK PAGO','TARJETA COMERCIAL','DESCONOCIDO',null]){
     await c.query('SAVEPOINT exclusion');await c.query('UPDATE tb_operacion_proceso SET tipo_servicio=$1 WHERE id=-422003',[type]);
     await c.query("UPDATE tb_operacion_proceso SET nombre_estado='PAGADO' WHERE id=-422003");
     await error('excluye_'+type,()=>add(-422003),/no elegible/);await c.query('ROLLBACK TO SAVEPOINT exclusion');
   }
   await c.query(`INSERT INTO tb_operacion_proceso(id,id_cliente,tipo_servicio,nombre_estado,comision_servicio,monto_deposito_cliente,fecha_pagado,nombre_banco_cliente)
     OVERRIDING SYSTEM VALUE VALUES(-422006,-421001,'EFECTIVIZACION','PAGADO',1,3000,'2027-02-10T15:00:00Z','BCP')`);
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor.auth_user_id]);const feb=await add(-422006);
   check('adicional_mes_operacion',(await c.query('SELECT periodo_imputacion::text p FROM tb_compensacion_evento WHERE id=$1',[feb.id])).rows[0].p,'2027-02-01');
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[reviewer.auth_user_id]);
   await c.query("SELECT f_post_compensacion_referido_efectivizacion_resolver($1,'APROBADO','Validación ficticia')",[feb.id]);
   const simulation=(await c.query('SELECT f_private_compensacion_liquidacion_simular(-92005,-92003) v')).rows[0].v;
   check('sueldo_contiene_adicional_febrero',JSON.stringify(simulation).includes('EVENTO:'+feb.id),true);
   // Conciliación de un colaborador ficticio: cálculo real, reemplazo, aprobación y reportes.
   // No se cierra globalmente febrero: puede contener asignaciones ajenas al fixture.
   await c.query('SAVEPOINT conciliacion_referidos');
   await c.query(`INSERT INTO tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario)
     SELECT -92003,-92004,d::date,'COMPLETO','MANUAL',$1
     FROM generate_series('2027-02-01'::timestamp,'2027-02-28'::timestamp,interval '1 day') d
     WHERE extract(isodow FROM d)<7 ON CONFLICT(id_colaborador,fecha) DO NOTHING`,[ctx.actor]);
   const calculate=async()=>(await c.query("SELECT f_post_tb_compensacion_liquidacion_calcular(-92005,-92003,'FICTICIO REFERIDOS INTEGRAL') v")).rows[0].v;
   const calculated=await calculate();
   check('conciliacion_comision_solo_febrero',Number(calculated.total_comisiones),12);
   const recalculated=await calculate();
   check('recalculo_no_duplica_comision',Number(recalculated.total_comisiones),12);
   check('recalculo_reemplaza_anterior',(await c.query('SELECT estado_liquidacion FROM tb_compensacion_liquidacion WHERE id=$1',[calculated.id])).rows[0].estado_liquidacion,'REEMPLAZADA');
   const details=(await c.query('SELECT id_evento,importe FROM tb_compensacion_liquidacion_detalle WHERE id_liquidacion=$1 AND concepto_codigo_snapshot=\'COMISION_REFERIDO\'',[recalculated.id])).rows;
   check('detalle_un_solo_evento_mes',details.length,1);
   check('detalle_evento_correcto',Number(details[0].id_evento),Number(feb.id));
   check('detalle_importe_correcto',Number(details[0].importe),12);
   await error('liquidacion_autoaprobacion',()=>c.query("SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'FICTICIO')",[recalculated.id]),/calculo.*no puede/i);
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor.auth_user_id]);
   await c.query('SAVEPOINT cambio_real');
   await c.query('UPDATE tb_compensacion_evento SET importe_aprobado=13 WHERE id=$1',[feb.id]);
   await error('cambio_real_sigue_bloqueando_aprobacion',()=>c.query("SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'FICTICIO')",[recalculated.id]),/desactualizado/);
   await c.query('ROLLBACK TO SAVEPOINT cambio_real');
   await c.query("SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'FICTICIO REFERIDOS')",[recalculated.id]);
   const financial=(await c.query('SELECT f_get_tb_compensacion_reporte_financiero(-92005,NULL,-92003) v')).rows[0].v;
   check('reporte_no_suma_reemplazada',financial.items.length,1);
   check('reporte_comision_mes',Number(financial.resumen.total_comisiones),12);
   const concepts=(await c.query("SELECT f_get_tb_compensacion_reporte_conceptos(-92005,NULL,-92003,'COMISION') v")).rows[0].v;
   const referralConcept=concepts.items.find(x=>x.concepto_codigo==='COMISION_REFERIDO');
   check('reporte_concepto_lineas',Number(referralConcept.total_lineas),1);
   check('reporte_concepto_importe',Number(referralConcept.importe_total),12);
   const preclose=(await c.query('SELECT f_get_tb_compensacion_cierre_prevalidar(-92005,false) v')).rows[0].v;
   check('prevalidacion_cierre_comision',Number(preclose.totales.total_comisiones),12);
   await c.query('ROLLBACK TO SAVEPOINT conciliacion_referidos');
   check('integral_no_marca_multiples',Number((await c.query("SELECT count(*) n FROM f_private_compensacion_validacion_hallazgos(NULL,false) WHERE codigo IN ('REFERIDO_VALIDADO_INCONSISTENTE','REFERIDO_EFECTIVIZACION_INCONSISTENTE') AND (detalle->>'id_evento')::bigint=ANY($1::bigint[])",[[result.id_evento,extra.id,feb.id]])).rows[0].n),0);
   await c.query('SAVEPOINT cerrado');
   await c.query("UPDATE tb_operacion_proceso SET nombre_estado='PAGADO',fecha_pagado='2027-02-11T15:00:00Z' WHERE id=-422003");
   await c.query("UPDATE tb_compensacion_periodo SET estado_periodo='CERRADO',fecha_aprobacion=now(),fecha_cierre=now() WHERE id=-92005");
   await error('registro_mes_cerrado',()=>add(-422003),/cerrado/);await c.query('ROLLBACK TO SAVEPOINT cerrado');
   for(const [column,value] of [['comision_monto_extra_servicio',1],['flag_derivado',true],['id_operacion_padre',-422001]]){
     await c.query('SAVEPOINT exclusion');await c.query("UPDATE tb_operacion_proceso SET nombre_estado='PAGADO' WHERE id=-422003");
     await c.query(`UPDATE tb_operacion_proceso SET ${column}=$1 WHERE id=-422003`,[value]);
     await error('excluye_'+column,()=>add(-422003),/no elegible/);await c.query('ROLLBACK TO SAVEPOINT exclusion');
   }
   await error('adicional_otra_tasa',()=>add(-422004),/no elegible/);
   await c.query('SAVEPOINT generic_bypass');
   await c.query(`UPDATE tb_compensacion_evento SET estado_evento='PENDIENTE' WHERE id=$1`,[second.id_evento]);
   await c.query("UPDATE tb_compensacion_referido SET estado_referido='PENDIENTE' WHERE id=$1",[second.id]);
   await error('generico_sin_operacion',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','',1000,1)",[second.id_evento]),/exactamente una operacion/);
   await c.query('ROLLBACK TO SAVEPOINT generic_bypass');
   await c.query('SAVEPOINT adicional_rechazado');
   await c.query("UPDATE tb_operacion_proceso SET nombre_estado='PAGADO' WHERE id=-422003");
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor.auth_user_id]);const rejected=await add(-422003);
   await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[reviewer.auth_user_id]);
   await error('rechazo_adicional_sin_motivo',()=>c.query("SELECT f_post_compensacion_referido_efectivizacion_resolver($1,'RECHAZADO','')",[rejected.id]),/motivo/);
   await c.query("SELECT f_post_compensacion_referido_efectivizacion_resolver($1,'RECHAZADO','No corresponde')",[rejected.id]);
   check('rechazo_no_revierte_referido',(await c.query('SELECT estado_referido FROM tb_compensacion_referido WHERE id=$1',[result.id])).rows[0].estado_referido,'VALIDADO');
   check('rechazo_no_genera_comision',Number((await c.query('SELECT count(*) n FROM tb_compensacion_referido_operacion WHERE id_evento=$1',[rejected.id])).rows[0].n),0);
   await c.query('ROLLBACK TO SAVEPOINT adicional_rechazado');
   await c.query('SAVEPOINT primer_mes_distinto');
   await c.query("UPDATE tb_compensacion_evento SET estado_evento='PENDIENTE' WHERE id=$1",[second.id_evento]);
   await c.query("UPDATE tb_compensacion_referido SET estado_referido='PENDIENTE' WHERE id=$1",[second.id]);
   await c.query(`INSERT INTO tb_operacion_proceso(id,id_cliente,tipo_servicio,nombre_estado,comision_servicio,monto_deposito_cliente,fecha_pagado)
     OVERRIDING SYSTEM VALUE VALUES(-422007,-421002,'EFECTIVIZACION','PAGADO',1,2000,'2027-02-12T15:00:00Z')`);
   await c.query("SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',-422007)",[second.id]);
   check('primera_comision_mes_operacion',(await c.query('SELECT periodo_imputacion::text p FROM tb_compensacion_evento WHERE id=$1',[second.id_evento])).rows[0].p,'2027-02-01');
   check('primera_conserva_tarifa',Number((await c.query('SELECT importe_aprobado FROM tb_compensacion_evento WHERE id=$1',[second.id_evento])).rows[0].importe_aprobado),8);
   await c.query('ROLLBACK TO SAVEPOINT primer_mes_distinto');
   const list=(await c.query("SELECT f_get_tb_compensacion_referido(p_id=>$1) v",[result.id])).rows[0].v;
   check('snapshot_monto',Number(list.items[0].operaciones[0].monto_operacion_snapshot),1000);
   check('resumen_completo',Number(list.resumen.importe_validado),24);
   check('registrador_visible',Number(list.items[0].id_usuario_registra),Number(ctx.actor));
   await c.query('UPDATE tb_usuario SET id_rol=2,flag_super_admin=false WHERE id=$1',[reviewer.id]);
   await c.query(`INSERT INTO tb_compensacion_acceso(id_usuario,recurso,alcance,puede_consultar,id_estado) VALUES($1,'EVIDENCIAS','PROPIO',true,$2)
    ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='PROPIO',puede_consultar=true,id_estado=EXCLUDED.id_estado`,[reviewer.id,ctx.estado]);
   await c.query("INSERT INTO tb_permiso_usuario(id,id_usuario,id_permiso_menu,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE SELECT -421010,$1,pm.id,$2,$3 FROM tb_permiso_menu pm WHERE pm.ruta='/compensaciones/referidos' ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=EXCLUDED.id_estado",[reviewer.id,ctx.estado,ctx.actor]);
   await c.query("INSERT INTO tb_permiso_usuario(id,id_usuario,id_permiso_menu,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE SELECT -421010,$1,pm.id,$2,$3 FROM tb_permiso_menu pm WHERE pm.ruta='/compensaciones/referidos' ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=EXCLUDED.id_estado",[reviewer.id,ctx.estado,ctx.actor]);
   await error('candidato_ajeno_denegado',()=>operation(result.id),/propios/);
   check('lista_ajena_vacia',(await c.query("SELECT f_get_tb_compensacion_referido(p_id=>$1) v",[result.id])).rows[0].v.total,0);
   await c.query('SET LOCAL ROLE authenticated');
   check('authenticated_respeta_alcance',(await c.query("SELECT f_get_tb_compensacion_referido(p_id=>$1) v",[result.id])).rows[0].v.total,0);
   await c.query('RESET ROLE');
   await c.query('SET LOCAL ROLE anon');await error('anon_denegado',()=>operation(result.id),/permission denied/);
   await error('anon_historial_denegado',()=>c.query('SELECT f_get_compensacion_referido_efectivizaciones($1)',[result.id]),/permission denied/);
   await error('anon_adicional_denegado',()=>add(-422003),/permission denied/);
   await error('anon_registro_denegado',()=>register(),/permission denied/);await c.query('RESET ROLE');
  });
  await c.query('ROLLBACK');
  const dir=artifactDir('referidos-simple');fs.writeFileSync(path.join(dir,'baseline.json'),JSON.stringify(baseline,null,2));
  if(process.argv.includes('--apply')){await c.query('BEGIN');await apply();await c.query("NOTIFY pgrst,'reload schema'");await c.query('COMMIT');}
  fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({environment:'development',checks,fixtureChecks:fixtureChecks.length,fixturesRolledBack:true,applied:process.argv.includes('--apply')},null,2));
  console.log(JSON.stringify({checks:checks.length+fixtureChecks.length,fixturesRolledBack:true,artifacts:path.relative(root,dir)}));
 }finally{await c.query('ROLLBACK').catch(()=>{});await c.end();}
}
run().catch(e=>{console.error(JSON.stringify({status:'failed',message:e.message,code:e.code}));process.exitCode=1;});
