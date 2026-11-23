// Exclusivamente desarrollo. Lote temporal propio; ninguna credencial Auth se crea.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const {connection, artifactDir} = require('./db-development.cjs');
const modulePath = process.argv[2];
const main = connection(modulePath);
const workers = [];
const tag = 'QA_REFERIDOS_45';
const ids = {user:-451001,collaborator:-451002,plan:-451003,version:-451004,assignment:-451005,rule:-451006,client:-451007};
const operationIds = [-451011,-451012,-451013,-451014,-451015];
const report = {environment:'development',checks:[],races:[],fixtureCommitted:false,cleaned:false};
let dir, admin, subject, fixture;
const save = () => fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
const check = (name,ok) => {if(!ok)throw Error(name);report.checks.push(name);};
const actor = (c,uid) => c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[uid]);
const value = async(c,sql,args=[]) => (await c.query(sql,args)).rows[0].v;
async function race(name,uid,jobs) {
  await main.query('BEGIN');
  const barrier=await main.query('SELECT id FROM tb_compensacion_periodo WHERE periodo=$1 FOR UPDATE',[report.month]);
  check(name+'_periodo_barrera_existe',barrier.rowCount===1);
  await main.query('SELECT id FROM tb_compensacion_referido WHERE id=$1 FOR UPDATE',[fixture.id]);
  const pending=jobs.map((job,i)=>(async()=>{
    const c=workers[i];await c.query('BEGIN');await c.query('SET LOCAL ROLE authenticated');await actor(c,uid);
    try{const result=await job(c);await c.query('COMMIT');return {ok:true,result};}
    catch(e){await c.query('ROLLBACK');return {ok:false,code:e.code,message:e.message};}
  })());
  let blocked=0;
  try{
    for(let i=0;i<30&&blocked<jobs.length;i++) {
      await main.query('SELECT pg_stat_clear_snapshot()');
      blocked=Number((await main.query("SELECT count(*) n FROM pg_stat_activity WHERE pid=ANY($1::int[]) AND wait_event_type='Lock'",[workers.slice(0,jobs.length).map(c=>c.pid)])).rows[0].n);
      if(blocked<jobs.length)await new Promise(r=>setTimeout(r,50));
    }
  } finally {await main.query('COMMIT');}
  const results=await Promise.all(pending);report.races.push({name,connections:jobs.length,blockedBeforeRelease:blocked,results});save();
  check(name+'_solapamiento_confirmado',blocked===jobs.length);
  check(name+'_sin_deadlock_timeout',results.every(x=>x.ok||x.code==='P0001'));
  return results;
}
async function seed() {
  await main.query('BEGIN');
  try {
    const tables={user:'tb_usuario',collaborator:'tb_compensacion_colaborador',plan:'tb_compensacion_plan',version:'tb_compensacion_plan_version',assignment:'tb_compensacion_asignacion',rule:'tb_compensacion_regla',client:'tb_cliente'};
    for(const [key,table] of Object.entries(tables))check('id_libre_'+key,Number((await main.query(`SELECT count(*) n FROM ${table} WHERE id=$1`,[ids[key]])).rows[0].n)===0);
    check('operaciones_libres',Number((await main.query('SELECT count(*) n FROM tb_operacion_proceso WHERE id=ANY($1::bigint[])',[operationIds])).rows[0].n)===0);
    const cat=(await main.query(`SELECT (SELECT id FROM tb_estado WHERE upper(nombre)='ACTIVO' ORDER BY id LIMIT 1) estado,
      (SELECT id FROM tb_sucursal ORDER BY id LIMIT 1) sede,
      (SELECT id FROM tb_compensacion_cargo WHERE codigo='ATENCION_CLIENTE') cargo,
      (SELECT id FROM tb_compensacion_jornada WHERE codigo='GENERAL_LUN_SAB_09_18') jornada,
      (SELECT id FROM tb_compensacion_concepto WHERE codigo='COMISION_REFERIDO') concepto,
      (SELECT id FROM tb_compensacion_evento_tipo WHERE codigo='REFERIDO') tipo,
      to_char(date_trunc('month',now() AT TIME ZONE 'America/Lima'),'YYYY-MM-DD') mes`)).rows[0];
    check('catalogos_disponibles',Object.values(cat).every(x=>x!=null));report.month=cat.mes;
    // Perfil sintético sin identidad en auth.users: no puede iniciar sesión ni recibir invitaciones.
    subject=crypto.randomUUID();
    await main.query(`INSERT INTO tb_usuario(id,username,email,nombre,auth_user_id,id_rol,id_estado) OVERRIDING SYSTEM VALUE
      VALUES($1,$2,$3,'[FICTICIO QA] Referente 45',$4,2,$5)`,[ids.user,tag,tag.toLowerCase()+'@example.invalid',subject,cat.estado]);
    await main.query(`INSERT INTO tb_compensacion_acceso(id_usuario,recurso,alcance,puede_consultar,puede_registrar,id_estado,id_usuario_registra)
      VALUES($1,'EVIDENCIAS','PROPIO',true,true,$2,$3)`,[ids.user,cat.estado,admin.id]);
    await main.query(`INSERT INTO tb_compensacion_plan(id,codigo,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES($1,$2,'[FICTICIO QA] Referidos 45',$3,$4)`,[ids.plan,tag,cat.estado,admin.id]);
    await main.query(`INSERT INTO tb_compensacion_plan_version(id,id_plan,numero_version,fecha_inicio,estado_version,fecha_publicacion,id_usuario) OVERRIDING SYSTEM VALUE VALUES($1,$2,1,'2020-01-01','PUBLICADA',now(),$3)`,[ids.version,ids.plan,admin.id]);
    await main.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,porcentaje,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES($1,$2,$3,'PORCENTAJE',0.4,$4,$5)`,[ids.rule,ids.version,cat.concepto,cat.estado,admin.id]);
    await main.query(`INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES($1,$2,$3,'Ficticio','[FICTICIO QA] Referente 45','2020-01-01',$4,$5)`,[ids.collaborator,ids.user,tag,cat.estado,admin.id]);
    await main.query(`INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES($1,$2,$3,$4,$5,$6,'2020-01-01',$7,$8)`,[ids.assignment,ids.collaborator,cat.cargo,cat.sede,cat.jornada,ids.plan,cat.estado,admin.id]);
    await main.query(`INSERT INTO tb_cliente(id,tipo_documento,numero_documento,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES($1,1,'99994501','[FICTICIO QA] Cliente Referidos 45',$2,$3)`,[ids.client,cat.estado,admin.id]);
    await actor(main,subject);
    fixture=await value(main,`SELECT f_post_tb_compensacion_referido($1,$2,$3,($4::date+time '09:00') AT TIME ZONE 'America/Lima', $5::text,'[{"tipo":"DECLARACION_REFERIDO"}]'::jsonb,$5::varchar) v`,[cat.tipo,ids.client,ids.collaborator,cat.mes,tag]);
    await value(main,'SELECT f_post_tb_compensacion_evento_enviar($1) v',[fixture.id_evento]);
    for(let i=0;i<operationIds.length;i++)await main.query(`INSERT INTO tb_operacion_proceso(id,id_cliente,tipo_servicio,nombre_estado,comision_servicio,monto_deposito_cliente,fecha_pagado,nombre_banco_cliente,codigo_operacion_deposito_cliente,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES($1,$2,'EFECTIVIZACION','PAGADO',1,$3,($4::date+$5::int+time '10:00') AT TIME ZONE 'America/Lima',$6,$7,$8)`,[operationIds[i],ids.client,(i+1)*1000,cat.mes,i+1,['BCP','BBVA','Interbank','BCP','BBVA'][i],tag+'_'+i,ids.user]);
    await main.query('COMMIT');report.fixtureCommitted=true;report.fixture={...fixture,...ids,operationIds};save();
  }catch(e){await main.query('ROLLBACK');throw e;}
}
async function closeTest() {
  // El cierre se prueba bajo ROLLBACK, con un mes ficticio sin operaciones ajenas.
  await main.query('BEGIN');
  const month='2038-02-01';
  const assignmentHash=(await main.query("SELECT md5(coalesce(string_agg(row_to_json(a)::text,'' ORDER BY id),'')) hash FROM tb_compensacion_asignacion a WHERE id<>$1",[ids.assignment])).rows[0].hash;
  try{
    await actor(main,admin.auth_user_id);
    check('mes_cierre_libre',Number((await main.query('SELECT count(*) n FROM tb_compensacion_periodo WHERE periodo=$1',[month])).rows[0].n)===0);
    check('mes_cierre_sin_eventos_ajenos',Number((await main.query('SELECT count(*) n FROM tb_compensacion_evento WHERE periodo_imputacion=$1',[month])).rows[0].n)===0);
    // Nunca se cambia una asignación ajena para forzar el cierre.
    const unrelated=Number((await main.query(`SELECT count(*) n FROM tb_compensacion_asignacion
      WHERE id<>$1 AND fecha_inicio<='2038-02-28' AND (fecha_fin IS NULL OR fecha_fin>='2038-02-01')`,[ids.assignment])).rows[0].n);
    check('mes_cierre_sin_asignaciones_ajenas',unrelated===0);
    report.closeIsolation={unrelatedAssignments:unrelated,rolledBack:false};
    await main.query('UPDATE tb_compensacion_asignacion SET fecha_inicio=$1,fecha_fin=($1::date+interval \'1 month\'-interval \'1 day\')::date WHERE id=$2',[month,ids.assignment]);
    await main.query(`INSERT INTO tb_compensacion_regla(id_plan_version,id_concepto,tipo_calculo,monto,id_estado,id_usuario)
      SELECT $1,c.id,'FIJO',1200,u.id_estado,$2 FROM tb_compensacion_concepto c CROSS JOIN tb_usuario u
      WHERE c.codigo='SUELDO_BASE' AND u.id=$2`,[ids.version,admin.id]);
    const period=await value(main,"SELECT f_post_tb_compensacion_periodo_abrir($1,'[FICTICIO QA] Cierre Referidos 45','America/Lima') v",[month]);
    const evs=(await main.query('SELECT id FROM tb_compensacion_evento WHERE id_colaborador_beneficiario=$1',[ids.collaborator])).rows.map(x=>x.id);
    await main.query(`UPDATE tb_compensacion_evento SET fecha_evento='2038-02-10T15:00Z',periodo_imputacion=$1 WHERE id=ANY($2::bigint[])`,[month,evs]);
    await main.query(`INSERT INTO tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario)
      SELECT $1,$2,d::date,'COMPLETO','MANUAL',$3 FROM generate_series('2038-02-01'::timestamp,'2038-02-28'::timestamp,interval '1 day') d WHERE extract(isodow FROM d)<7`,[ids.collaborator,ids.assignment,admin.id]);
    await actor(main,subject);
    const pending=(await main.query("SELECT id FROM tb_compensacion_evento WHERE id=ANY($1::bigint[]) AND estado_evento='PENDIENTE'",[evs])).rows;
    await actor(main,admin.auth_user_id);
    for(const e of pending)await value(main,"SELECT f_post_compensacion_referido_efectivizacion_resolver($1,'RECHAZADO','Cierre ficticio: no corresponde') v",[e.id]);
    // Se calcula como admin; checker sintético recibe permiso solo dentro de esta transacción.
    const liq=await value(main,"SELECT f_post_tb_compensacion_liquidacion_calcular($1,$2,'FICTICIO QA REFERIDOS 45') v",[period.id,ids.collaborator]);
    await main.query(`INSERT INTO tb_compensacion_acceso(id_usuario,recurso,alcance,puede_consultar,puede_aprobar,id_estado,id_usuario_registra)
      SELECT $1,'LIQUIDACIONES','PROPIO',true,true,id_estado,$2 FROM tb_usuario WHERE id=$1`,[ids.user,admin.id]);
    await actor(main,subject);
    await value(main,"SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'Revisión ficticia') v",[liq.id]);
    await actor(main,admin.auth_user_id);
    const pre=await value(main,'SELECT f_get_tb_compensacion_cierre_prevalidar($1,false) v',[period.id]);
    if(!pre.puede_cerrar)throw Error('Prevalidación cierre ficticio: '+JSON.stringify(pre.bloqueos));
    const closed=await value(main,'SELECT f_post_tb_compensacion_cierre($1,false) v',[period.id]);
    check('cierre_creado',closed.creado===true);
    check('cierre_comision_conciliada',Number(closed.totales.total_comisiones)===Number(liq.total_comisiones));
    check('cierre_solo_comisiones_fixture',Number(liq.total_comisiones)===report.commission);
    check('eventos_aprobados_liquidados',Number((await main.query("SELECT count(*) n FROM tb_compensacion_evento WHERE id=ANY($1::bigint[]) AND estado_evento='LIQUIDADO'",[evs])).rows[0].n)===(await main.query('SELECT count(*) n FROM tb_compensacion_referido_operacion WHERE id_referido=$1',[fixture.id])).rows[0].n*1);
    const financial=await value(main,'SELECT f_get_tb_compensacion_reporte_financiero($1,NULL,$2) v',[period.id,ids.collaborator]);
    check('reporte_fuente_cerrada',financial.id_cierre===closed.id_cierre&&financial.fuente==='CIERRE');
    check('reporte_cerrado_comision',Number(financial.resumen.total_comisiones)===Number(liq.total_comisiones));
    await main.query('UPDATE tb_compensacion_evento SET importe_aprobado=importe_aprobado+100 WHERE id=$1',[fixture.id_evento]);
    const immutable=await value(main,'SELECT f_get_tb_compensacion_reporte_financiero($1,NULL,$2) v',[period.id,ids.collaborator]);
    check('snapshot_no_depende_evento_vivo',Number(immutable.resumen.total_comisiones)===Number(liq.total_comisiones));
    const again=await value(main,'SELECT f_post_tb_compensacion_cierre($1,false) v',[period.id]);
    check('reintento_cierre_no_duplica',again.creado===false&&again.id_cierre===closed.id_cierre);
    report.close={period:month,commission:Number(liq.total_comisiones),source:financial.fuente};
  } finally {
    await main.query('ROLLBACK');if(report.closeIsolation)report.closeIsolation.rolledBack=true;
    check('asignaciones_ajenas_restauradas',(await main.query("SELECT md5(coalesce(string_agg(row_to_json(a)::text,'' ORDER BY id),'')) hash FROM tb_compensacion_asignacion a WHERE id<>$1",[ids.assignment])).rows[0].hash===assignmentHash);
    check('cierre_futuro_no_persistido',Number((await main.query('SELECT count(*) n FROM tb_compensacion_periodo WHERE periodo=$1',[month])).rows[0].n)===0);
    save();
  }
}
async function cleanup() {
  await main.query('BEGIN');
  try{
    const owned=(await main.query('SELECT codigo FROM tb_compensacion_plan WHERE id=$1 FOR UPDATE',[ids.plan])).rows[0];
    if(!owned){await main.query('ROLLBACK');return;}
    if(owned.codigo!==tag)throw Error('Propiedad de lote no coincide');
    const evs=(await main.query('SELECT id FROM tb_compensacion_evento WHERE id_colaborador_beneficiario=$1',[ids.collaborator])).rows.map(x=>x.id);
    const refs=(await main.query('SELECT id FROM tb_compensacion_referido WHERE id_colaborador_referente=$1',[ids.collaborator])).rows.map(x=>x.id);
    for(const table of ['tb_compensacion_evento_revision','tb_compensacion_evento_referencia'])await main.query(`DELETE FROM ${table} WHERE id_evento=ANY($1::bigint[])`,[evs]);
    await main.query('DELETE FROM tb_compensacion_referido_operacion WHERE id_referido=ANY($1::bigint[])',[refs]);
    await main.query('DELETE FROM tb_compensacion_referido_his WHERE id=ANY($1::bigint[])',[refs]);
    await main.query('DELETE FROM tb_compensacion_referido WHERE id=ANY($1::bigint[])',[refs]);
    await main.query('DELETE FROM tb_compensacion_evento_his WHERE id=ANY($1::bigint[])',[evs]);
    await main.query('DELETE FROM tb_compensacion_evento WHERE id=ANY($1::bigint[])',[evs]);
    await main.query('DELETE FROM tb_compensacion_acceso_his WHERE id_usuario=$1',[ids.user]);
    await main.query('DELETE FROM tb_compensacion_acceso WHERE id_usuario=$1',[ids.user]);
    for(const [table,keys] of [['tb_operacion_proceso',operationIds],['tb_cliente',[ids.client]],['tb_compensacion_asignacion',[ids.assignment]],['tb_compensacion_colaborador',[ids.collaborator]],['tb_compensacion_regla',[ids.rule]],['tb_compensacion_plan_version',[ids.version]],['tb_compensacion_plan',[ids.plan]],['tb_usuario',[ids.user]]]){
      if((await main.query('SELECT to_regclass($1) t',['public.'+table+'_his'])).rows[0].t)await main.query(`DELETE FROM ${table}_his WHERE id=ANY($1::bigint[])`,[keys]);
      await main.query(`DELETE FROM ${table} WHERE id=ANY($1::bigint[])`,[keys]);
      check('limpieza_'+table,Number((await main.query(`SELECT count(*) n FROM ${table} WHERE id=ANY($1::bigint[])`,[keys])).rows[0].n)===0);
    }
    await main.query('COMMIT');report.cleaned=true;save();
  }catch(e){await main.query('ROLLBACK');throw e;}
}
(async()=>{
  dir=artifactDir('referidos-concurrencia');
  try{
    await main.connect();
    if(process.argv.includes('--cleanup')){await cleanup();return;}
    admin=(await main.query("SELECT id,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND(id_rol=1 OR flag_super_admin) ORDER BY id LIMIT 1")).rows[0];
    if(!admin)throw Error('Falta admin existente');await seed();
    for(let i=0;i<6;i++){const c=connection(modulePath);await c.connect();c.pid=(await c.query('SELECT pg_backend_pid() pid')).rows[0].pid;workers.push(c);}
    const initial=await race('primera_validacion',admin.auth_user_id,workers.map(()=>c=>value(c,"SELECT f_post_tb_compensacion_referido_resolver($1,'APROBADO',$2) v",[fixture.id,operationIds[0]])));
    check('primera_una_aprobacion',initial.filter(x=>x.ok).length===1);
    check('primera_reintentos_denegados',initial.filter(x=>!x.ok).every(x=>/pendiente/i.test(x.message)));
    const registrations=await race('alta_idempotente',subject,workers.map(()=>c=>value(c,'SELECT f_post_compensacion_referido_efectivizacion($1,$2) v',[fixture.id,operationIds[1]])));
    check('alta_todos_mismo_evento',registrations.every(x=>x.ok)&&new Set(registrations.map(x=>x.result.id)).size===1);
    const extra=registrations[0].result.id;
    const approvals=await race('aprobacion_adicional',admin.auth_user_id,workers.map(()=>c=>value(c,"SELECT f_post_compensacion_referido_efectivizacion_resolver($1,'APROBADO','QA concurrente') v",[extra])));
    check('adicional_una_aprobacion',approvals.filter(x=>x.ok).length===1);
    check('adicional_reintentos_denegados',approvals.filter(x=>!x.ok).every(x=>/pendiente/i.test(x.message)));
    const distinct=await race('altas_distintas',subject,[2,3].map(i=>c=>value(c,'SELECT f_post_compensacion_referido_efectivizacion($1,$2) v',[fixture.id,operationIds[i]])));
    check('altas_distintas_ambas_pendientes',distinct.every(x=>x.ok&&x.result.estado_evento==='PENDIENTE')&&new Set(distinct.map(x=>x.result.id)).size===2);
    const mixed=distinct[0].result;
    const decisions=await race('aprobar_contra_rechazar',admin.auth_user_id,workers.map((_,i)=>c=>value(c,'SELECT f_post_compensacion_referido_efectivizacion_resolver($1,$2,$3) v',[mixed.id,i%2?'RECHAZADO':'APROBADO','QA concurrente'])));
    check('decision_terminal_unica',decisions.filter(x=>x.ok).length===1);
    check('decision_perdedora_no_sobrescribe',decisions.filter(x=>!x.ok).every(x=>/pendiente/i.test(x.message)));
    await main.query('BEGIN');await actor(main,subject);
    const reject=distinct[1].result;
    await value(main,'SELECT f_post_compensacion_referido_efectivizacion($1,$2) v',[fixture.id,operationIds[4]]);
    await actor(main,admin.auth_user_id);await value(main,"SELECT f_post_compensacion_referido_efectivizacion_resolver($1,'RECHAZADO','QA: no corresponde') v",[reject.id]);
    const history=await value(main,'SELECT f_get_compensacion_referido_efectivizaciones($1,1,20) v',[fixture.id]);
    check('historial_cinco_eventos',history.total===5);
    check('historial_un_pendiente',history.items.filter(x=>x.estado_evento==='PENDIENTE').length===1);
    const snapshots=(await main.query('SELECT count(*) n,sum(importe_comision) total FROM tb_compensacion_referido_operacion WHERE id_referido=$1',[fixture.id])).rows[0];
    check('snapshots_solo_aprobados',Number(snapshots.n)===history.items.filter(x=>x.estado_evento==='APROBADO').length);
    report.commission=Number(snapshots.total);await main.query('COMMIT');save();
    await closeTest();report.status='passed';save();
    if(process.argv.includes('--hold-dom')){
      console.log(JSON.stringify({status:'ready_for_dom',artifact:dir,fixture:fixture.id,commission:report.commission}));
      // Compatible con terminal sin stdin: crear release-dom en el directorio de evidencia.
      // Caduca en diez minutos y siempre pasa por finally/cleanup.
      await new Promise(resolve=>{const started=Date.now();const timer=setInterval(()=>{
        if(fs.existsSync(path.join(dir,'release-dom'))||Date.now()-started>=600000){clearInterval(timer);resolve();}
      },500);});
    }
  }catch(e){await main.query('ROLLBACK').catch(()=>{});report.status='failed';report.error={message:e.message,code:e.code};process.exitCode=1;}
  finally{for(const c of workers)await c.end().catch(()=>{});if(report.fixtureCommitted)try{await cleanup();}catch(e){report.cleanupError=e.message;process.exitCode=1;}save();console.log(JSON.stringify({status:report.status,checks:report.checks.length,cleaned:report.cleaned,error:report.error,cleanupError:report.cleanupError,artifacts:dir}));await main.end().catch(()=>{});}
})();
