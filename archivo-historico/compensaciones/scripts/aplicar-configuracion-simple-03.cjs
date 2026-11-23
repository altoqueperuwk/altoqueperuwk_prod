// DDL selectivo en desarrollo; todos los datos de prueba se revierten.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const client = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const objects = [
  [22, 'f_private_compensacion_configuracion_tramos', 'bigint'],
  [22, 'f_private_compensacion_reglas_fecha', 'bigint,date'],
  [22, 'f_private_compensacion_calendario_asignacion', 'bigint,date'],
  [22, 'f_post_compensacion_configuracion_guardar', 'bigint,jsonb'],
  [27, 'f_private_compensacion_evento_tarifa_registro', 'bigint,bigint,timestamptz'],
  [30, 'f_private_compensacion_liquidacion_simular', 'bigint,bigint'],
];
const folder = path.join(root, 'backend/backend_implementacion');
const source = n => fs.readFileSync(path.join(folder, fs.readdirSync(folder).find(x => x.startsWith(n + '.'))), 'utf8').replace(/\r\n/g, '\n');
const extract = (sql, name) => {
  const i = sql.indexOf('CREATE OR REPLACE FUNCTION public.' + name + '(');
  const b = sql.indexOf('AS $$', i), e = sql.indexOf('$$;', b + 5);
  if (i < 0 || b < i || e < b) throw Error('Definicion incompleta: ' + name);
  return sql.slice(i, e + 3);
};
const normalize = s => s.match(/AS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/--[^\n]*/g, '').replace(/\s+/g, ' ').trim();
const oldCalendar = `JOIN public.tb_compensacion_plan_version pv ON pv.id_plan = a.id_plan
      AND pv.estado_version = 'PUBLICADA' AND p_fecha >= pv.fecha_inicio
      AND (pv.fecha_fin IS NULL OR p_fecha <= pv.fecha_fin)
    JOIN public.tb_compensacion_regla r ON r.id_plan_version = pv.id`;
function prior(sql, name) {
  if (name.includes('calendario_asignacion')) return sql.replace('CROSS JOIN LATERAL public.f_private_compensacion_reglas_fecha(a.id_plan, p_fecha) r', oldCalendar);
  if (name.includes('evento_tarifa')) return sql.replace('  v_concepto bigint;', '  v_concepto bigint;\n  v_version bigint;')
    .replace('  SELECT r.* INTO v_regla', `  SELECT pv.id INTO v_version
  FROM public.tb_compensacion_plan_version pv
  WHERE pv.id_plan = v_asignacion.id_plan AND pv.estado_version = 'PUBLICADA'
    AND pv.fecha_inicio <= v_fecha AND (pv.fecha_fin IS NULL OR pv.fecha_fin >= v_fecha)
  ORDER BY pv.numero_version DESC LIMIT 1;
  SELECT r.* INTO v_regla`)
    .replace('FROM public.f_private_compensacion_reglas_fecha(v_asignacion.id_plan, v_fecha) r', 'FROM public.tb_compensacion_regla r')
    .replace('WHERE r.id_concepto = v_concepto', 'WHERE r.id_plan_version = v_version AND r.id_concepto = v_concepto');
  if (name.includes('liquidacion_simular')) return sql
    .replace('JOIN LATERAL public.f_private_compensacion_configuracion_tramos(a.id_plan) pv\n    ON true', "JOIN public.tb_compensacion_plan_version pv\n    ON pv.id_plan = a.id_plan\n   AND pv.estado_version = 'PUBLICADA'")
    .replace('FROM public.f_private_compensacion_reglas_fecha(t.id_plan, t.fecha_inicio) regla', 'FROM public.tb_compensacion_regla regla')
    .replace("WHERE concepto.categoria = 'SUELDO'", "WHERE regla.id_plan_version = t.id_plan_version\n      AND concepto.categoria = 'SUELDO'")
    .replace('CROSS JOIN LATERAL public.f_private_compensacion_reglas_fecha(t.id_plan, aj.fecha) r', 'JOIN public.tb_compensacion_regla r ON r.id_plan_version = t.id_plan_version')
    .replace("JOIN LATERAL public.f_private_compensacion_reglas_fecha(t.id_plan, t.fecha_inicio) r\n    ON r.configuracion", "JOIN public.tb_compensacion_regla r\n    ON r.id_plan_version = t.id_plan_version\n   AND r.configuracion");
  return sql;
}
async function run() {
  const dir = artifactDir('CONFIG-SIMPLE-03');
  const report = { environment: 'development', applied: false, changes: [], checks: [], artifacts: path.relative(root, dir) };
  let tx = false;
  try {
    await client.connect(); await client.query('BEGIN'); tx = true;
    await client.query("SET LOCAL lock_timeout='5s'");
    const names = objects.map(x => x[1]);
    const baseline = (await client.query("SELECT proname,pg_get_functiondef(oid) AS definition,pg_get_function_identity_arguments(oid) AS signature,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])", [names])).rows;
    fs.writeFileSync(path.join(dir, 'baseline.json'), JSON.stringify(baseline, null, 2));
    const existed = (await client.query("SELECT to_regclass('public.tb_compensacion_configuracion_efectiva') IS NOT NULL AS v")).rows[0].v;
    const rollback = baseline.map(x => x.definition).join('\n') + '\n' + objects.filter(x => !baseline.some(b => b.proname === x[1])).reverse().map(x => `DROP FUNCTION IF EXISTS public.${x[1]}(${x[2]});`).join('\n');
    fs.writeFileSync(path.join(dir, 'rollback.sql'), 'BEGIN;\n' + rollback + (!existed ? "\nDO $$ BEGIN IF EXISTS(SELECT 1 FROM public.tb_compensacion_configuracion_efectiva) THEN RAISE EXCEPTION 'Hay configuraciones guardadas: requiere migracion de recuperacion'; END IF; END $$;\nDROP TABLE public.tb_compensacion_configuracion_efectiva;" : '') + '\nCOMMIT;');
    const table = source(17).slice(source(17).indexOf('CREATE TABLE IF NOT EXISTS public.tb_compensacion_configuracion_efectiva ('));
    await client.query(table);
    report.changes.push({ table: 'tb_compensacion_configuracion_efectiva', sha256: hash(table) });
    for (const [file, name, signature] of objects) {
      const ddl = extract(source(file), name), current = baseline.filter(x => x.proname === name);
      if (current.length > 1 || (current.length && ![normalize(ddl), normalize(prior(ddl, name))].includes(normalize(current[0].definition)))) throw Error('Diferencia ajena al bloque: ' + name);
      await client.query(ddl);
      const rpc = name === 'f_post_compensacion_configuracion_guardar';
      if (!current.length) {
        await client.query(`REVOKE ALL ON FUNCTION public.${name}(${signature}) FROM PUBLIC,anon,authenticated`);
        if (rpc) await client.query(`GRANT EXECUTE ON FUNCTION public.${name}(${signature}) TO authenticated`);
      } else {
        const after = (await client.query("SELECT proacl::text AS acl,pg_get_function_identity_arguments(oid) AS signature FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1", [name])).rows[0];
        if (after.acl !== current[0].acl || after.signature !== current[0].signature) throw Error('Contrato alterado: ' + name);
        report.checks.push('contrato_' + name);
      }
      report.changes.push({ file, name, sha256: hash(ddl) });
    }
    report.checks.push(...await require('./pruebas-configuracion-simple-03.cjs')(client));
    report.checks.push(...await require('./pruebas-configuracion-simple-02.cjs')(client));
    await client.query('SAVEPOINT compatibility_regression');
    const regression = await require('./pruebas-b04.cjs')(client);
    report.checks.push(...regression.map(x => x.name ?? x));
    await client.query('ROLLBACK TO SAVEPOINT compatibility_regression');
    await client.query("NOTIFY pgrst,'reload schema'");
    await client.query(apply ? 'COMMIT' : 'ROLLBACK'); tx = false;
    report.applied = apply; report.status = apply ? 'committed' : 'validated_rolled_back';
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ status: report.status, checks: report.checks.length, artifacts: report.artifacts }));
  } catch (e) {
    if (tx) await client.query('ROLLBACK').catch(() => {});
    report.status = 'failed_rolled_back'; report.error = { message: e.message, code: e.code };
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.error(JSON.stringify(report.error)); process.exitCode = 1;
  } finally { await client.end(); }
}
run();
