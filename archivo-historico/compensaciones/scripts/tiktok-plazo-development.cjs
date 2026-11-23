// Desarrollo exclusivamente. Guarda baseline y rollback; instala solo el flujo TikTok.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');

const c = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const sourcePath = path.join(root, 'backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql');
const source = fs.readFileSync(sourcePath, 'utf8');
const storageSourcePath = path.join(root, 'backend/backend_implementacion/45.compensaciones_tiktok_evidencia_storage.sql');
const storageSource = fs.readFileSync(storageSourcePath, 'utf8');
const targets = [
  ['f_private_compensacion_tiktok_validar', 'bigint', true],
  ['f_get_compensacion_tiktok_operaciones', 'text,text', true],
  ['f_post_tb_compensacion_evento_enviar', 'bigint,text'],
  ['f_post_tb_compensacion_evento_resolver', 'bigint,character varying,text,numeric,numeric'],
  ['f_private_compensacion_tiktok_storage', 'character varying,text', true],
];
function extract(name) {
  const start = source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);
  if (start < 0) throw new Error(`No se encontro ${name} en ${sourcePath}`);
  const end = source.indexOf('\n$$;', start);
  if (end < 0) throw new Error(`No se pudo delimitar ${name}`);
  return source.slice(start, end + '\n$$;'.length);
}
const definitions = targets.filter(([name]) => name !== 'f_private_compensacion_tiktok_storage').map(([name]) => extract(name));
const permissionSql = [
  'REVOKE ALL ON FUNCTION public.f_private_compensacion_tiktok_validar(bigint) FROM PUBLIC,anon,authenticated;',
  'REVOKE ALL ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) FROM PUBLIC,anon;',
  'GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tiktok_operaciones(text,text) TO authenticated;',
].join('\n');
const deploymentSql = [...definitions, permissionSql, storageSource, "NOTIFY pgrst,'reload schema';"].join('\n\n');
const report = { environment: 'development', applied: false, functions: targets.map(([name]) => name), sourceSha256: hash(deploymentSql) };

(async () => {
  const dir = artifactDir('tiktok-plazo');
  try {
    await c.connect();
    const db = (await c.query('SELECT current_database() AS database, current_user AS role')).rows[0];
    report.database = db.database;
    report.databaseRole = db.role;
    await c.query('BEGIN');
    await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-tiktok-plazo'))");
    const before = (await c.query(
      `SELECT proname,oidvectortypes(proargtypes) AS signature,
              pg_get_functiondef(oid) AS definition,proacl::text AS acl,
              prosecdef,proconfig
         FROM pg_proc
        WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])
        ORDER BY proname`,
      [targets.map(([name]) => name)],
    )).rows;
    const bucketBefore = (await c.query("SELECT id,name,public,file_size_limit,allowed_mime_types FROM storage.buckets WHERE id='compensaciones-tiktok-live'")).rows;
    const policyBefore = (await c.query("SELECT policyname FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname LIKE 'compensaciones_tiktok_%'")).rows;
    if (bucketBefore.length || policyBefore.length) throw new Error('Ya existen objetos de configuración TikTok Storage; se requiere revisar baseline manualmente antes de modificar');
    for (const [name, , optional] of targets) {
      const count = before.filter((row) => row.proname === name).length;
      if (count !== (optional && count === 0 ? 0 : 1)) {
        throw new Error(`Se esperaba exactamente una funcion existente para ${name}; se cancela para no cambiar firmas inesperadas`);
      }
    }
    fs.writeFileSync(path.join(dir, 'baseline.json'), JSON.stringify(before, null, 2));
    fs.writeFileSync(path.join(dir, 'storage-baseline.json'), JSON.stringify({ buckets: bucketBefore, policies: policyBefore }, null, 2));
    fs.writeFileSync(path.join(dir, 'despliegue.sql'), `BEGIN;\n${deploymentSql}\nCOMMIT;\n`);
    const rollback = [
      ...before.map((row) => row.definition),
      ...targets.filter(([name, , optional]) => optional && !before.some((row) => row.proname === name))
        .map(([name, signature]) => `DROP FUNCTION IF EXISTS public.${name}(${signature});`),
      `DROP POLICY IF EXISTS compensaciones_tiktok_delete_orphan ON storage.objects;`,
      `DROP POLICY IF EXISTS compensaciones_tiktok_select ON storage.objects;`,
      `DROP POLICY IF EXISTS compensaciones_tiktok_insert ON storage.objects;`,
      `DO $$ BEGIN IF EXISTS (SELECT 1 FROM storage.objects WHERE bucket_id='compensaciones-tiktok-live') THEN RAISE EXCEPTION 'El bucket ya tiene archivos; no se puede retirar automáticamente'; END IF; DELETE FROM storage.buckets WHERE id='compensaciones-tiktok-live'; END $$;`,
    ].join('\n\n');
    fs.writeFileSync(path.join(dir, 'rollback.sql'), `BEGIN;\n${rollback}\nNOTIFY pgrst,'reload schema';\nCOMMIT;\n`);

    await c.query(deploymentSql);
    const after = (await c.query(
      `SELECT proname,oidvectortypes(proargtypes) AS signature,
              pg_get_functiondef(oid) AS definition,proacl::text AS acl,
              prosecdef,proconfig
         FROM pg_proc
        WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])
        ORDER BY proname`,
      [targets.map(([name]) => name)],
    )).rows;
    for (const [name, signature, optional] of targets) {
      const row = after.find((item) => item.proname === name);
      if ((!row && !optional) || (row && row.signature.replaceAll(' ', '') !== signature.replaceAll(' ', ''))) throw new Error(`Firma inesperada luego de instalar ${name}`);
      if (!row) continue;
      const prior = before.find((item) => item.proname === name);
      if (!prior) continue;
      if (prior.prosecdef !== row.prosecdef || JSON.stringify(prior.proconfig) !== JSON.stringify(row.proconfig)) {
        throw new Error(`Cambió el contrato SECURITY DEFINER/configuración de ${name}`);
      }
    }
    const bucketAfter = (await c.query("SELECT public,file_size_limit,allowed_mime_types FROM storage.buckets WHERE id='compensaciones-tiktok-live'")).rows[0];
    if (!bucketAfter || bucketAfter.public || Number(bucketAfter.file_size_limit) !== 5242880) throw new Error('El bucket privado no quedó con el límite de tamaño esperado');
    const installedPolicies = (await c.query("SELECT policyname FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname LIKE 'compensaciones_tiktok_%' ORDER BY policyname")).rows;
    if (installedPolicies.length !== 3) throw new Error('No se instalaron las tres políticas de Storage');
    report.checks = ['firmas_existentes', 'firmas_conservadas', 'security_definer_y_search_path_conservados'];
    await c.query(apply ? 'COMMIT' : 'ROLLBACK');
    report.applied = apply;
    report.status = apply ? 'applied_development' : 'validated_rolled_back';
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
