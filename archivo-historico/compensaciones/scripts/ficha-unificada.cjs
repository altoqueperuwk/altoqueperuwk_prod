const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir } = require('./db-development.cjs');
const c = connection(process.argv[2]);
const dir = artifactDir('FICHA-UNIFICADA');
const name = 'f_post_compensacion_colaborador_ficha';
const sql = fs.readFileSync(path.join(root,'backend/backend_implementacion/20.compensaciones_seguridad_personal_funciones.sql'),'utf8').match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;'))[0];
const report = { environment:'development', checks:[], applied:false };
const check = (label,ok) => { if (!ok) throw Error(label); report.checks.push(label); };
const call = async(id,data,money=null) => {
  await c.query('SET LOCAL ROLE authenticated');
  const r = await c.query('SELECT f_post_compensacion_colaborador_ficha($1::jsonb,$2::jsonb,$3::bigint) v',[JSON.stringify(data),money===null?null:JSON.stringify(money),id]);
  await c.query('RESET ROLE');return r.rows[0].v;
};
(async()=>{try {
  await c.connect();
  report.baseline=(await c.query('SELECT pg_get_functiondef(oid) definition,proacl::text acl FROM pg_proc WHERE proname=$1 AND pronamespace=\'public\'::regnamespace',[name])).rows;
  await c.query('BEGIN');await c.query(sql);
  const actor=(await c.query('SELECT auth_user_id FROM tb_usuario WHERE (id_rol=1 OR flag_super_admin) AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1')).rows[0];
  await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor.auth_user_id,JSON.stringify({sub:actor.auth_user_id,role:'authenticated'})]);
  const person=(await c.query(`SELECT co.*,a.id_cargo,a.id_jornada,a.id_sucursal,a.id_plan,a.modalidad
    FROM tb_compensacion_colaborador co JOIN tb_compensacion_asignacion a ON a.id_colaborador=co.id
    WHERE a.fecha_inicio<=(now() AT TIME ZONE 'America/Lima')::date AND a.fecha_fin IS NULL ORDER BY co.id LIMIT 1`)).rows[0];
  if(!person)throw Error('Falta colaborador de desarrollo para prueba con rollback');
  const data = { p_id_usuario:person.id_usuario,p_tipo_documento:person.tipo_documento,p_numero_documento:person.numero_documento,
    p_nombre_completo:person.nombre_completo,p_fecha_ingreso:person.fecha_ingreso,p_id_estado:person.id_estado,
    p_id_cargo:person.id_cargo,p_id_jornada:person.id_jornada,p_id_sucursal:person.id_sucursal,p_id_plan:person.id_plan,p_modalidad:person.modalidad,cuentas:[] };
  const before=Number((await c.query('SELECT count(*) n FROM tb_compensacion_asignacion WHERE id_colaborador=$1',[person.id])).rows[0].n);
  await call(person.id,data);
  check('guardar_sin_cambios_no_duplica_asignacion',Number((await c.query('SELECT count(*) n FROM tb_compensacion_asignacion WHERE id_colaborador=$1',[person.id])).rows[0].n)===before);
  const alt=(await c.query('SELECT id FROM tb_compensacion_jornada WHERE id<>$1 ORDER BY id LIMIT 1',[person.id_jornada])).rows[0].id;
  const bank=(await c.query('SELECT id FROM tb_banco ORDER BY id LIMIT 1')).rows[0].id;
  const changed={...data,p_id_jornada:alt,cuentas:[{idBanco:bank,tipoCuenta:'AHORROS',numeroCuenta:'9900776655443322',esPrincipal:false}]};
  await call(person.id,changed);
  check('horario_guardado_misma_ficha',(await c.query('SELECT 1 FROM tb_compensacion_asignacion WHERE id_colaborador=$1 AND id_jornada=$2 AND fecha_fin IS NULL',[person.id,alt])).rowCount===1);
  const account=(await c.query("SELECT id,numero_cuenta FROM tb_compensacion_cuenta_pago WHERE id_colaborador=$1 AND numero_cuenta='9900776655443322'",[person.id])).rows[0];
  check('cuenta_guardada_misma_ficha',Boolean(account));
  await call(person.id,{...changed,cuentas:[{id:account.id,idBanco:bank,tipoCuenta:'CORRIENTE',numeroCuenta:null,esPrincipal:false}]});
  check('numero_enmascarado_conservado',(await c.query('SELECT numero_cuenta FROM tb_compensacion_cuenta_pago WHERE id=$1',[account.id])).rows[0].numero_cuenta===account.numero_cuenta);
  for(const [label,cuentas] of [
    ['cuenta_invalida_revierte_ficha',[{idBanco:-1,tipoCuenta:'AHORROS',numeroCuenta:'123',esPrincipal:false}]],
    ['cuenta_ajena_rechazada',[{id:-1,idBanco:bank,tipoCuenta:'AHORROS',numeroCuenta:null,esPrincipal:false}]],
  ]) {
    await c.query('SAVEPOINT bad');let rejected=false;
    try {await call(person.id,{...data,p_nombre_completo:'QA NO DEBE PERSISTIR',cuentas});} catch {rejected=true;}
    await c.query('ROLLBACK TO SAVEPOINT bad');check(label,rejected);
    check(label+'_sin_cambio_nombre',(await c.query('SELECT nombre_completo FROM tb_compensacion_colaborador WHERE id=$1',[person.id])).rows[0].nombre_completo===person.nombre_completo);
  }
  await c.query('ROLLBACK');report.fixturesRolledBack=true;
  await c.query('BEGIN');await c.query(sql);await c.query("NOTIFY pgrst,'reload schema'");await c.query('COMMIT');report.applied=true;report.status='passed';
}catch(e){try{await c.query('ROLLBACK');}catch{}report.status='failed';report.error=e.message;process.exitCode=1;
}finally{await c.end();fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({...report,baseline:undefined,artifacts:dir}));}})();
