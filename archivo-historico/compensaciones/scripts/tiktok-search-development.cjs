// Actualiza únicamente la búsqueda de operaciones TikTok en desarrollo.
// Genera baseline, SQL aplicado y rollback antes de hacer cualquier cambio.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');

const c = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const sourcePath = path.join(root, 'backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql');
const source = fs.readFileSync(sourcePath, 'utf8');
const start = source.indexOf('CREATE OR REPLACE FUNCTION public.f_get_compensacion_tiktok_operaciones(');
const end = source.indexOf('\n$$;', start);
if (start < 0 || end < 0) throw new Error('No se encontró la definición de búsqueda TikTok en el archivo SQL');
const definition = source.slice(start, end + '\n$$;'.length);
const permissions = [
  'REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) FROM PUBLIC,anon;',
  'GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) TO authenticated;',
].join('\n');
const deploymentSql = `${definition}\n${permissions}\nNOTIFY pgrst,'reload schema';`;
const report = { environment: 'development', applied: false, function: 'public.f_get_compensacion_tiktok_operaciones(text,text)', sourceSha256: hash(deploymentSql) };

(async () => {
  const dir = artifactDir('tiktok-search');
  try {
    await c.connect();
    const db = (await c.query('SELECT current_database() AS database, current_user AS role')).rows[0];
    report.database = db.database;
    report.databaseRole = db.role;
    await c.query('BEGIN');
    await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-tiktok-search'))");

    const rows = (await c.query(
      `SELECT oidvectortypes(proargtypes) AS signature, pg_get_functiondef(oid) AS definition,
              proacl::text AS acl, prosecdef, proconfig
         FROM pg_proc
        WHERE pronamespace='public'::regnamespace AND proname='f_get_compensacion_tiktok_operaciones'`,
    )).rows;
    if (rows.length !== 1 || rows[0].signature.replaceAll(' ', '') !== 'text,text') {
      throw new Error('La función existente no coincide con la firma esperada; se cancela sin cambios');
    }
    const before = rows[0];
    if (!before.prosecdef || !(before.proconfig ?? []).includes('search_path=public, auth')) {
      throw new Error('La función no conserva el contrato SECURITY DEFINER/search_path esperado');
    }
    const bucket = (await c.query("SELECT public,file_size_limit FROM storage.buckets WHERE id='compensaciones-tiktok-live'")).rows[0];
    const policies = (await c.query("SELECT count(*)::int AS count FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname LIKE 'compensaciones_tiktok_%'")).rows[0];
    if (!bucket || bucket.public || Number(bucket.file_size_limit) !== 5242880 || policies.count !== 3) {
      throw new Error('La configuración de Storage TikTok esperada no está instalada; no se modificó nada');
    }

    fs.writeFileSync(path.join(dir, 'baseline.json'), JSON.stringify(before, null, 2));
    fs.writeFileSync(path.join(dir, 'despliegue.sql'), `BEGIN;\n${deploymentSql}\nCOMMIT;\n`);
    fs.writeFileSync(path.join(dir, 'rollback.sql'), `BEGIN;\n${before.definition}\nNOTIFY pgrst,'reload schema';\nCOMMIT;\n`);

    await c.query(deploymentSql);
    const after = (await c.query(
      `SELECT oidvectortypes(proargtypes) AS signature, pg_get_functiondef(oid) AS definition,
              proacl::text AS acl, prosecdef, proconfig
         FROM pg_proc
        WHERE pronamespace='public'::regnamespace AND proname='f_get_compensacion_tiktok_operaciones'`,
    )).rows[0];
    if (after.signature.replaceAll(' ', '') !== 'text,text' || !after.prosecdef ||
        JSON.stringify(after.proconfig) !== JSON.stringify(before.proconfig) ||
        !after.definition.includes('Ingresa DNI o código de operación') ||
        !after.definition.includes('c.numero_documento=v_dni') ||
        !after.definition.includes("'servicio',op.tipo_servicio")) {
      throw new Error('La verificación posterior a la instalación no pasó');
    }
    await c.query(apply ? 'COMMIT' : 'ROLLBACK');
    report.applied = apply;
    report.status = apply ? 'applied_development' : 'validated_rolled_back';
    report.checks = ['firma_conservada', 'security_definer_y_search_path_conservados', 'busqueda_opcional_dni_codigo', 'storage_preexistente_verificado'];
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
