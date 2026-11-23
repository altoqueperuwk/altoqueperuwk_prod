// Retira el límite de días de TikTok Live solo en desarrollo, con baseline y rollback.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');

const c = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const sourcePath = path.join(root, 'backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql');
const source = fs.readFileSync(sourcePath, 'utf8');
const names = ['f_private_compensacion_tiktok_validar', 'f_get_compensacion_tiktok_operaciones'];
function extract(name) {
  const start = source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);
  const end = source.indexOf('\n$$;', start);
  if (start < 0 || end < 0) throw new Error(`No se encontró ${name} en el archivo fuente`);
  return source.slice(start, end + '\n$$;'.length);
}
const definitions = names.map(extract);
const permissionSql = [
  'REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_validar(bigint) FROM PUBLIC,anon,authenticated;',
  'REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) FROM PUBLIC,anon;',
  'GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) TO authenticated;',
].join('\n');
const deploymentSql = `${definitions.join('\n\n')}\n${permissionSql}\nNOTIFY pgrst,'reload schema';`;
const sqlLiteral = (value) => `'${JSON.stringify(value).replaceAll("'", "''")}'::jsonb`;

(async () => {
  const dir = artifactDir('tiktok-sin-plazo');
  const report = { environment: 'development', applied: false, functions: names, sourceSha256: hash(deploymentSql) };
  try {
    await c.connect();
    const db = (await c.query('SELECT current_database() AS database, current_user AS role')).rows[0];
    report.database = db.database;
    report.databaseRole = db.role;
    await c.query('BEGIN');
    await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-tiktok-sin-plazo'))");

    const before = (await c.query(
      `SELECT proname, oidvectortypes(proargtypes) AS signature, pg_get_functiondef(oid) AS definition,
              proacl::text AS acl, prosecdef, proconfig
         FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[]) ORDER BY proname`,
      [names],
    )).rows;
    if (before.length !== 2) throw new Error('No existen exactamente las dos funciones esperadas; se cancela sin cambios');
    for (const name of names) {
      const row = before.find((item) => item.proname === name);
      const signature = name === 'f_get_compensacion_tiktok_operaciones' ? 'text,text' : 'bigint';
      if (row.signature.replaceAll(' ', '') !== signature || !row.prosecdef || !(row.proconfig ?? []).includes('search_path=public, auth')) {
        throw new Error(`Firma o seguridad inesperada en ${name}; se cancela sin cambios`);
      }
    }

    const storage = (await c.query("SELECT public,file_size_limit FROM storage.buckets WHERE id='compensaciones-tiktok-live'")).rows[0];
    const policyCount = Number((await c.query("SELECT count(*)::int AS count FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname LIKE 'compensaciones_tiktok_%'")).rows[0].count);
    if (!storage || storage.public || Number(storage.file_size_limit) !== 5242880 || policyCount !== 3) {
      throw new Error('Configuración de evidencia TikTok no coincide con el baseline esperado');
    }

    const eventConfigs = (await c.query("SELECT id,configuracion FROM public.tb_compensacion_evento_tipo WHERE codigo='TIKTOK_LIVE' AND configuracion ? 'dias_maximos_operacion' ORDER BY id")).rows;
    const ruleConfigs = (await c.query(
      `SELECT r.id,r.configuracion FROM public.tb_compensacion_regla r
         JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto
        WHERE co.codigo='COMISION_TIKTOK_LIVE' AND r.configuracion ? 'dias_maximos_operacion' ORDER BY r.id`,
    )).rows;
    const baseline = { functions: before, eventConfigs, ruleConfigs };
    fs.writeFileSync(path.join(dir, 'baseline.json'), JSON.stringify(baseline, null, 2));
    fs.writeFileSync(path.join(dir, 'despliegue.sql'), `BEGIN;\n${deploymentSql}\nUPDATE public.tb_compensacion_evento_tipo SET configuracion=configuracion-'dias_maximos_operacion' WHERE codigo='TIKTOK_LIVE' AND configuracion ? 'dias_maximos_operacion';\nUPDATE public.tb_compensacion_regla r SET configuracion=r.configuracion-'dias_maximos_operacion' FROM public.tb_compensacion_concepto co WHERE co.id=r.id_concepto AND co.codigo='COMISION_TIKTOK_LIVE' AND r.configuracion ? 'dias_maximos_operacion';\nCOMMIT;\n`);
    const restoreConfigs = [
      ...eventConfigs.map((row) => `UPDATE public.tb_compensacion_evento_tipo SET configuracion=${sqlLiteral(row.configuracion)} WHERE id=${Number(row.id)};`),
      ...ruleConfigs.map((row) => `UPDATE public.tb_compensacion_regla SET configuracion=${sqlLiteral(row.configuracion)} WHERE id=${Number(row.id)};`),
    ].join('\n');
    fs.writeFileSync(path.join(dir, 'rollback.sql'), `BEGIN;\n${before.map((row) => row.definition).join('\n\n')}\n${restoreConfigs}\nNOTIFY pgrst,'reload schema';\nCOMMIT;\n`);

    await c.query(deploymentSql);
    await c.query("UPDATE public.tb_compensacion_evento_tipo SET configuracion=configuracion-'dias_maximos_operacion' WHERE codigo='TIKTOK_LIVE' AND configuracion ? 'dias_maximos_operacion'");
    await c.query(
      `UPDATE public.tb_compensacion_regla r SET configuracion=r.configuracion-'dias_maximos_operacion'
        FROM public.tb_compensacion_concepto co
       WHERE co.id=r.id_concepto AND co.codigo='COMISION_TIKTOK_LIVE' AND r.configuracion ? 'dias_maximos_operacion'`,
    );
    const after = (await c.query(
      `SELECT proname, pg_get_functiondef(oid) AS definition, prosecdef, proconfig
         FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[]) ORDER BY proname`,
      [names],
    )).rows;
    for (const row of after) {
      const prior = before.find((item) => item.proname === row.proname);
      if (!row.prosecdef || JSON.stringify(row.proconfig) !== JSON.stringify(prior.proconfig)) throw new Error(`Cambió el contrato seguro de ${row.proname}`);
      if (row.definition.includes('dias_maximos_operacion') || row.definition.includes('make_interval(days')) throw new Error(`Quedó una validación de antigüedad en ${row.proname}`);
    }
    const leftovers = Number((await c.query(
      `SELECT
         (SELECT count(*) FROM public.tb_compensacion_evento_tipo WHERE codigo='TIKTOK_LIVE' AND configuracion ? 'dias_maximos_operacion') +
         (SELECT count(*) FROM public.tb_compensacion_regla r JOIN public.tb_compensacion_concepto co ON co.id=r.id_concepto WHERE co.codigo='COMISION_TIKTOK_LIVE' AND r.configuracion ? 'dias_maximos_operacion') AS count`,
    )).rows[0].count);
    if (leftovers !== 0) throw new Error('Quedaron configuraciones TikTok con límite de antigüedad');

    await c.query(apply ? 'COMMIT' : 'ROLLBACK');
    report.applied = apply;
    report.status = apply ? 'applied_development' : 'validated_rolled_back';
    report.removedConfigRows = { eventTypes: eventConfigs.length, commissionRules: ruleConfigs.length };
    report.checks = ['operaciones_pagadas_sin_limite_de_antiguedad', 'validaciones_pago_cliente_evidencia_conservadas', 'configuracion_tiktok_sin_plazo', 'storage_y_permisos_conservados'];
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ ...report, artifact: dir }));
  } catch (error) {
    await c.query('ROLLBACK').catch(() => {});
    report.status = 'failed_rolled_back';
    report.error = error.message;
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.error(error.message);
    process.exitCode = 1;
  } finally {
    await c.end();
  }
})();
