/* Development only. Default: install + verify + ROLLBACK.
 * --apply --verified-report <successful report.json>: repeat every check, then commit definitions/permissions only.
 * Never writes connection details, actor identities, SQL bodies, customer data or raw server errors to reports.
 */
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');

const plan = [
  ['66.compensaciones_facturacion.sql'],
  ['69.compensaciones_facturacion_descuentos.sql'],
  ['20.compensaciones_seguridad_personal_funciones.sql', ['f_private_compensacion_contexto', 'f_private_compensacion_evento_contexto']],
  ['29.compensaciones_incidencias_funciones.sql', ['f_private_compensacion_incidencia_validar_alcance', 'f_private_compensacion_incidencia_penalidad_registrada', 'f_get_tb_compensacion_incidencia_catalogo', 'f_get_tb_compensacion_incidencia', 'f_post_tb_compensacion_incidencia', 'f_post_tb_compensacion_incidencia_resolver']],
  ['59.compensaciones_mis_bonos_descuentos.sql', ['f_private_compensacion_mis_bonos_catalogo', 'f_private_compensacion_mis_bonos_datos']],
  ['67.compensaciones_facturacion_auditoria.sql'],
  ['30.compensaciones_preliquidacion_funciones.sql', ['f_private_compensacion_liquidacion_simular']],
  ['68.compensaciones_facturacion_permisos.sql'],
];
function definitions(source, names) {
  const all = [...source.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)\([\s\S]*?\r?\n\$\$;/g)];
  for (const name of names) assert.ok(all.some(m => m[1] === name), `Missing definition: ${name}`);
  return all.filter(m => names.includes(m[1])).map(m => m[0]);
}
function readSources() {
  return new Map(plan.map(([file]) => [file, fs.readFileSync(path.join(root, 'backend/backend_implementacion', file), 'utf8')]));
}
const sourceHashes = sources => Object.fromEntries([...sources].map(([file, source]) => [file, hash(source)]));
const codes = ['BONO_PUNTUALIDAD', 'BONO_DETECCION_ERROR_PAGO', 'BONO_OPERACION_EXTRA', 'BONO_INNOVACION', 'COMISION_REFERIDO', 'PENALIDAD_TARDANZA', 'FAC_ERROR_SOLUCION', 'FAC_ERROR_SIN_SOLUCION', 'FAC_UNIFORME', 'FAC_INDISCIPLINA'];
const quoteId = text => '"' + String(text).replaceAll('"', '""') + '"';

async function backupBefore(c, dir, sources) {
  const names = [...new Set(plan.flatMap(([file, selected]) => selected ?? [...sources.get(file).matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)\(/g)].map(m => m[1])))];
  const rows = (await c.query(`SELECT p.oid::regprocedure::text signature,p.proname,pg_get_functiondef(p.oid) definition,
    pg_get_userbyid(p.proowner) owner,p.proacl::text raw_acl,
    (SELECT coalesce(jsonb_agg(jsonb_build_object('grantee',CASE WHEN a.grantee=0 THEN 'PUBLIC' ELSE pg_get_userbyid(a.grantee) END,
      'privilege',a.privilege_type,'grantable',a.is_grantable)),'[]')
      FROM aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a) acl
    FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname=ANY($1::text[]) ORDER BY p.proname,p.oid`, [names])).rows;
  const restore = ['-- Development backup before installation. Sensitive: keep local. Restore deliberately in a transaction.', 'BEGIN;'];
  for (const fn of rows) {
    restore.push(fn.definition.trim().replace(/;?$/, ';'));
    const roles = new Set(['PUBLIC', 'anon', 'authenticated', ...fn.acl.map(a => a.grantee)]);
    restore.push(`REVOKE ALL ON FUNCTION ${fn.signature} FROM ${[...roles].map(r => r === 'PUBLIC' ? 'PUBLIC' : quoteId(r)).join(',')};`);
    for (const acl of fn.acl) restore.push(`GRANT ${acl.privilege} ON FUNCTION ${fn.signature} TO ${acl.grantee === 'PUBLIC' ? 'PUBLIC' : quoteId(acl.grantee)}${acl.grantable ? ' WITH GRANT OPTION' : ''};`);
    restore.push(`ALTER FUNCTION ${fn.signature} OWNER TO ${quoteId(fn.owner)};`);
  }
  restore.push('COMMIT;', '-- Newly added functions are listed separately in functions-added.json after installation; these had no prior definition.');
  fs.writeFileSync(path.join(dir, 'functions-before.sql'), restore.join('\n\n'), { mode: 0o600 });
  fs.writeFileSync(path.join(dir, 'acl-before.json'), JSON.stringify(rows.map(({ definition, ...row }) => row), null, 2), { mode: 0o600 });
  const permissions = {};
  for (const table of ['tb_permiso_usuario', 'tb_permiso_menu']) permissions[table] = (await c.query(`SELECT * FROM public.${table} ORDER BY id`)).rows;
  fs.writeFileSync(path.join(dir, 'permissions-before.json'), JSON.stringify(permissions, null, 2), { mode: 0o600 });
  return { names, rows };
}

async function main() {
  const args = process.argv.slice(2);
  const apply = args.includes('--apply');
  const reportIndex = args.indexOf('--verified-report');
  const known = new Set(['--apply', '--verified-report', '--check-sources']);
  for (let i = 0; i < args.length; i++) {
    assert.ok(known.has(args[i]), 'Unknown argument');
    if (args[i] === '--verified-report') { assert.ok(args[++i], 'Missing verified report'); }
  }
  const sources = readSources();
  const hashes = sourceHashes(sources);
  for (const [file, names] of plan) if (names) definitions(sources.get(file), names);
  if (args.includes('--check-sources')) {
    assert.ok(!apply, '--check-sources cannot apply');
    console.log(JSON.stringify({ development: true, sourceValidation: 'passed', installationOrder: plan.map(([f]) => f), hashes }));
    return;
  }
  let previous;
  if (apply) {
    assert.ok(reportIndex >= 0, '--apply requires --verified-report from a previous rollback run');
    previous = JSON.parse(fs.readFileSync(path.resolve(args[reportIndex + 1]), 'utf8'));
    assert.equal(previous.development, true);
    assert.equal(previous.status, 'passed');
    assert.equal(previous.applied, false);
    assert.equal(previous.fixturesReverted, true);
    assert.deepEqual(previous.sourceHashes, hashes, 'Sources changed after verification; verify again');
  }
  const dir = artifactDir('facturacion');
  const result = { development: true, status: 'running', applied: false, fixturesReverted: false,
    sourceHashes: hashes, installationOrder: plan.map(([file]) => file), checks: [], dependencyUpdates: [],
    limitations: ['Rollback does not rewind PostgreSQL sequences.', 'Single-session verification; concurrency is not stress-tested.'] };
  let stage = 'connect';
  const c = connection(path.join(root, 'tmp/liderazgo-runtime/node_modules/pg'));
  let connected = false;
  let inTransaction = false;
  const ok = name => { result.checks.push(name); console.log('OK ' + name); };
  const q = (sql, params = []) => c.query(sql, params);
  const value = async (sql, params = []) => (await q(sql, params)).rows[0]?.v;
  const actor = async (user, role = false) => {
    await q('RESET ROLE');
    await q("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",
      [user.auth_user_id, JSON.stringify({ sub: user.auth_user_id, role: 'authenticated' })]);
    if (role) await q('SET LOCAL ROLE authenticated');
  };
  // An assertion failure is never accepted as an expected database denial.
  const deny = async (sql, params = [], pattern = /permiso|acceso|propio|administraci|report|responsab|independ|perfil|concepto|corresponde|exclusiv/i, sqlstate) => {
    await q('SAVEPOINT expected_denial');
    let cause;
    try { await q(sql, params); } catch (error) { cause = error; }
    await q('ROLLBACK TO SAVEPOINT expected_denial');
    await q('RELEASE SAVEPOINT expected_denial');
    assert.ok(cause, 'Expected database rejection');
    assert.match(cause.message, pattern);
    if (sqlstate) assert.equal(cause.code, sqlstate);
    else assert.equal(cause.code, 'P0001', 'Expected business rejection, not a SQL/programming error');
  };
  const fingerprint = async (table, where = '', params = []) => value(
    `SELECT md5(coalesce(string_agg(row_to_json(t)::text,E'\n' ORDER BY t.id),'')) v FROM public.${table} t ${where}`, params);
  const economicTables = ['tb_compensacion_evento', 'tb_compensacion_evento_revision', 'tb_compensacion_evento_referencia', 'tb_compensacion_plan_version', 'tb_compensacion_asignacion', 'tb_compensacion_liquidacion', 'tb_compensacion_ajuste', 'tb_cliente', 'tb_operacion_proceso'];
  const economics = async () => {
    const snapshot = {};
    for (const table of economicTables) snapshot[table] = await fingerprint(table);
    return snapshot;
  };
  try {
    await c.connect(); connected = true;
    await q('BEGIN ISOLATION LEVEL REPEATABLE READ'); inTransaction = true;
    await q("SET LOCAL lock_timeout='10s'");
    await q("SELECT pg_advisory_xact_lock(hashtext('compensaciones-facturacion-development'))");
    result.targetFingerprint = await value("SELECT md5(current_database()||':'||coalesce(inet_server_addr()::text,'local')||':'||coalesce(inet_server_port()::text,'')) v");
    if (apply) assert.equal(previous.targetFingerprint, result.targetFingerprint, 'Different development database');
    const users = (await q('SELECT id,id_rol,id_sucursal,auth_user_id FROM public.tb_usuario WHERE auth_user_id IS NOT NULL AND NOT coalesce(flag_super_admin,false) ORDER BY id')).rows;
    const admin = users.find(u => Number(u.id_rol) === 1);
    const fact = users.find(u => Number(u.id) === 19 && Number(u.id_rol) === 5);
    const head = users.find(u => Number(u.id) === 15 && Number(u.id_rol) === 3);
    const atc = users.find(u => Number(u.id) === 24 && Number(u.id_rol) === 4);
    assert.ok(admin && fact && head && atc, 'Required development actors unavailable');
    const before = await economics();
    stage = 'local-backups';
    const backups = await backupBefore(c, dir, sources);
    ok('local-recoverable-definitions-acls-and-permission-backups-before-install');
    const unaffectedPerms = await fingerprint('tb_permiso_usuario', 'WHERE t.id_usuario IN ($1,$2)', [head.id, atc.id]);
    const operationalPerms = await value(`SELECT md5(coalesce(string_agg(row_to_json(pu)::text,E'\n' ORDER BY pu.id),'')) v
      FROM tb_permiso_usuario pu JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu WHERE pm.ruta NOT LIKE '/compensaciones/%'`);
    stage = 'install';
    const installedNames = new Set();
    for (const [file, selected] of plan) {
      stage = 'install:' + file;
      const source = sources.get(file);
      if (file.startsWith('68.')) await actor(admin);
      if (selected) {
        for (const sql of definitions(source, selected)) {
          // 59 changes only the role overload; preserve the original no-argument ATC catalog.
          if (file.startsWith('59.') && /^CREATE OR REPLACE FUNCTION public\.f_private_compensacion_mis_bonos_catalogo\(\s*\)/.test(sql)) continue;
          if (sql.startsWith('CREATE OR REPLACE FUNCTION public.f_private_compensacion_incidencia_penalidad_registrada(')) {
            const body = sql.match(/\$\$([\s\S]*?)\$\$;/)[1].replace(/\r\n/g, '\n').trim();
            const existing = await value("SELECT prosrc v FROM pg_proc WHERE oid=to_regprocedure('public.f_private_compensacion_incidencia_penalidad_registrada(bigint)')");
            const needed = existing == null || existing.replace(/\r\n/g, '\n').trim() !== body;
            result.dependencyUpdates.push({ function: 'f_private_compensacion_incidencia_penalidad_registrada', installed: needed, reason: existing == null ? 'missing' : needed ? 'outdated-body' : 'already-current' });
            if (!needed) continue;
          }
          await q(sql);
        }
        // Extracted functions retain existing ACL; new private helpers must also receive their source REVOKE.
        for (const match of source.matchAll(/REVOKE ALL ON FUNCTION\s+public\.(\w+)\([\s\S]*?;/g))
          if (selected.includes(match[1])) await q(match[0]);
      } else await q(source);
      for (const match of source.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)\(/g))
        if (!selected || selected.includes(match[1])) installedNames.add(match[1]);
    }
    const beforeSignatures = new Set(backups.rows.map(fn => fn.signature));
    const added = (await q("SELECT p.oid::regprocedure::text signature FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=ANY($1::text[]) ORDER BY p.proname,p.oid", [backups.names])).rows.filter(fn => !beforeSignatures.has(fn.signature));
    fs.writeFileSync(path.join(dir, 'functions-added.json'), JSON.stringify(added, null, 2), { mode: 0o600 });
    ok('installation-order-66-69-20-29-59-67-30-68-with-admin-jwt');
    stage = 'permissions';
    const perms = await fingerprint('tb_permiso_usuario');
    await actor(admin); await q(sources.get('68.compensaciones_facturacion_permisos.sql'));
    assert.equal(await fingerprint('tb_permiso_usuario'), perms);
    assert.equal(await fingerprint('tb_permiso_usuario', 'WHERE t.id_usuario IN ($1,$2)', [head.id, atc.id]), unaffectedPerms);
    assert.equal(await value(`SELECT md5(coalesce(string_agg(row_to_json(pu)::text,E'\n' ORDER BY pu.id),'')) v
      FROM tb_permiso_usuario pu JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu WHERE pm.ruta NOT LIKE '/compensaciones/%'`), operationalPerms);
    ok('permission-migration-idempotent-atc-head-and-operational-permissions-unchanged');
    const functions = (await q(`SELECT p.oid, p.proname, p.oid::regprocedure::text signature,
      has_function_privilege('anon',p.oid,'EXECUTE') anon,
      has_function_privilege('authenticated',p.oid,'EXECUTE') authenticated,
      EXISTS(SELECT 1 FROM aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a WHERE a.grantee=0 AND a.privilege_type='EXECUTE') public
      FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=ANY($1::text[])`, [[...installedNames]])).rows;
    for (const fn of functions) {
      assert.equal(fn.anon, false, 'anon ACL: ' + fn.proname);
      assert.equal(fn.public, false, 'PUBLIC ACL: ' + fn.proname);
      assert.equal(fn.authenticated, !fn.proname.startsWith('f_private_'), 'authenticated ACL: ' + fn.proname);
    }
    ok('all-installed-private-and-public-function-acls');
    stage = 'scope';
    await actor(fact);
    const own = await value("SELECT f_private_compensacion_contexto('MIS_BONOS','CONSULTAR') v");
    assert.equal(own.alcance, 'PROPIO'); assert.equal(Number(own.id_colaborador), 18);
    for (const resource of ['ASISTENCIA', 'COLABORADORES', 'INCIDENCIAS', 'EVIDENCIAS', 'AUDITORIA', 'REFERIDOS', 'BONO:PROPUESTA_INNOVACION']) {
      const ctx = await value('SELECT f_private_compensacion_contexto($1,\'CONSULTAR\') v', [resource]);
      assert.equal(ctx.alcance, 'PROPIO'); assert.equal(ctx.puede_aprobar, false); assert.equal(ctx.puede_pagar, false);
    }
    for (const resource of ['LIQUIDACIONES', 'CIERRES', 'CONFIGURACION', 'REPORTES', 'CALIFICACIONES', 'BONO:LIDERAZGO_SUBORDINADO', 'BONO:META_SEDE_SAFETYPAY', 'BONO:TIKTOK_LIVE'])
      await deny("SELECT f_private_compensacion_contexto($1,'CONSULTAR')", [resource]);
    for (const action of ['APROBAR', 'REVISAR', 'PAGAR']) await deny("SELECT f_private_compensacion_contexto('AUDITORIA',$1)", [action]);
    const catalog = await value('SELECT f_get_tb_compensacion_incidencia_catalogo() v');
    assert.equal(catalog.reportantes.length, 1); assert.equal(Number(catalog.reportantes[0].id), Number(own.id_colaborador));
    assert.ok(catalog.tipos.every(t => t.codigo === 'REPORTE_PENALIDAD'));
    ok('facturacion-own-scope-and-no-payroll-or-administrative-capabilities');
    const today = await value("SELECT (statement_timestamp() AT TIME ZONE 'America/Lima')::date::text v");
    const month = today.slice(0, 7) + '-01';
    const dashboard = await value('SELECT f_get_compensacion_facturacion($1) v', [month]);
    const configured = [...dashboard.reglas, ...dashboard.penalidades];
    for (const code of codes) assert.ok(configured.some(r => r.codigo === code), 'Missing PDF concept: ' + code);
    const expected = { BONO_PUNTUALIDAD: 50, BONO_DETECCION_ERROR_PAGO: 20, BONO_OPERACION_EXTRA: 0.2, BONO_INNOVACION: 50, PENALIDAD_TARDANZA: 0.7, FAC_ERROR_SOLUCION: 100, FAC_ERROR_SIN_SOLUCION: 200, FAC_UNIFORME: 10, FAC_INDISCIPLINA: 15 };
    for (const [code, amount] of Object.entries(expected)) assert.equal(Number(configured.find(r => r.codigo === code).monto), amount, code);
    assert.equal(Number(configured.find(r => r.codigo === 'COMISION_REFERIDO').porcentaje), 0.4);
    const ownCatalog = (await q('SELECT codigo FROM f_private_compensacion_mis_bonos_catalogo(5::bigint)')).rows.map(r => r.codigo);
    assert.deepEqual(ownCatalog.sort(), [...codes].sort());
    await q("SELECT f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO')", [month]);
    ok('dashboard-and-own-summary-ten-pdf-concepts-and-configured-rates');
    await actor(fact, true);
    await q('SELECT f_get_compensacion_facturacion_auditoria_contexto()');
    await q('SELECT f_get_compensacion_facturacion($1)', [month]);
    await deny("SELECT f_private_compensacion_facturacion_descuento_incidente(0)", [], /permission denied/i, '42501');
    await q('RESET ROLE'); await q('SET LOCAL ROLE anon');
    await deny('SELECT f_get_compensacion_facturacion($1)', [month], /permission denied/i, '42501');
    await deny('SELECT f_get_compensacion_facturacion_auditoria_contexto()', [], /permission denied/i, '42501');
    await q('RESET ROLE'); ok('actual-authenticated-and-anonymous-role-boundaries');

    stage = 'fixtures';
    await q('SAVEPOINT rollback_fixtures');
    // Fixture rows never survive this savepoint, even in --apply mode.
    const token = crypto.randomUUID();
    const clone = async (table, seed, patch) => {
      assert.ok(['tb_cliente', 'tb_operacion_proceso', 'tb_compensacion_asignacion'].includes(table));
      const columns = await value(`SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) v FROM pg_attribute
        WHERE attrelid=$1::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='' AND attname<>'id'`, ['public.' + table]);
      return (await q(`INSERT INTO public.${table}(${columns}) SELECT ${columns} FROM jsonb_populate_record(NULL::public.${table},$1::jsonb) RETURNING *`, [JSON.stringify({ ...seed, ...patch })])).rows[0];
    };
    const customerSeed = (await q('SELECT * FROM tb_cliente ORDER BY id DESC LIMIT 1')).rows[0];
    const operationSeed = (await q("SELECT * FROM tb_operacion_proceso WHERE upper(tipo_servicio)='EFECTIVIZACION' AND id_cliente IS NOT NULL ORDER BY id DESC LIMIT 1")).rows[0];
    assert.ok(customerSeed && operationSeed, 'Development fixture templates unavailable');
    let dni;
    do { dni = String(98000000 + crypto.randomInt(1000000)); } while (await value('SELECT EXISTS(SELECT 1 FROM tb_cliente WHERE numero_documento=$1) v', [dni]));
    const customer = await clone('tb_cliente', customerSeed, { numero_documento: dni, nombre: 'QA FACTURACION ROLLBACK', nombre_completo: 'QA FACTURACION ROLLBACK' });
    const operation = async (code, instant, paid = false) => clone('tb_operacion_proceso', operationSeed, {
      id_cliente: customer.id, dni_cliente: dni, nombre_cliente: 'QA FACTURACION ROLLBACK', id_usuario: admin.id,
      id_operacion_padre: null, id_operacion_match: null, tipo_servicio: 'EFECTIVIZACION', tipo_flujo_pago_deuda: null,
      nombre_estado: paid ? 'Pagado' : 'Pendiente', fecha_registro: instant, fecha_deposito_cliente: instant,
      fecha_pagado: paid ? instant : null, monto_deposito_cliente: 1000, codigo_operacion_deposito_cliente: code,
    });
    const save = async ({ type = 'DETECCION_ERROR_PAGO', code = null, error = 'MONTO', op = null, id = null, key = crypto.randomUUID() } = {}) => value(
      'SELECT f_post_compensacion_facturacion_auditoria_guardar($1,$2,$3,$4,$5,$6,$7,$8,$9) v',
      [type, dni, code, 'https://example.test/qa-facturacion/' + token, 'QA reporte propio con sustento', error, op, id, key]);
    const saveSql = 'SELECT f_post_compensacion_facturacion_auditoria_guardar($1,$2,$3,$4,$5,$6,$7,$8,$9)';
    const extraArgs = (code, op = null, id = null) => ['OPERACION_EXTRA', dni, code, 'https://example.test/qa-facturacion/' + token, 'QA reporte propio con sustento', null, op, id, crypto.randomUUID()];
    const beforeDate = new Date(Date.now() - 3600000).toISOString();
    const errorOp = await operation('QA-ERROR-' + token, beforeDate);
    await actor(fact, true);
    const operations = await value('SELECT f_get_compensacion_facturacion_auditoria_operaciones($1) v', [dni]);
    assert.ok(operations.items.some(item => Number(item.id) === Number(errorOp.id)));
    await actor(admin);
    await q('SAVEPOINT bank_scope_fixture');
    await q(`UPDATE tb_permiso_usuario pu SET id_estado=(SELECT id FROM tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1)
      FROM tb_permiso_menu pm WHERE pu.id_permiso_menu=pm.id AND pu.id_usuario=$1 AND pm.ruta LIKE '/operaciones/%'`, [fact.id]);
    await actor(fact, true);
    assert.equal((await value('SELECT f_get_compensacion_facturacion_auditoria_operaciones($1) v', [dni])).items.length, 0);
    await deny(saveSql, ['DETECCION_ERROR_PAGO', dni, null, 'QA evidencia', 'QA banco sin acceso', 'MONTO', errorOp.id, null, crypto.randomUUID()], /Operacion inexistente/i);
    await actor(admin, true);
    assert.ok((await value('SELECT f_get_compensacion_facturacion_auditoria_operaciones($1) v', [dni])).items.some(item => Number(item.id)===Number(errorOp.id)));
    await q('RESET ROLE');
    await q('ROLLBACK TO SAVEPOINT bank_scope_fixture'); await q('RELEASE SAVEPOINT bank_scope_fixture');
    await actor(fact, true);
    ok('actual-bank-permissions-guard-search-and-save-with-independent-admin-review');
    const report = await save({ op: errorOp.id });
    assert.equal(report.estado_evento, 'PENDIENTE'); assert.equal(report.importe_aprobado, null);
    await deny("SELECT f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','QA')", [report.id]);
    await actor(fact);
    await deny("SELECT f_private_compensacion_evento_contexto($1,'REGISTRAR')", [report.id_tipo_evento]);
    await actor(admin);
    await deny("SELECT f_private_compensacion_incidencia_validar_alcance($1,'EDITAR')", [report.id]);
    await actor(admin, true);
    for (const sql of [
      "SELECT f_post_tb_compensacion_incidencia_observar($1,'intento')",
      "SELECT f_patch_tb_compensacion_incidencia($1,'intento')",
      "SELECT f_post_tb_compensacion_incidencia_referencia($1,'OTRA')",
    ]) await deny(sql, [report.id], /especializad|exclusiv|auditoria.*Facturacion|Facturacion.*auditoria/i);
    ok('dedicated-audit-rejects-generic-observe-patch-reference-and-event-context');
    const approved = await value("SELECT f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','QA revision independiente') v", [report.id]);
    assert.equal(Number(approved.importe_aprobado), 20);
    await actor(fact, true);
    const paidOp = await (async () => { await actor(admin); return operation('QA-PAID-' + token, beforeDate, true); })();
    await actor(fact, true);
    const paidReport = await save({ op: paidOp.id, error: 'CUENTA' });
    await actor(admin, true);
    assert.equal(Number((await value("SELECT f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','QA error despues del pago') v", [paidReport.id])).importe_aprobado), 20);
    ok('error-monto-before-payment-and-cuenta-after-payment-admin-only-20');
    await actor(fact, true);
    await deny(saveSql, extraArgs('QA-ERROR-' + token), /ya tiene una operacion real|no es operacion extra/i);
    await deny(saveSql, extraArgs('QA-NEW-' + token, errorOp.id), /antes de ingresarla/i);
    const external = 'QA-EXTRA-' + token;
    const extra = await save({ type: 'OPERACION_EXTRA', code: external, error: null });
    await actor(admin, true);
    await deny("SELECT f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','QA')", [extra.id], /vincula.*operacion/i);
    await actor(admin);
    const afterReport = await value("SELECT clock_timestamp()+interval '1 second' v");
    const wrong = await operation('QA-WRONG-' + token, afterReport);
    const matching = await operation(external.toLowerCase(), afterReport);
    await actor(fact, true);
    await deny(saveSql, extraArgs(external, wrong.id, extra.id), /codigo.*coincidir/i);
    await deny(saveSql, extraArgs(external, errorOp.id, extra.id), /despues del reporte/i);
    await save({ type: 'OPERACION_EXTRA', code: external, error: null, op: matching.id, id: extra.id });
    await actor(admin, true);
    assert.equal(Number((await value("SELECT f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','QA comprobante y cronologia verificados') v", [extra.id])).importe_aprobado), 0.2);
    ok('extra-before-operation-code-match-existing-voucher-denied-and-admin-020');

    await actor(admin);
    // A second report with another beneficiary/reporting user must be invisible to role 5.
    const foreign = await cloneEvent(c, report, { id_usuario_registra: head.id, id_colaborador_beneficiario: (await value("SELECT id v FROM tb_compensacion_colaborador WHERE id_usuario=$1", [head.id])), clave_origen: 'QA-FOREIGN-' + token });
    await actor(fact, true);
    const list = await value('SELECT f_get_compensacion_facturacion_auditoria($1,$1,NULL,$2,1,100) v', [today, dni]);
    assert.ok(list.items.some(item => Number(item.id) === Number(report.id)));
    assert.ok(!list.items.some(item => Number(item.id) === Number(foreign.id)));
    assert.ok(list.items.every(item => Number(item.id_usuario_registra) === Number(fact.id) && Number(item.id_colaborador_beneficiario) === Number(own.id_colaborador)));
    await actor(admin, true);
    const adminList = await value('SELECT f_get_compensacion_facturacion_auditoria($1,$1,NULL,$2,1,100) v', [today, dni]);
    assert.ok(adminList.items.some(item => Number(item.id) === Number(foreign.id)));
    await actor(admin);
    await q('UPDATE tb_compensacion_evento SET estado_evento=\'PENDIENTE\',id_usuario_registra=$2 WHERE id=$1', [foreign.id, admin.id]);
    await actor(admin, true);
    await deny("SELECT f_post_compensacion_facturacion_auditoria_resolver($1,'APROBADO','QA')", [foreign.id], /independiente/i);
    ok('own-list-scope-and-independent-administrator-review');
    await actor(admin);
    const period = await value('SELECT id v FROM tb_compensacion_periodo WHERE periodo=$1', [month]);
    assert.ok(period, 'Current development period required');
    const details = (await q('SELECT d FROM f_private_compensacion_facturacion_auditoria_detalles($1,$2) d', [period, own.id_colaborador])).rows.map(r => r.d);
    for (const [event, amount] of [[report, 20], [paidReport, 20], [extra, 0.2]]) {
      const lines = details.filter(line => Number(line.id_evento) === Number(event.id));
      assert.equal(lines.length, 1); assert.equal(Number(lines[0].importe), amount);
    }
    const preview = await value('SELECT f_private_compensacion_liquidacion_simular($1,$2) v', [period, own.id_colaborador]);
    for (const event of [report, paidReport, extra]) assert.equal(preview.detalles.filter(line => Number(line.id_evento) === Number(event.id)).length, 1);
    ok('preliquidation-approved-audit-lines-once-without-double-payment');
    stage = 'incident-api-fixtures';
    await incidenceChecks({ c, q, value, deny, own, fact, admin, head, atc, actor, ok, today, token });
    stage = 'penalty-fixtures';
    await penaltyChecks({ q, value, own, fact, admin, actor, ok });
    await q('ROLLBACK TO SAVEPOINT rollback_fixtures'); await q('RELEASE SAVEPOINT rollback_fixtures');
    result.fixturesReverted = true;
    stage = 'regressions';
    for (const [user, expectedScope] of [[atc, 'PROPIO'], [head, 'SEDE']]) {
      await actor(user);
      assert.equal((await value("SELECT f_private_compensacion_contexto('ASISTENCIA','CONSULTAR') v")).alcance, expectedScope);
      assert.equal((await value("SELECT f_private_compensacion_contexto('MIS_BONOS','CONSULTAR') v")).alcance, 'PROPIO');
      await q("SELECT f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO')", [month]);
      await deny('SELECT f_get_compensacion_facturacion($1)', [month]);
      await deny('SELECT f_get_compensacion_facturacion_auditoria_contexto()');
    }
    await actor(head); await q('SELECT f_get_compensacion_jefatura($1)', [month]);
    await actor(admin); assert.equal((await value("SELECT f_private_compensacion_contexto('CONFIGURACION','CONFIGURAR') v")).alcance, 'GLOBAL');
    assert.deepEqual(await economics(), before, 'Fixtures or economic mutations survived rollback');
    ok('atc-head-admin-regressions-and-economic-state-unchanged');
    assert.deepEqual(sourceHashes(readSources()), hashes, 'Sources changed during verification; retry');
    stage = 'finish';
    await q(apply ? 'COMMIT' : 'ROLLBACK'); inTransaction = false;
    result.status = 'passed'; result.applied = apply;
  } catch (error) {
    if (connected && inTransaction) {
      try { await q('ROLLBACK'); result.fixturesReverted = true; } catch { result.rollbackUnconfirmed = true; }
    }
    result.status = 'failed'; result.failedStage = stage;
    // Deliberately exclude message/detail/where/query/parameters, which can contain database data.
    result.errorCode = typeof error.code === 'string' ? error.code : 'VERIFICATION_ASSERTION';
    result.scriptLocations = [...String(error.stack ?? '').matchAll(/facturacion-development\.cjs:(\d+):(\d+)/g)].map(m => ({ line: Number(m[1]), column: Number(m[2]) }));
    console.error('FAILED ' + stage + ' (' + result.errorCode + ')');
    process.exitCode = 1;
  } finally {
    if (connected) await c.end();
    result.completedAt = new Date().toISOString();
    fs.writeFileSync(path.join(dir, 'report.json'), JSON.stringify(result, null, 2));
    console.log('Report: ' + path.relative(root, path.join(dir, 'report.json')));
  }
}

async function cloneEvent(c, event, patch) {
  const columns = (await c.query("SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) v FROM pg_attribute WHERE attrelid='public.tb_compensacion_evento'::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='' AND attname<>'id'")).rows[0].v;
  return (await c.query(`INSERT INTO tb_compensacion_evento(${columns}) SELECT ${columns} FROM jsonb_populate_record(NULL::tb_compensacion_evento,$1::jsonb) RETURNING *`, [JSON.stringify({ ...event, ...patch })])).rows[0];
}

async function incidenceChecks({ c, q, value, deny, own, fact, admin, head, atc, actor, ok, today, token }) {
  await actor(admin);
  const atcCol = await value('SELECT id v FROM tb_compensacion_colaborador WHERE id_usuario=$1', [atc.id]);
  const headCol = await value('SELECT id v FROM tb_compensacion_colaborador WHERE id_usuario=$1', [head.id]);
  const catalog = await value('SELECT f_get_tb_compensacion_incidencia_catalogo($1,$2) v', [atcCol, today]);
  const pt = catalog.penalidades.find(p => p.codigo === 'ATC_ERROR_DATOS');
  const type = catalog.tipos.find(t => t.codigo === 'REPORTE_PENALIDAD');
  assert.ok(pt && type, 'Effective incident fixture configuration required');
  await actor(fact, true);
  const incident = await value(`SELECT f_post_tb_compensacion_incidencia($1,$2,$3,$4,'QA incidencia sustentada',NULL,
    'QA FACTURACION ROLLBACK','[{"tipo":"ENLACE","url":"https://example.test/qa-facturacion"}]'::jsonb,'[]'::jsonb,$5) v`,
    [type.id, pt.id, atcCol, today + 'T12:00:00-05:00', 'QA-INC-' + token]);
  assert.equal(incident.estado_evento, 'BORRADOR');
  await q("SELECT f_post_tb_compensacion_incidencia_enviar($1,'QA evidencia revisable')", [incident.id]);
  await deny("SELECT f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','QA')", [incident.id]);
  const ownList = await value('SELECT f_get_tb_compensacion_incidencia($1) v', [incident.id]);
  assert.equal(ownList.items.length, 1);
  assert.equal(Number(ownList.items[0].id_colaborador_beneficiario), Number(own.id_colaborador));
  await actor(admin);
  // Only simulate the recipient's descargo: ATC no longer has an Incidencias menu.
  await q(`INSERT INTO tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor)
    SELECT $1,coalesce(max(numero_paso),0)+1,'DESCARGO','OBSERVADO','QA descargo fixture',$2 FROM tb_compensacion_evento_revision WHERE id_evento=$1`, [incident.id, atc.id]);
  await actor(admin, true);
  const resolution = await value("SELECT f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','QA revision administrativa independiente') v", [incident.id]);
  assert.equal(Number(resolution.importe_bono_reportante), 0);
  await actor(admin);
  const row = (await q('SELECT * FROM tb_compensacion_evento WHERE id=$1', [incident.id])).rows[0];
  assert.equal(Number(row.criterios_validacion_snapshot.importe_bono_reportante), 0);
  assert.equal(Number(row.datos.rol_reportante_registro), 5);
  await q('SAVEPOINT reporter_role_history');
  await q('UPDATE tb_usuario SET id_rol=4 WHERE id=$1', [fact.id]);
  const historicalPeriod = await value("SELECT id v FROM tb_compensacion_periodo WHERE periodo=date_trunc('month',$1::date)::date", [today]);
  const historical = await value('SELECT f_private_compensacion_liquidacion_simular($1,$2) v', [historicalPeriod, own.id_colaborador]);
  assert.ok(!historical.detalles.some(line => line.clave_origen === 'INCIDENCIA_BONO:' + incident.id));
  await q('ROLLBACK TO SAVEPOINT reporter_role_history');
  await q('RELEASE SAVEPOINT reporter_role_history');
  const foreign = await cloneEvent(c, row, { id_colaborador_beneficiario: headCol, id_usuario_registra: head.id, clave_origen: 'QA-INC-FOREIGN-' + token });
  await actor(fact, true);
  assert.equal((await value('SELECT f_get_tb_compensacion_incidencia($1) v', [foreign.id])).items.length, 0);
  await actor(admin);
  const period = await value("SELECT id v FROM tb_compensacion_periodo WHERE periodo=date_trunc('month',$1::date)::date", [today]);
  const preview = await value('SELECT f_private_compensacion_liquidacion_simular($1,$2) v', [period, own.id_colaborador]);
  assert.ok(!preview.detalles.some(line => line.clave_origen === 'INCIDENCIA_BONO:' + incident.id));
  ok('incident-post-get-resolver-own-reporter-admin-review-no-automatic-bonus-and-no-foreign-record');
}

async function penaltyChecks({ q, value, own, fact, admin, actor, ok }) {
  await actor(admin);
  const assignment = (await q('SELECT * FROM tb_compensacion_asignacion WHERE id_colaborador=$1 ORDER BY fecha_inicio DESC,id DESC LIMIT 1', [own.id_colaborador])).rows[0];
  assert.ok(assignment);
  // Isolate chronology in a remote period; assignment and period changes are rolled back with fixtures.
  await q("UPDATE tb_compensacion_asignacion SET fecha_fin=NULL WHERE id=$1", [assignment.id]);
  await q("INSERT INTO tb_compensacion_periodo(periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre) VALUES('2040-02-01','QA FACTURACION ROLLBACK','2040-02-01','2040-02-29',$1) ON CONFLICT DO NOTHING", [admin.id]);
  const penalty = async (code, day) => (await q(`INSERT INTO tb_compensacion_evento(id_tipo_evento,id_colaborador_responsable,id_sucursal_responsable,id_penalidad_tipo,
    fecha_evento,periodo_imputacion,estado_evento,id_usuario_registra,datos,criterios_validacion_snapshot)
    SELECT t.id,$1,$2,p.id,('2040-02-'||$3||' 12:00:00-05')::timestamptz,'2040-02-01','PENDIENTE',$4,
      jsonb_build_object('penalidad_tipo_snapshot',to_jsonb(p)),jsonb_build_object('codigo_penalidad',p.codigo,'id_concepto_descuento',p.id_concepto_descuento)
    FROM tb_compensacion_penalidad_tipo p CROSS JOIN LATERAL (SELECT id FROM tb_compensacion_evento_tipo WHERE codigo='REPORTE_PENALIDAD' LIMIT 1)t
    WHERE p.codigo=$5 ORDER BY p.id DESC LIMIT 1 RETURNING id`, [own.id_colaborador, assignment.id_sucursal, day, fact.id, code])).rows[0];
  const amount = async event => Number(await value('SELECT f_private_compensacion_facturacion_descuento_incidente($1) v', [event.id]));
  const resolve = async event => {
    await q(`INSERT INTO tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor)
      SELECT $1,coalesce(max(numero_paso),0)+1,'DESCARGO','OBSERVADO','QA descargo fixture',$2 FROM tb_compensacion_evento_revision WHERE id_evento=$1`, [event.id, fact.id]);
    await actor(admin, true);
    const resolution = await value("SELECT f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','QA cronologia uniforme') v", [event.id]);
    await actor(admin);
    return Number(resolution.importe_descuento);
  };
  const first = await penalty('FAC_UNIFORME', '05'); assert.ok(first); assert.equal(await amount(first), 0);
  assert.equal(await resolve(first), 0);
  const second = await penalty('FAC_UNIFORME', '07'); assert.equal(await amount(second), 10);
  assert.equal(await resolve(second), 10);
  const sameDay = await penalty('FAC_UNIFORME', '07'); assert.equal(await amount(sameDay), 0);
  const discipline = await penalty('FAC_INDISCIPLINA', '08'); assert.equal(await amount(discipline), 15);
  const earlier = await penalty('FAC_UNIFORME', '03');
  await q("UPDATE tb_compensacion_evento SET estado_evento='APROBADO',importe_aprobado=0 WHERE id=$1", [earlier.id]);
  assert.equal(await amount(earlier), 0); assert.equal(await amount(first), 10);
  const period = await value("SELECT id v FROM tb_compensacion_periodo WHERE periodo='2040-02-01'");
  const preview = await value('SELECT f_private_compensacion_liquidacion_simular($1,$2) v', [period, own.id_colaborador]);
  assert.equal(Number(preview.detalles.find(line => line.clave_origen === 'INCIDENCIA_DESCUENTO:' + first.id).importe), 10);
  ok('helper69-first-loss-uniform10-discipline15-daily-uniqueness-chronology-and-simulator');
}

if (require.main === module) main().catch(() => { console.error('Preflight failed: check required source files, arguments and development configuration.'); process.exitCode = 1; });
module.exports = { plan, definitions, sourceHashes, readSources };
