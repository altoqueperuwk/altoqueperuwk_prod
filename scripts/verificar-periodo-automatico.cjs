// Pruebas del reloj/concurrencia en esquema desechable; contratos reales en ROLLBACK.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const { connection } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const pg = process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg';
const sql = fs.readFileSync('backend/backend_implementacion/107.compensaciones_periodo_automatico.sql', 'utf8');
const tables = fs.readFileSync('backend/backend_implementacion/19.compensaciones_liquidaciones_cierres_reportes.sql', 'utf8');
const evolution = [...tables.matchAll(/-- INICIO EVOLUCION[^\n]*\n([\s\S]*?)-- FIN EVOLUCION[^\n]*/g)].map(m => m[1]).join('\n');
const functions = sql.split('-- INICIO FUNCIONES 107')[1].split('-- FIN FUNCIONES 107')[0];
const helper = functions.slice(0, functions.indexOf('$periodo$;', functions.indexOf('AS $periodo$')) + '$periodo$;'.length);
const schema = 'test_periodo_auto_' + Date.now();
const checks = [];
const client = connection(pg);
async function verify() {
  await client.connect();
  const identity = await client.query('SELECT system_identifier::text FROM pg_control_system()');
  assert.equal(identity.rows[0].system_identifier, '7666007964130682852');
  try {
    await client.query(`CREATE SCHEMA ${schema}`);
    await client.query(`CREATE TABLE ${schema}.tb_compensacion_periodo (LIKE public.tb_compensacion_periodo INCLUDING ALL);
      ALTER TABLE ${schema}.tb_compensacion_periodo ADD COLUMN IF NOT EXISTS apertura_automatica boolean NOT NULL DEFAULT false;
      ALTER TABLE ${schema}.tb_compensacion_periodo ALTER COLUMN id_usuario_abre DROP NOT NULL;
      CREATE TABLE ${schema}.tb_compensacion_periodo_his AS TABLE ${schema}.tb_compensacion_periodo WITH NO DATA;
      CREATE TRIGGER snapshot AFTER INSERT OR UPDATE ON ${schema}.tb_compensacion_periodo
        FOR EACH ROW EXECUTE FUNCTION public.f_private_append_snapshot_his();
      CREATE TABLE ${schema}.reloj (instante timestamptz);
      INSERT INTO ${schema}.reloj VALUES ('2027-01-01 04:59:59+00');
      CREATE FUNCTION ${schema}.reloj_actual() RETURNS timestamptz LANGUAGE sql STABLE AS
        'SELECT instante FROM ${schema}.reloj';`);
    await client.query(helper.replaceAll('public.tb_compensacion_periodo', schema + '.tb_compensacion_periodo')
      .replace('public.f_private_compensacion_periodo_actual_asegurar', schema + '.asegurar')
      .replace('statement_timestamp()', schema + '.reloj_actual()'));
    const ensure = async (c = client) => (await c.query(`SELECT ${schema}.asegurar() id`)).rows[0].id;
    const row = async () => (await client.query(`SELECT * FROM ${schema}.tb_compensacion_periodo ORDER BY periodo DESC LIMIT 1`)).rows[0];
    const first = await ensure();
    let current = await row();
    assert.equal(current.periodo.toISOString().slice(0,10), '2026-12-01');
    assert.equal(current.estado_periodo, 'ABIERTO');
    assert.equal(current.numero_calculo, 0);
    assert.equal(current.apertura_automatica, true);
    assert.equal(current.id_usuario_abre, null);
    assert.equal(current.fecha_aprobacion, null);
    assert.equal(current.fecha_cierre, null);
    assert.equal(await ensure(), first);
    assert.equal((await client.query(`SELECT count(*)::int n FROM ${schema}.tb_compensacion_periodo_his`)).rows[0].n, 1);
    checks.push('mes de Lima antes de medianoche, sin actor humano ni acciones financieras', 'idempotencia e historial único');
    await client.query(`UPDATE ${schema}.tb_compensacion_periodo SET estado_periodo='CERRADO',fecha_aprobacion=now(),fecha_cierre=now();
      UPDATE ${schema}.reloj SET instante='2027-01-01 05:00:00+00'`);
    const second = await ensure();
    assert.notEqual(second, first);
    assert.equal((await row()).periodo.toISOString().slice(0,10), '2027-01-01');
    assert.equal((await client.query(`SELECT estado_periodo FROM ${schema}.tb_compensacion_periodo WHERE id=$1`, [first])).rows[0].estado_periodo, 'CERRADO');
    checks.push('cambio de año a las 00:00 de Lima sin reabrir diciembre');
    await client.query(`UPDATE ${schema}.tb_compensacion_periodo SET estado_periodo='CERRADO',fecha_aprobacion=now(),fecha_cierre=now() WHERE id=$1`,[second]);
    const closed = await row();
    assert.equal(await ensure(),second);
    assert.deepEqual(await row(),closed);
    checks.push('un mes vigente ya cerrado tampoco se reabre ni se modifica');
    await client.query(`UPDATE ${schema}.reloj SET instante='2028-02-01 05:00:00+00'`);
    await ensure();
    assert.equal((await row()).fecha_fin.toISOString().slice(0,10), '2028-02-29');
    checks.push('febrero bisiesto y recuperación tras inactividad sin inventar meses intermedios');
    await client.query(`UPDATE ${schema}.reloj SET instante='2028-03-01 05:00:00+00'`);
    const peers = [connection(pg), connection(pg), connection(pg)];
    try {
      await Promise.all(peers.map(c => c.connect()));
      const ids = await Promise.all(peers.map(c => ensure(c)));
      assert.equal(new Set(ids).size, 1);
      assert.equal((await client.query(`SELECT count(*)::int n FROM ${schema}.tb_compensacion_periodo WHERE periodo='2028-03-01'`)).rows[0].n, 1);
      assert.equal((await client.query(`SELECT count(*)::int n FROM ${schema}.tb_compensacion_periodo_his WHERE periodo='2028-03-01'`)).rows[0].n, 1);
    } finally { await Promise.all(peers.map(c => c.end())); }
    checks.push('tres aperturas concurrentes producen un registro y un snapshot');
    await client.query(`TRUNCATE ${schema}.tb_compensacion_periodo,${schema}.tb_compensacion_periodo_his`);
    await ensure();
    assert.equal((await row()).periodo.toISOString().slice(0,10), '2028-03-01');
    checks.push('recuperación del mes vigente tras limpieza');

    // Funciones públicas y permisos reales, sin instalar ni confirmar cambios.
    await client.query('BEGIN');
    try {
      await client.query(evolution);
      await client.query(functions);
      const financialCounts = async () => (await client.query(`SELECT
        (SELECT count(*)::int FROM public.tb_compensacion_liquidacion) liquidaciones,
        (SELECT count(*)::int FROM public.tb_compensacion_pago) pagos,
        (SELECT count(*)::int FROM public.tb_compensacion_cierre) cierres`)).rows[0];
      const beforeFinancial = await financialCounts();
      const users = (await client.query(`SELECT DISTINCT ON (u.id_rol) u.id_rol,u.auth_user_id
        FROM public.tb_usuario u JOIN public.tb_estado e ON e.id=u.id_estado AND upper(e.nombre)='ACTIVO'
        JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
        WHERE u.auth_user_id IS NOT NULL AND u.id_rol IN (1,2,3,4,5,6) ORDER BY u.id_rol,u.id`)).rows.map(u => ({...u,id_rol:Number(u.id_rol)}));
      assert.ok(users.some(u => u.id_rol === 4), 'se necesita fixture real ATC para probar su contrato');
      const month = (await client.query("SELECT date_trunc('month', statement_timestamp() AT TIME ZONE 'America/Lima')::date::text mes")).rows[0].mes;
      for (const user of users.filter(u => [1,4].includes(u.id_rol))) {
        await client.query('SAVEPOINT perfil');
        await client.query("SELECT set_config('request.jwt.claim.sub',$1,true), set_config('request.jwt.claims',$2,true)",
          [user.auth_user_id, JSON.stringify({sub:user.auth_user_id,role:'authenticated'})]);
        await client.query('SET LOCAL ROLE authenticated');
        if (user.id_rol === 4) {
          const data = (await client.query("SELECT public.f_get_compensacion_mis_bonos_descuentos(p_mes=>$1::date,p_vista=>'SEGUIMIENTO') datos", [month])).rows[0].datos;
          assert.equal(data.disponible, true);
          assert.equal(data.periodo_disponible, true);
          checks.push('ATC consulta seguimiento con período disponible, sin apertura administrativa');
          const future=(await client.query("SELECT public.f_get_compensacion_mis_bonos_descuentos(p_mes=>($1::date+interval '100 years')::date,p_vista=>'SEGUIMIENTO') datos",[month])).rows[0].datos;
          assert.equal(future.periodo_disponible,false);
          await client.query('RESET ROLE');
          assert.equal((await client.query("SELECT count(*)::int n FROM public.tb_compensacion_periodo WHERE periodo=($1::date+interval '100 years')::date",[month])).rows[0].n,0);
          checks.push('consultar un mes futuro no lo crea');
        } else {
          const data = await client.query('SELECT * FROM public.f_get_tb_compensacion_periodo()');
          assert.ok(data.rows.some(r => Object.values(r)[0].periodo === month));
          await client.query('SELECT * FROM public.f_get_compensacion_cierre_periodos()');
          checks.push('Sueldos y Cierre aseguran el mes después de autorizar la consulta');
        }
        await client.query('ROLLBACK TO SAVEPOINT perfil');
      }
      assert.deepEqual(await financialCounts(),beforeFinancial);
      checks.push('sin cálculos guardados, pagos o cierres como efecto de preparar el mes');
      await client.query('SAVEPOINT actor_manual');
      await assert.rejects(() => client.query("INSERT INTO public.tb_compensacion_periodo(periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre) VALUES('2199-01-01','Invalido','2199-01-01','2199-01-31',NULL)"));
      await client.query('ROLLBACK TO SAVEPOINT actor_manual');
      checks.push('apertura manual sin actor sigue prohibida por constraint');
      const permissions = await client.query("SELECT has_function_privilege('authenticated','public.f_private_compensacion_periodo_actual_asegurar()','EXECUTE') allowed");
      assert.equal(permissions.rows[0].allowed, false);
      checks.push('función automática privada sin ejecución directa por authenticated');
      await client.query('SAVEPOINT sin_sesion');
      await client.query("SELECT set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claims','{}',true)");
      await client.query('SET LOCAL ROLE authenticated');
      await assert.rejects(() => client.query('SELECT * FROM public.f_get_tb_compensacion_periodo()'));
      await client.query('ROLLBACK TO SAVEPOINT sin_sesion');
      checks.push('consulta sin sesión rechazada antes del respaldo automático');
      const jobsBefore = (await client.query("SELECT count(*)::int n FROM cron.job WHERE jobname='compensaciones-periodo-actual'")).rows[0].n;
      await client.query("SELECT cron.schedule('compensaciones-periodo-actual','0 * * * *','SELECT public.f_private_compensacion_periodo_actual_asegurar();')");
      await client.query("SELECT cron.schedule('compensaciones-periodo-actual','0 * * * *','SELECT public.f_private_compensacion_periodo_actual_asegurar();')");
      assert.equal((await client.query("SELECT count(*)::int n FROM cron.job WHERE jobname='compensaciones-periodo-actual' AND active")).rows[0].n, 1);
      checks.push('programación horaria idempotente, incluida medianoche de Lima');
      await client.query('ROLLBACK');
      assert.equal((await client.query("SELECT count(*)::int n FROM cron.job WHERE jobname='compensaciones-periodo-actual'")).rows[0].n, jobsBefore);
    } catch (error) { await client.query('ROLLBACK'); throw error; }
  } finally {
    await client.query(`DROP SCHEMA IF EXISTS ${schema} CASCADE`);
    await client.end();
  }
  console.log(JSON.stringify({checks: checks.length,results:checks,contractsRolledBack:true,fixtureSchemaRemoved:true},null,2));
}
verify().catch(error => { console.error(error.message); process.exitCode=1; });
