// Ejecuta los tres diagnósticos existentes bajo BEGIN READ ONLY. No guarda PII.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const client = connection(process.argv[2]);
async function run() {
  const report = { environment: 'development', scripts: [], errors: 0, warnings: 0 };
  try {
    await client.connect();
    for (const file of ['17.validar_modelo_compensaciones.sql', '18.validar_integral_compensaciones.sql', '19.preflight_frontend_compensaciones.sql']) {
      const source = fs.readFileSync(path.join(root, 'backend/backend_pruebas', file), 'utf8');
      const results = await client.query(source.replace(/\bBEGIN\s*;/i, 'BEGIN READ ONLY;'));
      const selects = (Array.isArray(results) ? results : [results]).filter((r) => r.command === 'SELECT');
      const item = { file, sha256: hash(source), queries: [] };
      selects.forEach((r, i) => {
        let errors = 0;
        if (file.startsWith('17.')) {
          if (i < 2) errors = r.rows.filter((x) => x.estado !== 'OK').length;
          else if (i === 2 || (i >= 4 && i < selects.length - 1)) errors = r.rowCount;
          else if (i === selects.length - 1) errors = r.rows.filter((x) => x.anon_puede_ejecutar || (x.funcion.startsWith('f_private_') && x.authenticated_puede_ejecutar)).length;
        } else if (file.startsWith('18.')) {
          if (i === 0) errors = Object.values(r.rows[0]).filter((v) => v !== true).length;
          if ([2, 6, 8].includes(i)) errors = r.rowCount;
          if (i === 5) errors = r.rows.filter((x) => x.anon_puede_ejecutar || (x.funcion.startsWith('f_private_') && x.authenticated_puede_ejecutar)).length;
        } else {
          if (i === 0) errors = r.rowCount;
          if (i === 1) errors = Object.values(r.rows[0]).filter((v) => v !== true).length;
          if (i === 2) errors = r.rows.filter((x) => !x.seguridad_correcta || !x.ejecucion_correcta).length;
          if (i === 4) errors = r.rows.filter((x) => x.nivel === 'ERROR').length;
        }
        const safe = r.rows.map((x) => Object.fromEntries(Object.entries(x).filter(([k]) =>
          ['nombre', 'estado', 'funcion', 'nivel', 'codigo', 'entidad', 'errores', 'advertencias', 'total_hallazgos', 'contrato_faltante'].includes(k)
          || typeof x[k] === 'boolean')));
        item.queries.push({ index: i + 1, columns: r.fields.map((f) => f.name), row_count: r.rowCount,
          errors, summary: safe.filter((x) => Object.keys(x).length > 0) });
        report.errors += errors;
        if (file.startsWith('18.') && i === 1) report.warnings = Number(r.rows[0].advertencias);
      });
      report.scripts.push(item);
    }
    const inventory = await client.query(`SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS signature,
      p.prosecdef AS security_definer, p.proconfig, p.proacl::text AS acl FROM pg_proc p
      WHERE p.pronamespace='public'::regnamespace AND (p.proname LIKE '%compensacion%' OR p.proname LIKE '%asistencia%') ORDER BY p.proname`);
    report.contracts = inventory.rows;
    const dir = artifactDir('B0');
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ errors: report.errors, warnings: report.warnings,
      queries: report.scripts.map((s) => ({ file: s.file, count: s.queries.length, errors: s.queries.filter((q) => q.errors) })),
      contracts: inventory.rowCount, artifacts: path.relative(root, dir) }, null, 2));
    if (report.errors) process.exitCode = 1;
  } finally { await client.query('ROLLBACK').catch(() => {}); await client.end(); }
}
run().catch((e) => { console.error(JSON.stringify({ status: 'failed', code: e.code, message: e.message })); process.exitCode = 1; });
