// Aplica exclusivamente el vínculo de tramo del bono de puntualidad en desarrollo.
const fs = require('node:fs');
const path = require('node:path');
const { connection, root, artifactDir, hash } = require('./db-development.cjs');
const client = connection(process.argv[2]);

(async () => {
  const source = fs.readFileSync(path.join(root,
    'backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql'), 'utf8');
  const start = source.indexOf('CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_simular(');
  const end = source.indexOf('$$;', start) + 3;
  if (start < 0 || end <= start) throw new Error('No se encontró la función esperada');
  const ddl = source.slice(start, end);
  if (!ddl.includes('JOIN public.tb_asistencia_jornada j ON j.id=(b.datos->>\'id_jornada\')::bigint')) {
    throw new Error('El vínculo de puntualidad no está en la fuente');
  }
  await client.connect();
  try {
    await client.query('BEGIN');
    await client.query("SET LOCAL lock_timeout='5s'");
    const signature = 'public.f_private_compensacion_liquidacion_simular(bigint,bigint)';
    const before = (await client.query('SELECT pg_get_functiondef($1::regprocedure) AS ddl', [signature])).rows[0].ddl;
    await client.query(ddl);
    const after = (await client.query('SELECT pg_get_functiondef($1::regprocedure) AS ddl', [signature])).rows[0].ddl;
    if (!/fecha_inicio_tramo[\s\S]{0,80}t\.fecha_inicio/.test(after)) {
      throw new Error('La función instalada no contiene el tramo');
    }
    const dir = artifactDir('ATC-PUNTUALIDAD-TRAMO');
    const report = { environment: 'development', signature, beforeHash: hash(before), afterHash: hash(after),
      sourceHash: hash(ddl), committed: false, changed: hash(before) !== hash(after) };
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    await client.query('COMMIT');
    report.committed = true;
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ ...report, artifact: path.relative(root, dir) }));
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    throw error;
  } finally { await client.end(); }
})().catch((error) => { console.error(error.message); process.exitCode = 1; });
