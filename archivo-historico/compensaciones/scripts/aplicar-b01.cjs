// Despliegue selectivo y verificable. No ejecuta semillas ni scripts SQL completos.
// node aplicar-b01.cjs <ruta modulo pg> [--apply-development]
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '../..');
const { Client } = require(path.resolve(process.argv[2]));
const apply = process.argv.includes('--apply-development');
const env = {};
for (const line of fs.readFileSync(path.join(root, '.env.example'), 'utf8').split(/\r?\n/)) {
  const match = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$/);
  if (match) env[match[1]] = match[2].replace(/^(['"])(.*)\1$/, '$2');
}
if (env.DATABASE_ENVIRONMENT !== 'development') throw new Error('Solo desarrollo; entorno no confirmado');
const targets = [
  ['25.compensaciones_asistencia_importacion_funciones.sql', 'f_private_asistencia_minutos_tardanza'],
  ['25.compensaciones_asistencia_importacion_funciones.sql', 'f_private_asistencia_consolidar_carga'],
  ['26.compensaciones_asistencia_correcciones_funciones.sql', 'f_post_tb_asistencia_solicitud_resolver'],
];
const hash = (text) => crypto.createHash('sha256').update(text).digest('hex');
const statements = targets.map(([file, name]) => {
  const source = fs.readFileSync(path.join(root, 'backend/backend_implementacion', file), 'utf8');
  const start = source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);
  const body = source.indexOf('AS $$', start);
  const end = source.indexOf('$$;', body + 5);
  if (start < 0 || body < start || end < body) throw new Error(`No se encontró ${name}`);
  return { file, name, sql: source.slice(start, end + 3) };
});
const client = new Client({
  host: env.PGHOST, port: Number(env.PGPORT || 5432), database: env.PGDATABASE,
  user: env.PGUSER, password: env.PGPASSWORD,
  ssl: env.PGSSLMODE === 'disable' ? false : { rejectUnauthorized: false },
  connectionTimeoutMillis: 10000, statement_timeout: 30000,
});
async function run() {
  let inTransaction = false;
  try {
    await client.connect();
    await client.query(apply ? 'BEGIN' : 'BEGIN READ ONLY');
    inTransaction = true;
    await client.query("SET LOCAL lock_timeout = '5s'");
    const baseline = await client.query(`
      SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS signature,
             pg_get_functiondef(p.oid) AS definition,
             p.prosecdef AS security_definer, p.proconfig, p.proacl::text AS acl
      FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
      WHERE n.nspname = 'public' AND p.proname = ANY($1::text[])
      ORDER BY p.proname`, [targets.map(([, name]) => name)]);
    for (const [, name] of targets.slice(1)) {
      if (baseline.rows.filter((r) => r.proname === name).length !== 1) {
        throw new Error(`Contrato ausente o ambiguo: ${name}`);
      }
      // No sobrescribir diferencias ajenas al cálculo de tardanza.
      const normalizeBody = (text) => text.slice(text.indexOf('DECLARE'), text.lastIndexOf('END;') + 4)
        .replace(/v_minutos_tardanza :=[\s\S]*?\n\s*v_minutos_trabajados :=/, 'v_minutos_trabajados :=')
        .replace(/\s+/g, ' ').trim();
      const current = baseline.rows.find((r) => r.proname === name);
      const proposed = statements.find((r) => r.name === name);
      if (normalizeBody(current.definition) !== normalizeBody(proposed.sql)) {
        throw new Error(`Diferencia ajena al bloque B01: ${name}`);
      }
    }
    const report = {
      block: 'B01', environment: 'development', applied: false, timestamp: new Date().toISOString(),
      target_fingerprint: hash(`${env.PGHOST}|${env.PGPORT}|${env.PGDATABASE}`),
      baseline: baseline.rows.map(({ definition, ...row }) => ({ ...row, sha256: hash(definition) })),
      changes: statements.map(({ sql, ...item }) => ({ ...item, sha256: hash(sql) })),
      checks: [],
    };
    if (!apply) {
      await client.query('ROLLBACK');
      inTransaction = false;
      console.log(JSON.stringify(report, null, 2));
      return;
    }
    const artifactDir = path.join(root, 'refactorizacion_compensaciones/ejecuciones', report.timestamp.replace(/[:.]/g, '-'));
    fs.mkdirSync(artifactDir, { recursive: true });
    // Respaldo de código, sin datos de usuarios ni credenciales.
    fs.writeFileSync(path.join(artifactDir, 'baseline.json'), JSON.stringify(baseline.rows, null, 2));
    const rollback = baseline.rows.map((r) => r.definition).join('\n\n');
    const newHelper = !baseline.rows.some((r) => r.proname === targets[0][1]);
    fs.writeFileSync(path.join(artifactDir, 'rollback.sql'), `BEGIN;\n${rollback}\n${newHelper ? 'DROP FUNCTION IF EXISTS public.f_private_asistencia_minutos_tardanza(timestamptz,timestamptz,integer);' : ''}\nCOMMIT;\n`);
    for (const statement of statements) await client.query(statement.sql);
    await client.query(`REVOKE ALL ON FUNCTION public.f_private_asistencia_minutos_tardanza(
      timestamp with time zone, timestamp with time zone, integer) FROM PUBLIC, anon, authenticated`);
    const cases = [
      ['anticipado', '08:59:00', 5, 0], ['puntual', '09:00:00', 5, 0],
      ['limite', '09:05:00', 5, 0], ['supera_por_segundo', '09:05:01', 5, 5],
      ['seis_minutos', '09:06:00', 5, 6], ['nueve_minutos', '09:09:00', 5, 9],
      ['veintidos_minutos', '09:22:00', 5, 22], ['sin_tolerancia', '09:09:00', 0, 9],
      ['tolerancia_null', '09:09:00', null, 9], ['tolerancia_negativa', '09:09:00', -1, 9],
      ['sin_marcacion', null, 5, 0],
    ];
    for (const [name, time, tolerance, expected] of cases) {
      const result = await client.query(`SELECT public.f_private_asistencia_minutos_tardanza(
        '2026-10-01 09:00:00-05'::timestamptz, $1::timestamptz, $2::integer) AS value`,
      [time ? `2026-10-01 ${time}-05` : null, tolerance]);
      if (result.rows[0].value !== expected) throw new Error(`Caso fallido: ${name}`);
      report.checks.push({ name, expected, actual: result.rows[0].value });
    }
    const missing = await client.query(`SELECT public.f_private_asistencia_minutos_tardanza(
      NULL::timestamptz, now(), 5) AS value`);
    if (missing.rows[0].value !== 0) throw new Error('Horario nulo incorrecto');
    report.checks.push({ name: 'sin_horario', actual: 0, expected: 0 });
    for (const role of ['anon', 'authenticated']) {
      const result = await client.query(`SELECT has_function_privilege($1,
        'public.f_private_asistencia_minutos_tardanza(timestamptz,timestamptz,integer)', 'EXECUTE') AS allowed`, [role]);
      if (result.rows[0].allowed) throw new Error(`Helper expuesto a ${role}`);
      report.checks.push({ name: `helper_privado_${role}`, actual: false, expected: false });
    }
    const after = await client.query(`SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS signature,
      p.prosecdef AS security_definer, p.proconfig, p.proacl::text AS acl,
      pg_get_functiondef(p.oid) AS definition FROM pg_proc p
      JOIN pg_namespace n ON n.oid = p.pronamespace WHERE n.nspname = 'public'
      AND p.proname = ANY($1::text[])`, [targets.map(([, name]) => name)]);
    for (const before of baseline.rows.filter((r) => r.proname !== targets[0][1])) {
      const current = after.rows.find((r) => r.proname === before.proname);
      for (const key of ['signature', 'security_definer', 'proconfig', 'acl']) {
        if (JSON.stringify(before[key]) !== JSON.stringify(current[key])) throw new Error(`Contrato cambió: ${before.proname}/${key}`);
      }
      if (!current.definition.includes('public.f_private_asistencia_minutos_tardanza(')) throw new Error('Consumidor no actualizado');
      report.checks.push({ name: `contrato_${before.proname}`, actual: 'conservado' });
    }
    report.status = 'validated_pending_commit';
    fs.writeFileSync(path.join(artifactDir, 'resultado.json'), JSON.stringify(report, null, 2));
    await client.query('COMMIT');
    inTransaction = false;
    report.applied = true;
    report.status = 'committed';
    fs.writeFileSync(path.join(artifactDir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ ...report, artifacts: path.relative(root, artifactDir) }, null, 2));
  } catch (error) {
    if (inTransaction) await client.query('ROLLBACK').catch(() => {});
    // No imprimir objetos de conexión, credenciales ni detalles de filas.
    console.error(JSON.stringify({ status: 'failed', code: error.code || null, message: error.message }));
    process.exitCode = 1;
  } finally { await client.end(); }
}
run();
