// Verifica de forma transaccional los límites de lectura ATC y, si se solicita,
// instala la migración únicamente en el proyecto de desarrollo confirmado.
const fs = require('node:fs');
const path = require('node:path');
const { Client } = require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const { root, connection, artifactDir, hash } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');

const sourcePath = path.join(root, 'backend/backend_implementacion/51.seguridad_catalogos_usuario_admin.sql');
const source = fs.readFileSync(sourcePath, 'utf8');
const doApply = process.argv.includes('--apply-development');
const client = connection('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const dir = artifactDir('atc-seguridad');
const report = { environment: 'development', applied: false, rollbackTest: false, checks: [], evidenceDir: dir, migrationSha256: hash(source) };
const check = (name, passed, details = undefined) => { report.checks.push({ name, passed, ...(details === undefined ? {} : { details }) }); if (!passed) throw new Error(`Fallo: ${name}`); };

async function session(role, sub, email, fn) {
  await client.query('RESET ROLE');
  await client.query("SELECT set_config('request.jwt.claim.role',$1,true)", [role]);
  await client.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [sub]);
  await client.query("SELECT set_config('request.jwt.claims',$1,true)", [JSON.stringify({ role, sub, email })]);
  if (role !== 'service_role') await client.query(`SET LOCAL ROLE ${role}`);
  try { return await fn(); } finally { await client.query('RESET ROLE'); }
}

async function denied(sql, params = []) {
  await client.query('SAVEPOINT expected_denial');
  try {
    await client.query(sql, params);
    await client.query('RELEASE SAVEPOINT expected_denial');
    return false;
  } catch (e) {
    await client.query('ROLLBACK TO SAVEPOINT expected_denial');
    await client.query('RELEASE SAVEPOINT expected_denial');
    return e.code === 'P0001' || e.code === '42501';
  }
}

async function exercise() {
  const people = (await client.query(`SELECT id,auth_user_id,email,id_rol FROM public.tb_usuario
    WHERE id IN (20,24,30) AND id_estado=(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1)`)).rows;
  const ivonne = people.find(x => Number(x.id) === 24);
  const nicolle = people.find(x => Number(x.id) === 30);
  const admin = people.find(x => Number(x.id) === 20);
  check('Cuentas de prueba activas y enlazadas', !!ivonne?.auth_user_id && !!nicolle?.auth_user_id && !!admin?.auth_user_id,
    { ivonne: !!ivonne?.auth_user_id, nicolle: !!nicolle?.auth_user_id, administrador: !!admin?.auth_user_id });
  check('Roles esperados para el test', Number(ivonne.id_rol) === 4 && Number(nicolle.id_rol) === 4 && Number(admin.id_rol) === 1);

  for (const asesor of [ivonne, nicolle]) {
    await session('authenticated', asesor.auth_user_id, asesor.email, async () => {
      const own = (await client.query('SELECT * FROM public.f_get_tb_usuario()')).rows.map(row => row.f_get_tb_usuario);
      check(`GET usuarios ${asesor.id}: solo perfil propio`, own.length === 1 && Number(own[0].id) === Number(asesor.id), { filas: own.length, propia: own.length === 1 && Number(own[0].id) === Number(asesor.id) });
      const foreign = (await client.query('SELECT * FROM public.f_get_tb_usuario($1::bigint)', [Number(admin.id)])).rows;
      check(`GET usuarios ${asesor.id}: ID ajeno no devuelve fila`, foreign.length === 0, { filas: foreign.length });
      let isDenied = await denied('SELECT * FROM public.f_get_tb_permiso_usuario()');
      check(`GET permisos ${asesor.id}: catálogo administrativo denegado`, isDenied);
      isDenied = await denied('SELECT public.f_get_tb_navegacion_x_usuario($1::bigint)', [Number(admin.id)]);
      check(`Navegación ${asesor.id}: no puede suplantar otra identidad`, isDenied);
    });
  }

  await session('authenticated', admin.auth_user_id, admin.email, async () => {
    const users = (await client.query('SELECT * FROM public.f_get_tb_usuario()')).rows;
    check('Administrador conserva catálogo de usuarios', users.length > 1, { filas: users.length });
    const permissions = (await client.query('SELECT * FROM public.f_get_tb_permiso_usuario()')).rows;
    check('Administrador conserva catálogo de permisos', permissions.length > 0);
    const nav = (await client.query('SELECT public.f_get_tb_navegacion_x_usuario($1::bigint)', [Number(admin.id)])).rows[0];
    check('Administrador consulta su propia navegación', !!nav);
  });

  const acls = (await client.query(`SELECT
    has_function_privilege('anon','public.f_get_tb_usuario(bigint,character varying,character varying,character varying,character varying,boolean,bigint,bigint,timestamp with time zone,timestamp with time zone,bigint)','EXECUTE') anon_user_get,
    has_function_privilege('authenticated','public.f_patch_tb_usuario(bigint,character varying,character varying,character varying,character varying,boolean,bigint,bigint,bigint)','EXECUTE') auth_user_patch,
    has_function_privilege('service_role','public.f_patch_tb_usuario(bigint,character varying,character varying,character varying,character varying,boolean,bigint,bigint,bigint)','EXECUTE') service_user_patch`)).rows[0];
  check('ACL: anon sin lectura; ATC sin edición; service_role preservado', !acls.anon_user_get && !acls.auth_user_patch && acls.service_user_patch, acls);
}

(async () => {
  try {
    await client.connect();
    const target = client.connectionParameters;
    if (target.host !== 'aws-0-us-east-2.pooler.supabase.com' || !String(target.user).includes('ouehhtlrcvcixurgonrb')) throw new Error('Guard: destino no coincide con el proyecto de desarrollo confirmado');
    const before = (await client.query(`SELECT p.oid::regprocedure::text firma,pg_get_functiondef(p.oid) definicion,
      coalesce(p.proacl::text,'') acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
      WHERE n.nspname='public' AND p.proname=ANY($1::text[]) ORDER BY p.proname`, [[
        'f_private_sistema_es_admin_actual','f_get_tb_usuario','f_get_tb_usuario_his','f_get_tb_permiso_usuario',
        'f_get_tb_permiso_usuario_his','f_get_tb_navegacion_x_usuario','f_patch_tb_usuario','f_patch_tb_usuario_auth'
      ]])).rows;
    fs.writeFileSync(path.join(dir, 'baseline-funciones.json'), JSON.stringify(before.map(x => ({ ...x, definicionSha256: hash(x.definicion) })), null, 2));
    report.target = { host: target.host, database: target.database, projectRefConfirmed: true };
    report.baseline = before.map(x => ({ firma: x.firma, definicionSha256: hash(x.definicion), acl: x.acl }));

    await client.query('BEGIN');
    await client.query("SELECT set_config('statement_timeout','20000',true),set_config('lock_timeout','1500',true)");
    await client.query(source);
    await exercise();
    await client.query('ROLLBACK');
    report.rollbackTest = true;

    if (doApply) {
      await client.query('BEGIN');
      await client.query("SELECT set_config('statement_timeout','20000',true),set_config('lock_timeout','1500',true)");
      await client.query(source);
      await client.query('COMMIT');
      report.applied = true;
      await client.query("NOTIFY pgrst, 'reload schema'");
      await client.query('BEGIN');
      await exercise();
      await client.query('ROLLBACK');
      report.postApplyRollbackChecks = true;
    }
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    report.error = error.message;
    process.exitCode = 1;
  } finally {
    await client.end().catch(() => {});
    fs.writeFileSync(path.join(dir, 'resultados.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify(report, null, 2));
  }
})();
