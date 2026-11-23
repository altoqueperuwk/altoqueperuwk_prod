const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir } = require('./db-development.cjs');
const c = connection(process.argv[2]);
const dir = artifactDir('CONFIGURACION-HOY');
const report = { environment: 'development', applied: false, fixturesRolledBack: false, checks: [] };
const definitions = [
  ['20.compensaciones_seguridad_personal_funciones.sql','f_patch_tb_compensacion_jornada'],
  ['22.compensaciones_matriz_funciones.sql','f_post_compensacion_configuracion_guardar'],
].map(([file,name])=>({name,sql:fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8').match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;'))?.[0]}));
const check = (label,ok) => { if (!ok) throw Error(label); report.checks.push(label); };
const rpc = async(sql,args=[]) => {await c.query('SET LOCAL ROLE authenticated'); const v=(await c.query(sql,args.map(a=>Array.isArray(a)?JSON.stringify(a):a))).rows[0].v;await c.query('RESET ROLE');return v;};
(async()=>{try {
  await c.connect();
  report.baseline=(await c.query("SELECT oid::regprocedure::text signature,pg_get_functiondef(oid) definition,proacl::text acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[definitions.map(d=>d.name)])).rows;
  await c.query('BEGIN');for(const d of definitions){if(!d.sql)throw Error(d.name);await c.query(d.sql);}
  const actor=(await c.query('SELECT id,auth_user_id FROM tb_usuario WHERE (id_rol=1 OR flag_super_admin) AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1')).rows[0];
  await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor.auth_user_id,JSON.stringify({sub:actor.auth_user_id,role:'authenticated'})]);
  const pv=(await c.query("SELECT pv.id FROM tb_compensacion_plan_version pv JOIN tb_compensacion_plan p ON p.id=pv.id_plan WHERE p.codigo='PLAN_COMPENSACIONES_GENERAL' AND pv.estado_version='BORRADOR' ORDER BY pv.id DESC LIMIT 1")).rows[0];
  const today=(await c.query("SELECT (now() AT TIME ZONE 'America/Lima')::date::text d")).rows[0].d;
  const first=await rpc('SELECT f_post_compensacion_configuracion_guardar($1,$2) v',[pv.id,[]]);
  check('inicializa_sin_cambiar_tarifas',first.parametros_guardados===0);
  check('vigencia_hoy',first.tarifas_desde===today);
  const repeat=await rpc('SELECT f_post_compensacion_configuracion_guardar($1,$2) v',[pv.id,[]]);
  check('reintento_idempotente',repeat.id_guardado===first.id_guardado);
  check('reglas_disponibles_hoy',Number((await c.query('SELECT count(*) n FROM f_private_compensacion_reglas_fecha(1,$1)',[today])).rows[0].n)>0);
  const rule=(await c.query("SELECT id,monto FROM tb_compensacion_regla WHERE id_plan_version=$1 AND tipo_calculo='FIJO' AND monto>0 ORDER BY id LIMIT 1",[pv.id])).rows[0];
  const changed=await rpc('SELECT f_post_compensacion_configuracion_guardar($1,$2) v',[pv.id,[{tipo:'REGLA',id:Number(rule.id),anterior:rule.monto,valor:String(Number(rule.monto)+1)}]]);
  check('cambio_posterior_desde_hoy',changed.tarifas_desde===today&&changed.parametros_guardados===1);
  const jornada=(await c.query('SELECT id,minutos_tolerancia FROM tb_compensacion_jornada ORDER BY id LIMIT 1')).rows[0];
  await rpc('SELECT f_patch_tb_compensacion_jornada(p_id:=$1,p_minutos_tolerancia:=$2) v',[jornada.id,Number(jornada.minutos_tolerancia)+1]);
  check('horario_hoy',(await c.query('SELECT 1 FROM tb_compensacion_jornada_vigencia WHERE id_jornada=$1 AND fecha_desde=$2',[jornada.id,today])).rowCount===1);
  for(const estado of ['APROBADO','CERRADO']) {
    await c.query('SAVEPOINT protegido');
    await c.query("INSERT INTO tb_compensacion_periodo(periodo,nombre,id_usuario_abre,fecha_inicio,fecha_fin,estado_periodo,fecha_aprobacion,fecha_cierre) VALUES(date_trunc('month',$1::date)::date,'QA vigencia hoy',$3::bigint,date_trunc('month',$1::date)::date,(date_trunc('month',$1::date)+interval '1 month - 1 day')::date,$2::varchar,now(),CASE WHEN $2::varchar='CERRADO' THEN now() ELSE NULL END) ON CONFLICT(periodo) DO UPDATE SET estado_periodo=EXCLUDED.estado_periodo,fecha_aprobacion=EXCLUDED.fecha_aprobacion,fecha_cierre=EXCLUDED.fecha_cierre",[today,estado,actor.id]);
    await c.query('SAVEPOINT intento');let failed=false;try{await rpc('SELECT f_post_compensacion_configuracion_guardar($1,$2) v',[pv.id,[]]);}catch {failed=true;}
    await c.query('ROLLBACK TO SAVEPOINT intento');check('protege_'+estado,failed);await c.query('ROLLBACK TO SAVEPOINT protegido');
  }
  await c.query('ROLLBACK');report.fixturesRolledBack=true;
  await c.query('BEGIN');for(const d of definitions)await c.query(d.sql);await c.query("NOTIFY pgrst,'reload schema'");await c.query('COMMIT');report.applied=true;report.status='passed';
} catch(e) {try{await c.query('ROLLBACK');report.fixturesRolledBack=true;}catch{}report.status='failed';report.error=e.message;process.exitCode=1;
} finally {await c.end();fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({...report,baseline:undefined,artifacts:dir}));}})();
