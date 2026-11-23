// Migracion selectiva de desarrollo: capturas de penalidades y consumidores.
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const client = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const objects = [
  [22, 'f_private_compensacion_penalidades_fecha', 'bigint,date'],
  [22, 'f_post_compensacion_configuracion_guardar', 'bigint,jsonb'],
  [29, 'f_private_compensacion_incidencia_penalidad_registrada', 'bigint'],
  [29, 'f_get_tb_compensacion_incidencia_catalogo'],
  [29, 'f_get_tb_compensacion_incidencia'],
  [29, 'f_post_tb_compensacion_incidencia'],
  [29, 'f_post_tb_compensacion_incidencia_descargo'],
  [29, 'f_post_tb_compensacion_incidencia_resolver'],
];
const folder = path.join(root, 'backend/backend_implementacion');
const file = n => fs.readdirSync(folder).find(x => x.startsWith(n + '.'));
const source = n => fs.readFileSync(path.join(folder, file(n)), 'utf8').replace(/\r\n/g, '\n');
const extract = (sql, name) => {
  const i = sql.indexOf('CREATE OR REPLACE FUNCTION public.' + name + '(');
  const b = sql.indexOf('AS $$', i), e = sql.indexOf('$$;', b + 5);
  if (i < 0 || b < i || e < b) throw Error('Definicion incompleta: ' + name);
  return sql.slice(i, e + 3);
};
const normalize = s => s.match(/AS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/--[^\n]*/g, '').replace(/\s+/g, ' ').trim();
function priorSave(sql) {
  return sql.replace('  v_penalidades jsonb;\n', '')
    .replace(/  SELECT COALESCE\(jsonb_agg\(to_jsonb\(pt\)[\s\S]*?FROM public.tb_compensacion_penalidad_tipo pt WHERE pt.id_plan_version = p_id_plan_version;\n/, '')
    .replace('    AND ce.penalidades_snapshot = v_penalidades\n', '')
    .replace('reglas_snapshot, penalidades_snapshot, id_usuario)', 'reglas_snapshot, id_usuario)')
    .replace('v_desde, v_reglas, v_penalidades,', 'v_desde, v_reglas,');
}
async function run() {
  const dir = artifactDir('CONFIG-SIMPLE-04');
  const report = { environment: 'development', applied: false, checks: [], changes: [], artifacts: path.relative(root, dir) };
  let tx = false;
  try {
    await client.connect(); await client.query('BEGIN'); tx = true;
    await client.query("SET LOCAL lock_timeout='5s'");
    const baseline = (await client.query("SELECT proname,pg_get_functiondef(oid) AS definition,pg_get_function_identity_arguments(oid) AS signature,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])", [objects.map(x => x[1])])).rows;
    fs.writeFileSync(path.join(dir, 'baseline.json'), JSON.stringify(baseline, null, 2));
    const hadColumn = (await client.query("SELECT EXISTS(SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='tb_compensacion_configuracion_efectiva' AND column_name='penalidades_snapshot') AS v")).rows[0].v;
    const table = source(17), start = table.indexOf('ALTER TABLE public.tb_compensacion_configuracion_efectiva\n  ADD COLUMN');
    const alter = table.slice(start, table.indexOf(';', start) + 1);
    if (start < 0) throw Error('ALTER no disponible');
    const rollback = baseline.map(x => x.definition).join('\n') + '\n' + objects.filter(x => !baseline.some(b => b.proname === x[1])).reverse().map(x => `DROP FUNCTION IF EXISTS public.${x[1]}(${x[2]});`).join('\n');
    fs.writeFileSync(path.join(dir, 'rollback.sql'), 'BEGIN;\n' + rollback + (!hadColumn ? "\nDO $$ BEGIN IF EXISTS(SELECT 1 FROM public.tb_compensacion_configuracion_efectiva WHERE penalidades_snapshot IS NOT NULL) THEN RAISE EXCEPTION 'Hay capturas de penalidades: requiere recuperacion de datos'; END IF; END $$;\nALTER TABLE public.tb_compensacion_configuracion_efectiva DROP COLUMN penalidades_snapshot;" : '') + '\nCOMMIT;');
    await client.query(alter); report.changes.push({ file: file(17), sha256: hash(alter), alter: 'ADD COLUMN penalidades_snapshot' });
    const original29 = execFileSync('git', ['show', 'HEAD:backend/backend_implementacion/' + file(29)], { cwd: root, encoding: 'utf8' }).replace(/\r\n/g, '\n');
    for (const [n, name, signature] of objects) {
      const ddl = extract(source(n), name), existing = baseline.filter(x => x.proname === name);
      const isNew = name === 'f_private_compensacion_penalidades_fecha' || name === 'f_private_compensacion_incidencia_penalidad_registrada';
      if (existing.length > 1 || !isNew && !existing.length) throw Error('Contrato ausente/ambiguo: ' + name);
      if (existing.length) {
        const previous = n === 29 && !isNew ? extract(original29, name) : priorSave(ddl);
        if (![normalize(ddl), normalize(previous)].includes(normalize(existing[0].definition))) throw Error('Diferencia ajena al bloque: ' + name);
      }
      await client.query(ddl);
      if (isNew) await client.query(`REVOKE ALL ON FUNCTION public.${name}(${signature}) FROM PUBLIC,anon,authenticated`);
      else {
        const after = (await client.query("SELECT proacl::text AS acl,pg_get_function_identity_arguments(oid) AS signature FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1", [name])).rows[0];
        if (after.acl !== existing[0].acl || after.signature !== existing[0].signature) throw Error('Contrato alterado: ' + name);
        report.checks.push('contrato_' + name);
      }
      report.changes.push({ file: file(n), name, sha256: hash(ddl) });
    }
    report.checks.push(...await require('./pruebas-configuracion-simple-04.cjs')(client));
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
