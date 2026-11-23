const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const c = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const grantTests = process.argv.includes('--grant-test-users');
const core = fs.readFileSync(path.join(root,'backend/backend_implementacion/01.core_catalogos_permisos.sql'),'utf8');
const helper = core.match(/CREATE OR REPLACE FUNCTION public\.f_private_compensacion_atc_ruta_permitida\([\s\S]*?\n\$\$;/)[0];
const source = helper + '\n' + fs.readFileSync(path.join(root,'backend/backend_implementacion/44.compensaciones_atenciones.sql'),'utf8') + '\n' + fs.readFileSync(path.join(root,'backend/backend_implementacion/43.compensaciones_atc_bonos_seguimiento.sql'),'utf8');
const report = { applied:false, environment:'development', checks:[], sha256:hash(source), grants:[] };
const check = (name, condition) => { if (!condition) throw Error(name); report.checks.push(name); };
(async()=>{
  const dir = artifactDir('atc-perfil-atenciones');
  const actor = async (id) => {
    await c.query('RESET ROLE');
    const user = (await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1',[id])).rows[0];
    await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[user.auth_user_id]);
    await c.query('SET LOCAL ROLE authenticated');
  };
  const deny = async (sql,args,pattern) => {
    await c.query('SAVEPOINT negative'); let blocked=false;
    try { await c.query(sql,args); } catch(e) { blocked=pattern.test(e.message); }
    await c.query('ROLLBACK TO SAVEPOINT negative'); check('rechazo_'+report.checks.length,blocked);
  };
  try {
    await c.connect(); await c.query('BEGIN');
    await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
    const backup = (await c.query("SELECT pg_get_functiondef(oid) definition,proacl::text FROM pg_proc WHERE pronamespace='public'::regnamespace AND (proname LIKE '%compensacion_atencion%' OR proname IN('f_private_compensacion_atc_ruta_permitida','f_get_compensacion_atc_bono_seguimiento'))")).rows;
    fs.writeFileSync(path.join(dir,'respaldo.private.json'),JSON.stringify(backup,null,2));
    fs.writeFileSync(path.join(dir,'despliegue.sql'),source);
    await c.query(source);
    const menu=(await c.query("SELECT id FROM tb_permiso_menu WHERE ruta='/compensaciones/atenciones'")).rows[0].id;
    const grant = async (id) => {
      await c.query('RESET ROLE');
      const exists=(await c.query('SELECT id,id_estado FROM tb_permiso_usuario WHERE id_usuario=$1 AND id_permiso_menu=$2',[id,menu])).rows;
      await actor(20);
      if (!exists.length) { await c.query('SELECT f_post_tb_permiso_usuario($1,$2,1,20)',[id,menu]); return true; }
      if (Number(exists[0].id_estado)!==1) { await c.query('SELECT f_patch_tb_permiso_usuario(p_id=>$1,p_id_estado=>1,p_id_usuario_registra=>20)',[exists[0].id]); return true; }
      return false;
    };
    // Solo usuarios de ejemplo explícitos; nunca se clonan permisos a todo el rol.
    if (grantTests) for (const id of [20,24,30]) if(await grant(id)) report.grants.push(id);
    await c.query('RESET ROLE'); await c.query('SAVEPOINT fixtures');
    for (const id of [20,24,30]) await grant(id);
    await c.query('RESET ROLE');
    const op=async(owner,state,service,parent=null)=> (await c.query(`INSERT INTO tb_operacion_proceso(id_usuario,id_usuario_solicitud,id_usuario_gestor,nombre_estado,tipo_servicio,codigo_operacion_deposito_cliente,nombre_cliente,dni_cliente,monto_deposito_cliente,fecha_pagado,fecha_deposito_cliente,id_operacion_padre)
      VALUES($1,$1,8,$2,$3,$4,'QA ficticio rollback','99990001',100,now(),now(),$5) RETURNING id`,[owner,state,service,'QA-ATC-'+Date.now()+Math.random(),parent])).rows[0].id;
    const own=await op(24,'PAGADO','EFECTIVIZACION');
    const pending=await op(24,'PENDIENTE','POS');
    const foreign=await op(30,'PAGADO','PAGO_DEUDA');
    const registeredByAdmin=await op(20,'PAGADO','POS');
    const rootOp=await op(24,'DERIVADO','EFECTIVIZACION');
    const child=await op(8,'PAGADO','EFECTIVIZACION',rootOp);
    const late=await op(20,'PAGADO','EFECTIVIZACION');
    const noDate=await op(20,'PAGADO','POS');
    const dates=(await c.query(`UPDATE tb_operacion_proceso SET fecha_deposito_cliente=
      ((date_trunc('month',now() AT TIME ZONE 'America/Lima') - interval '1 second') AT TIME ZONE 'America/Lima')
      WHERE id=$1 RETURNING fecha_deposito_cliente,
      (fecha_deposito_cliente AT TIME ZONE 'America/Lima')::date::text mes`,[late])).rows[0];
    await c.query('UPDATE tb_operacion_proceso SET fecha_deposito_cliente=NULL WHERE id=$1',[noDate]);
    await c.query("UPDATE tb_operacion_proceso SET fecha_deposito_cliente=now()+interval '1 day' WHERE id=$1",[child]);
    await c.query("UPDATE tb_operacion_proceso SET codigo_operacion_deposito_cliente=NULL,dni_cliente=NULL,nombre_cliente=NULL WHERE id=$1",[child]);
    const rootCode=(await c.query('SELECT codigo_operacion_deposito_cliente codigo FROM tb_operacion_proceso WHERE id=$1',[rootOp])).rows[0].codigo;
    const rootDeposit=(await c.query('SELECT fecha_deposito_cliente fecha FROM tb_operacion_proceso WHERE id=$1',[rootOp])).rows[0].fecha;
    const ownCode=(await c.query('SELECT codigo_operacion_deposito_cliente codigo FROM tb_operacion_proceso WHERE id=$1',[own])).rows[0].codigo;
    const foreignCode=(await c.query('SELECT codigo_operacion_deposito_cliente codigo FROM tb_operacion_proceso WHERE id=$1',[foreign])).rows[0].codigo;
    const adminCode=(await c.query('SELECT codigo_operacion_deposito_cliente codigo FROM tb_operacion_proceso WHERE id=$1',[registeredByAdmin])).rows[0].codigo;
    const legacyClaim=(await c.query(`INSERT INTO tb_compensacion_atencion
      (id_operacion_raiz,id_operacion_pagada,id_usuario_asesor,fecha_atencion,operacion_snapshot)
      VALUES($1,$1,24,now(),jsonb_build_object('fecha',now(),'codigo','QA legado')) RETURNING id,fecha_atencion`,[late])).rows[0];
    await c.query(source);
    const migrated=(await c.query('SELECT * FROM tb_compensacion_atencion WHERE id=$1',[legacyClaim.id])).rows[0];
    check('migracion_fecha_historica',new Date(migrated.fecha_atencion).getTime()===new Date(dates.fecha_deposito_cliente).getTime());
    check('migracion_conserva_fecha_anterior',new Date(migrated.operacion_snapshot.fecha_anterior).getTime()===new Date(legacyClaim.fecha_atencion).getTime());
    await c.query(source);
    const repeated=(await c.query('SELECT operacion_snapshot FROM tb_compensacion_atencion WHERE id=$1',[legacyClaim.id])).rows[0];
    check('migracion_idempotente',repeated.operacion_snapshot.fecha_anterior===migrated.operacion_snapshot.fecha_anterior);
    await actor(24);
    await deny('SELECT f_post_compensacion_atencion($1)',[noDate],/fecha_deposito_cliente/);
    const lateClaim=(await c.query('SELECT f_post_compensacion_atencion($1) v',[late])).rows[0].v;
    check('pago_siguiente_mes_conserva_fecha_deposito',new Date(lateClaim.fecha_atencion).getTime()===new Date(dates.fecha_deposito_cliente).getTime());
    const previous=(await c.query('SELECT f_get_compensacion_atenciones($1::date) v',[dates.mes])).rows[0].v;
    check('registro_mes_anterior_permitido',previous.items.some(x=>x.id===lateClaim.id && x.contabiliza));
    const thisMonth=(await c.query('SELECT f_get_compensacion_atenciones(CURRENT_DATE) v')).rows[0].v;
    check('no_se_imputa_al_mes_de_pago',!thisMonth.items.some(x=>x.id===lateClaim.id));
    const searchOwn=(await c.query('SELECT f_get_compensacion_atencion_operaciones($1) v',[ownCode])).rows[0].v;
    check('buscador_pagada_propia',searchOwn.some(x=>Number(x.id)===Number(own)));
    const byDni=(await c.query('SELECT f_get_compensacion_atencion_operaciones(NULL::text,$1) v',['99990001'])).rows[0].v;
    check('buscador_solo_dni',byDni.some(x=>Number(x.id)===Number(own)));
    const both=(await c.query('SELECT f_get_compensacion_atencion_operaciones($1,$2) v',[ownCode,'99990001'])).rows[0].v;
    check('buscador_ambos',both.length===1 && Number(both[0].id)===Number(own));
    check('buscador_ambos_no_es_or',(await c.query('SELECT f_get_compensacion_atencion_operaciones($1,$2) v',[ownCode,'99990002'])).rows[0].v.length===0);
    const derivedSearch=(await c.query('SELECT f_get_compensacion_atencion_operaciones($1,$2) v',[rootCode,'99990001'])).rows[0].v;
    check('derivada_usa_codigo_dni_origen',derivedSearch.some(x=>Number(x.id)===Number(child) && x.codigo===rootCode && x.dni==='99990001'));
    await deny('SELECT f_get_compensacion_atencion_operaciones(NULL::text,NULL::text)',[],/Ingresa DNI/);
    await deny('SELECT f_get_compensacion_atencion_operaciones(NULL::text,$1)',['123'],/8 digitos/);
    await deny('SELECT f_get_compensacion_atencion_operaciones($1,NULL::text)',['12'],/entre 3 y 100/);
    await deny('SELECT f_post_compensacion_atencion($1)',[pending],/pagada/);
    for (const [id,code,label] of [[foreign,foreignCode,'otro_asesor'],[registeredByAdmin,adminCode,'administrador']]) {
      const available=(await c.query('SELECT f_get_compensacion_atencion_operaciones($1,$2) v',[code,'99990001'])).rows[0].v;
      check('busqueda_origen_'+label,available.some(x=>Number(x.id)===Number(id)));
      const claimed=(await c.query('SELECT f_post_compensacion_atencion($1) v',[id])).rows[0].v;
      check('registro_origen_'+label,Number(claimed.id_usuario_asesor)===24);
    }
    const a=(await c.query('SELECT f_post_compensacion_atencion($1) v',[own])).rows[0].v;
    const again=(await c.query('SELECT f_post_compensacion_atencion($1) v',[own])).rows[0].v;
    check('idempotencia',a.id===again.id);
    check('buscador_excluye_reclamada',(await c.query('SELECT f_get_compensacion_atencion_operaciones($1) v',[ownCode])).rows[0].v.length===0);
    const derived=(await c.query('SELECT f_post_compensacion_atencion($1) v',[child])).rows[0].v;
    check('derivada_fecha_fuente_archivo_raiz',new Date(derived.fecha_atencion).getTime()===new Date(rootDeposit).getTime());
    const rootAgain=(await c.query('SELECT f_post_compensacion_atencion($1) v',[rootOp])).rows[0].v;
    check('derivada_no_duplica',derived.id===rootAgain.id);
    await deny('SELECT f_patch_compensacion_atencion_liberar($1,$2)',[a.id,'Intento asesor'],/administrador/);
    await deny('SELECT * FROM tb_compensacion_atencion',[],/permission denied/);
    await actor(30);
    const ownList=(await c.query('SELECT f_get_compensacion_atenciones(CURRENT_DATE) v')).rows[0].v;
    check('aislamiento',!ownList.items.some(x=>x.id===a.id));
    await deny('SELECT f_post_compensacion_atencion($1)',[own],/atencion vigente/);
    check('otro_asesor_no_encuentra_reclamada',(await c.query('SELECT f_get_compensacion_atencion_operaciones($1) v',[ownCode])).rows[0].v.length===0);
    await actor(20);
    await deny('SELECT f_patch_compensacion_atencion_liberar($1,$2)',[a.id,''],/motivo/);
    await c.query('SELECT f_patch_compensacion_atencion_liberar($1,$2)',[a.id,'QA correccion auditada']);
    await actor(30);
    check('liberada_disponible_para_otro_asesor',(await c.query('SELECT f_get_compensacion_atencion_operaciones($1) v',[ownCode])).rows[0].v.length===1);
    const reassigned=(await c.query('SELECT f_post_compensacion_atencion($1) v',[own])).rows[0].v;
    check('liberada_registrable_por_otro_asesor',Number(reassigned.id_usuario_asesor)===30 && reassigned.id!==a.id);
    await actor(20);
    await c.query('SELECT f_patch_compensacion_atencion_liberar($1,$2)',[reassigned.id,'QA retorno auditado']);
    await actor(24);
    const next=(await c.query('SELECT f_post_compensacion_atencion($1) v',[own])).rows[0].v;
    check('historial_nueva_vinculacion',next.id!==a.id);
    const all=(await c.query('SELECT f_get_compensacion_atenciones(CURRENT_DATE) v')).rows[0].v;
    check('liberacion_no_cuenta',all.items.find(x=>x.id===a.id)?.contabiliza===false);
    await c.query('RESET ROLE'); await c.query("UPDATE tb_operacion_proceso SET nombre_estado='ANULADO' WHERE id=$1",[own]);
    await actor(24);
    const annulled=(await c.query('SELECT f_get_compensacion_atenciones(CURRENT_DATE) v')).rows[0].v;
    check('anulada_no_cuenta',annulled.items.find(x=>x.id===next.id)?.contabiliza===false);
    const monthly=(await c.query("SELECT f_get_compensacion_atc_bono_seguimiento('COLABORADOR_MES_ATENCIONES',CURRENT_DATE) v")).rows[0].v;
    check('contador_mensual_fuente_web',monthly.estado==='SEGUIMIENTO' && monthly.fuente==='ATENCIONES_WEB_OPERACIONES_V1');
    check('contador_mensual_concilia',monthly.atenciones_validas===annulled.validas);
    await c.query('RESET ROLE'); await c.query('DELETE FROM tb_operacion_proceso WHERE id=$1',[own]);
    await actor(24);
    const removed=(await c.query('SELECT f_get_compensacion_atenciones(CURRENT_DATE) v')).rows[0].v;
    check('operacion_eliminada_conserva_historial_sin_contar',removed.items.find(x=>x.id===next.id)?.contabiliza===false);
    await c.query('RESET ROLE'); await c.query('SAVEPOINT revoke_route');
    await c.query('DELETE FROM tb_permiso_usuario WHERE id_usuario=24 AND id_permiso_menu=$1',[menu]);
    await actor(24); await deny('SELECT f_get_compensacion_atencion_contexto()',[],/Sin acceso/);
    await c.query('ROLLBACK TO SAVEPOINT revoke_route');
    await c.query('SET LOCAL ROLE anon'); await deny('SELECT f_get_compensacion_atencion_contexto()',[],/permission denied/);
    await c.query('ROLLBACK TO SAVEPOINT fixtures');
    await c.query('RESET ROLE');
    await c.query(apply?'COMMIT':'ROLLBACK');
    report.applied=apply; report.status=apply?'applied_development':'validated_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify({...report,artifact:dir}));
  } catch(e) { await c.query('ROLLBACK').catch(()=>{}); fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,error:e.message},null,2)); console.error(e.message); process.exitCode=1; }
  finally { await c.end(); }
})();
