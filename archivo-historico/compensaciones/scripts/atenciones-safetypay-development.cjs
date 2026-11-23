const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');

// Uso: node <script> <ruta-modulo-pg> [--apply-development]
// Rollback por defecto. El helper valida DATABASE_ENVIRONMENT=development.
const client = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const registroMeta = process.argv.includes('--registro-meta');
const migration = fs.readFileSync(path.join(root, 'backend/backend_implementacion', registroMeta ? '48.compensaciones_safetypay_registro_atc.sql' : '47.compensaciones_atenciones_safetypay_auto.sql'), 'utf8');
const assertions = fs.readFileSync(path.join(root, 'backend/backend_pruebas', registroMeta ? '24.validar_safetypay_registro_atc.sql' : '23.validar_atenciones_safetypay_auto.sql'), 'utf8');
const metaFunctionSource = fs.readFileSync(path.join(root, 'backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql'), 'utf8')
  .match(/CREATE OR REPLACE FUNCTION public\.f_private_compensacion_meta_evaluar\([\s\S]*?\n\$\$;/)?.[0];
const report = { environment: 'development', applied: false, sha256: hash(migration), metaFunctionSha256: metaFunctionSource ? hash(metaFunctionSource) : null, fixtures_reverted: false };
const existingFunctions = async () => (await client.query(`
  SELECT p.oid::regprocedure::text firma, pg_get_functiondef(p.oid) definicion
  FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
  WHERE n.nspname='public' AND p.proname IN (
    'f_post_tb_operacion_proceso','f_patch_tb_operacion_proceso_pagado',
    'f_get_compensacion_atenciones','f_post_compensacion_atencion',
    'f_get_compensacion_atc_bono_seguimiento') ORDER BY firma
`)).rows;
const fixtures = async () => (await client.query("SELECT count(*)::int n FROM public.tb_operacion_proceso WHERE codigo_operacion_deposito_cliente LIKE 'QA-SAFETYPAY-AUTO-%' OR codigo_operacion_deposito_cliente LIKE 'QA-META-SAFETYPAY-%'")).rows[0].n;

(async () => {
  const directory = artifactDir('atc-perfil-safetypay-auto');
  try {
    await client.connect();
    await client.query('BEGIN');
    await client.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
    const original = await existingFunctions();
    const originalFixtures = await fixtures();
    const backup = {
      functions: (await client.query("SELECT pg_get_functiondef(oid) definicion,proacl::text FROM pg_proc WHERE pronamespace='public'::regnamespace AND (proname='f_private_compensacion_atencion_safetypay_insertar' OR proname LIKE '%compensacion_safetypay%')")).rows,
      trigger: (await client.query("SELECT pg_get_triggerdef(oid) definicion FROM pg_trigger WHERE tgrelid='public.tb_operacion_proceso'::regclass AND tgname='trg_compensacion_atencion_safetypay_insertar'")).rows,
      metaFunction: (await client.query("SELECT pg_get_functiondef(oid) definicion,proacl::text acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname='f_private_compensacion_meta_evaluar'")).rows,
    };
    fs.writeFileSync(path.join(directory, 'respaldo.private.json'), JSON.stringify(backup, null, 2));
    await client.query(migration);
    await client.query(migration);
    if (!registroMeta) {
      if (!metaFunctionSource) throw new Error('No se encontró la definición de la meta SafetyPay');
      await client.query(metaFunctionSource);
    }
    await client.query('SAVEPOINT acceptance_fixtures');
    await client.query(assertions);
    await client.query('ROLLBACK TO SAVEPOINT acceptance_fixtures');
    report.fixtures_reverted = await fixtures() === originalFixtures;
    if (!report.fixtures_reverted) throw new Error('Persistieron operaciones de prueba');
    if (JSON.stringify(await existingFunctions()) !== JSON.stringify(original)) throw new Error('Cambio inesperado en una funcion existente');
    report.existing_functions_unchanged = true;
    report.acceptance = registroMeta ? 'Registro desde Meta con permiso propio, operacion pendiente vinculada, aislamiento, rechazo sin permiso y duplicados aprobados' : 'RPC registro y pago, pendiente/valida, bono, mes, aislamiento, liberacion, idempotencia y atribucion de meta a sede del creador aprobados';
    await client.query(apply ? 'COMMIT' : 'ROLLBACK');
    report.applied = apply;
    fs.writeFileSync(path.join(directory, 'despliegue.sql'), migration);
    fs.writeFileSync(path.join(directory, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ ...report, artifact: directory }, null, 2));
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    console.error(error.message);
    process.exitCode = 1;
  } finally {
    await client.end();
  }
})();
