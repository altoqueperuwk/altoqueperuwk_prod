/*
 * Desarrollo exclusivamente. Por defecto instala SQL98 dentro de BEGIN/ROLLBACK.
 * Main puede ejecutar --apply: primero repite TODAS las pruebas, verifica rollback,
 * fija SHA256 y recién entonces instala solo SQL98, notifica y verifica funciones.
 * No instala SQL31/32 ni paquetes. Los contadores de secuencia pueden avanzar en PG.
 */
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const crypto = require('node:crypto');
const { connection, root, artifactDir, hash } = require('../../refactorizacion_compensaciones/scripts/db-development.cjs');

const DEVELOPMENT_REF = 'ouehhtlrcvcixurgonrb';
const SQL_PATH = path.join(root, 'backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql');
const PG_MODULE = path.join(os.tmpdir(), 'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const COMMENT = 'Prueba QA98 independiente con motivo documentado';
const PAYMENT = 'select public.f_post_tb_compensacion_pago($1,$2,$3,$4::timestamptz,$5,$6,$7,$8) v';
const REVERSAL = 'select public.f_post_tb_compensacion_pago_reversar($1,$2,$3,$4::timestamptz) v';
const REVIEW = 'select public.f_post_compensacion_sueldo_revision($1,$2,$3,$4) v';
const ADJUSTMENT = 'select public.f_post_tb_compensacion_ajuste($1,$2,$3,$4,$5,$6,$7,$8::jsonb) v';
const LEGACY = [
  ['f_patch_tb_compensacion_liquidacion_aprobar', 'bigint,text'],
  ['f_patch_tb_compensacion_liquidacion_observar', 'bigint,text'],
  ['f_patch_tb_compensacion_liquidacion_rechazar', 'bigint,text'],
  ['f_patch_tb_compensacion_liquidacion_reabrir_revision', 'bigint,text'],
  ['f_post_tb_compensacion_cierre', 'bigint,boolean'],
];

function options(argv) {
  const result = { apply: false, expectedHash: null, help: false };
  for (const arg of argv) {
    if (arg === '--apply') result.apply = true;
    else if (arg === '--help') result.help = true;
    else if (/^--expect-sql-hash=[a-f0-9]{64}$/.test(arg)) result.expectedHash = arg.split('=')[1];
    else throw new Error('Argumento no admitido: ' + arg);
  }
  return result;
}
function guard(client) {
  const { host, user } = client.connectionParameters;
  assert.ok(host === `db.${DEVELOPMENT_REF}.supabase.co`
    || (String(host).endsWith('.pooler.supabase.com') && user === `postgres.${DEVELOPMENT_REF}`),
  'Guard fijo: destino distinto del proyecto development autorizado');
}

async function main(argv = process.argv.slice(2)) {
  const opts = options(argv);
  if (opts.help) {
    console.log('node backend/backend_pruebas/administracion-bloque-5-integration.cjs [--apply] [--expect-sql-hash=<sha256>]\nSin --apply: todas las fixtures y SQL98 terminan en ROLLBACK. --apply reservado a main tras pass.');
    return;
  }
  const sql = fs.readFileSync(SQL_PATH, 'utf8');
  const sqlHash = hash(sql);
  if (opts.expectedHash) assert.equal(sqlHash, opts.expectedHash, 'SQL98 no coincide con el hash aprobado');
  const names = [...new Set([...sql.matchAll(/CREATE\s+OR\s+REPLACE\s+FUNCTION\s+public\.(\w+)/gi)].map(m => m[1]))].sort();
  assert.ok(names.length > 0, 'SQL98 debe definir funciones');
  const client = connection(PG_MODULE);
  guard(client); // Antes de conectar y nuevamente antes de cada BEGIN.
  const dir = artifactDir('administracion-bloque-5-sql98');
  const evidence = { schemaVersion: 1, development: true, projectRef: DEVELOPMENT_REF, sqlHash,
    runnerHash: hash(fs.readFileSync(__filename, 'utf8')), startedAt: new Date().toISOString(),
    applyRequested: opts.apply, applied: false, fixturesRolledBack: false, permissionsChanged: null,
    sequencesMayAdvance: true, tests: [], deniedCalls: [], functionNames: names };
  let connected = false, open = false, baseline, testedFunctions, currentCase = 'setup';
  const rows = async (q, params = []) => (await client.query(q, params)).rows;
  const val = async (q, params = []) => (await rows(q, params))[0]?.v;
  const claim = async user => client.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",
    [user.auth_user_id, JSON.stringify({ sub: user.auth_user_id, role: 'authenticated' })]);
  const rpc = async (q, params = []) => {
    await client.query('set local role authenticated');
    try { return await val(q, params); }
    finally { await client.query('reset role').catch(() => {}); }
  };
  const denied = async (q, params = [], pattern, expectedCode) => {
    await client.query('savepoint expected_denial');
    let error;
    try { await rpc(q, params); } catch (cause) { error = cause; }
    finally { await client.query('rollback to savepoint expected_denial'); await client.query('release savepoint expected_denial'); }
    assert.ok(error, 'Debe denegar: ' + q);
    assert.ok(['P0001', '42501', '22023', '22P02'].includes(error.code), `Denegación inválida (${error.code}): ${error.message}`);
    if (expectedCode) assert.equal(error.code, expectedCode);
    if (pattern) assert.match(error.message, pattern);
    evidence.deniedCalls.push({ test: currentCase, rpc: q.match(/public\.(\w+)/)?.[1], code: error.code, message: error.message });
  };
  const rollback = async () => {
    if (open) { await client.query('rollback'); open = false; }
  };
  const begin = async () => {
    guard(client);
    await client.query('begin'); open = true;
    await client.query("set local lock_timeout='12s'; set local statement_timeout='60s'");
    // El orden debe preceder a TODO DDL, también en --apply.
    await client.query('select id from public.tb_compensacion_periodo order by id for update');
  };
  const catalog = async () => {
    const functions = await rows(`select p.proname name, pg_get_function_identity_arguments(p.oid) signature,
      pg_get_functiondef(p.oid) definition, p.proacl::text acl from pg_proc p
      where p.pronamespace='public'::regnamespace and p.proname=any($1::text[])
      order by p.proname,pg_get_function_identity_arguments(p.oid)`, [names]);
    return { count: functions.length, names: [...new Set(functions.map(f => f.name))],
      hash: hash(JSON.stringify(functions)), functions: functions.map(({ definition, ...f }) => ({ ...f, hash: hash(definition) })) };
  };
  const fingerprint = async () => {
    const tables = await rows(`select c.relname name from pg_class c join pg_namespace n on n.oid=c.relnamespace
      where n.nspname='public' and c.relkind='r' and
      (c.relname like 'tb_compensacion_%' or c.relname in('tb_usuario','tb_permiso_usuario','tb_permiso_menu'))
      and c.relname not like 'tb_compensacion_seguimiento_%' order by c.relname`);
    const result = {};
    for (const { name } of tables) {
      assert.match(name, /^tb_[a-z0-9_]+$/);
      result[name] = await val(`select md5(coalesce(string_agg(j,'|' order by j),'')) v from (select to_jsonb(t)::text j from public."${name}" t) x`);
    }
    result.functions = (await catalog()).hash;
    return result;
  };
  const clone = async (table, seed, patch) => {
    assert.match(table, /^tb_[a-z0-9_]+$/);
    assert.ok(seed, 'Falta seed de ' + table);
    const columns = await val(`select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute
      where attrelid=$1::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'`, ['public.' + table]);
    return (await rows(`insert into public.${table}(${columns}) select ${columns}
      from jsonb_populate_record(null::public.${table},$1::jsonb) returning *`, [JSON.stringify({ ...seed, ...patch })]))[0];
  };
  const scenario = async (name, run) => {
    currentCase = name;
    const start = Date.now();
    await client.query('savepoint test_case');
    try { await run(); evidence.tests.push({ name, passed: true, durationMs: Date.now() - start }); console.log('PASS ' + name); }
    catch (error) { evidence.tests.push({ name, passed: false, durationMs: Date.now() - start, code: error.code ?? 'ASSERT', message: error.message }); throw error; }
    finally { await client.query('rollback to savepoint test_case'); await client.query('release savepoint test_case'); }
  };
  try {
    await client.connect(); connected = true;
    baseline = await fingerprint(); evidence.before = baseline;
    await begin();
    await client.query(sql);
    const firstInstall = await catalog();
    await client.query(sql); // CREATE OR REPLACE y GRANT/REVOKE repetibles.
    testedFunctions = await catalog();
    assert.deepEqual(testedFunctions, firstInstall, 'SQL98 no es repetible');
    assert.deepEqual(testedFunctions.names, names);
    evidence.testedFunctions = testedFunctions;

    // Fixtures y matriz se definen abajo; no se aplica ningún fixture fuera de esta transacción.
    await runMatrix({ client, rows, val, claim, rpc, denied, clone, scenario, evidence });

    await rollback();
    const after = await fingerprint(); evidence.afterRollback = after;
    evidence.permissionsChanged = after.tb_permiso_usuario !== baseline.tb_permiso_usuario;
    assert.deepEqual(after, baseline, 'Rollback no restauró tablas/funciones/permisos, o hubo cambios externos concurrentes');
    evidence.fixturesRolledBack = true;
    assert.equal(Number(await val('select count(*) v from public.tb_usuario where username=$1', [evidence.fixtureToken])), 0, 'Fixture de usuario persistida');
    evidence.backgroundTablesExcluded = 'tb_compensacion_seguimiento_*: job automático concurrente; no son fixtures de estas pruebas';
    assert.equal(hash(fs.readFileSync(SQL_PATH, 'utf8')), sqlHash, 'SQL98 cambió durante la prueba: repetir antes de instalar');
    if (opts.apply) {
      await begin();
      assert.equal(hash(fs.readFileSync(SQL_PATH, 'utf8')), sqlHash);
      await client.query(sql);
      assert.deepEqual(await catalog(), testedFunctions, 'Las funciones a instalar difieren de las probadas');
      await client.query("NOTIFY pgrst, 'reload schema'");
      await client.query('commit'); open = false; evidence.applied = true;
      evidence.installedFunctions = await catalog();
      assert.deepEqual(evidence.installedFunctions, testedFunctions, 'Hash/firmas instaladas difieren de lo probado');
      evidence.schemaReloadNotified = true;
    }
    evidence.passed = true;
  } catch (error) {
    evidence.passed = false;
    evidence.failure = { stage: currentCase, code: error.code ?? 'ASSERT', message: error.message };
    try {
      await rollback();
      if (baseline && !evidence.applied) {
        const after = await fingerprint(); evidence.afterRollback = after;
        evidence.fixturesRolledBack = JSON.stringify(after) === JSON.stringify(baseline);
        evidence.permissionsChanged = after.tb_permiso_usuario !== baseline.tb_permiso_usuario;
      }
    } catch (cleanup) { evidence.rollbackError = cleanup.message; }
    throw error;
  } finally {
    try { await rollback(); } finally {
      evidence.finishedAt = new Date().toISOString();
      const serialized = JSON.stringify(evidence, null, 2) + '\n';
      fs.writeFileSync(path.join(dir, 'resultado.json'), serialized);
      fs.writeFileSync(path.join(dir, 'resultado.sha256'), hash(serialized) + '  resultado.json\n');
      console.log(JSON.stringify({ passed: evidence.tests.filter(t => t.passed).length, success: evidence.passed,
        applied: evidence.applied, fixturesRolledBack: evidence.fixturesRolledBack, sqlHash,
        functionCount: (evidence.installedFunctions ?? testedFunctions)?.count, functionHash: (evidence.installedFunctions ?? testedFunctions)?.hash, dir }));
      if (connected) await client.end();
    }
  }
}

async function runMatrix(ctx) {
  const { client, rows, val, claim, rpc, denied, clone, scenario } = ctx;
  // Matriz ampliada incrementalmente mientras SQL98 termina su revisión.
  const users = await rows(`select u.*, c.id colaborador from public.tb_usuario u
    left join public.tb_compensacion_colaborador c on c.id_usuario=u.id
    where u.auth_user_id is not null and u.id_estado=1 order by u.id`);
  const admin = users.find(u => Number(u.id_rol) === 1 && !u.flag_super_admin && u.colaborador);
  const calculator = users.find(u => Number(u.id_rol) === 1 && u.id !== admin?.id);
  assert.ok(admin && calculator, 'Se requieren dos Admin autenticados, uno sin flag y con ficha propia');
  const active = await val("select id v from public.tb_estado where upper(nombre)='ACTIVO' order by id limit 1");
  const inactive = await val("select id v from public.tb_estado where upper(nombre)<>'ACTIVO' order by id limit 1");
  const token = 'QA98-' + crypto.randomUUID().slice(0, 12);
  ctx.evidence.fixtureToken = token;
  const colSeed = (await rows('select * from public.tb_compensacion_colaborador order by id limit 1'))[0];
  const assignmentSeed = (await rows('select * from public.tb_compensacion_asignacion order by id limit 1'))[0];
  const planSeed = (await rows('select * from public.tb_compensacion_plan order by id limit 1'))[0];
  const targetUser = await clone('tb_usuario', users.find(u => Number(u.id_rol) === 2),
    { username: token, email: token + '@example.invalid', auth_user_id: null, flag_super_admin: false, id_estado: active });
  const target = await clone('tb_compensacion_colaborador', colSeed, { id_usuario: targetUser.id,
    numero_documento: token, codigo_huellero: token, nombre_completo: token, fecha_ingreso: '2040-01-01', fecha_cese: null, id_estado: active });
  const plan = await clone('tb_compensacion_plan', planSeed, { codigo: token, nombre: token, id_estado: active });
  const published = (await rows(`insert into public.tb_compensacion_plan_version
    (id_plan,numero_version,nombre,fecha_inicio,estado_version,fecha_publicacion,id_usuario_publica)
    values($1,1,$2,'2040-01-01','PUBLICADA',now(),$3) returning *`, [plan.id, token, calculator.id]))[0];
  const concept = (await rows("select * from public.tb_compensacion_concepto where codigo='SUELDO_BASE'"))[0];
  assert.ok(concept);
  const virtualCargo = await val("select id v from public.tb_compensacion_cargo where codigo='ASISTENTE_VIRTUAL_PAGOS'");
  assert.ok(virtualCargo, 'Falta cargo virtual para fixture sin marcación');
  const rule = (await rows(`insert into public.tb_compensacion_regla
    (id_plan_version,id_concepto,id_cargo,tipo_calculo,monto,configuracion,id_estado,id_usuario)
    values($1,$2,$3,'FIJO',100,'{"metodo_prorrateo":"DIAS_CALENDARIO"}',$4,$5) returning *`,
    [published.id, concept.id, virtualCargo, active, calculator.id]))[0];
  await clone('tb_compensacion_asignacion', assignmentSeed, { id_colaborador: target.id, id_cargo: virtualCargo,
    id_plan: plan.id, fecha_inicio: '2040-01-01', fecha_fin: null, id_estado: active });
  for (const actor of [admin, calculator]) for (const route of ['/compensaciones/liquidaciones', '/compensaciones/cierres']) {
    const menu = await val('select id v from public.tb_permiso_menu where ruta=$1 and id_estado=$2 order by id limit 1', [route, active]);
    assert.ok(menu, 'Falta menú ' + route);
    await client.query('update public.tb_permiso_usuario set id_estado=$3 where id_usuario=$1 and id_permiso_menu=$2', [actor.id, menu, active]);
    if (!await val('select exists(select 1 from public.tb_permiso_usuario where id_usuario=$1 and id_permiso_menu=$2) v', [actor.id, menu])) {
      const seed = (await rows('select * from public.tb_permiso_usuario order by id limit 1'))[0];
      await clone('tb_permiso_usuario', seed, { id_usuario: actor.id, id_permiso_menu: menu, id_estado: active });
    }
  }
  let month = 0;
  const period = async () => {
    const date = new Date(Date.UTC(2040, month++, 1)).toISOString().slice(0, 10);
    assert.equal(Number(await val('select count(*) v from public.tb_compensacion_periodo where periodo=$1', [date])), 0, 'Mes QA ocupado');
    return (await rows(`insert into public.tb_compensacion_periodo(periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre,estado_periodo)
      values($1,$2,$1,($1::date+interval '1 month - 1 day')::date,$3,'ABIERTO') returning *`, [date, token, calculator.id]))[0];
  };
  const manual = async (p, collaborator = target.id, patch = {}) => {
    const record = { id_periodo: p.id, id_colaborador: collaborator, numero_calculo: 1, estado_liquidacion: 'APROBADA',
      colaborador_snapshot: { id: collaborator, nombre_completo: token }, total_sueldo: 100, total_bonos: 20,
      total_comisiones: 30, total_descuentos: 10, total_pagar: 140, total_pagado: 0,
      fecha_calculo: '2039-01-01T12:00:00Z', fecha_aprobacion: '2039-01-02T12:00:00Z', id_usuario_calcula: calculator.id, ...patch };
    return (await rows(`insert into public.tb_compensacion_liquidacion
      (id_periodo,id_colaborador,numero_calculo,estado_liquidacion,colaborador_snapshot,total_sueldo,total_bonos,total_comisiones,total_descuentos,total_pagar,total_pagado,fecha_calculo,fecha_aprobacion,id_usuario_calcula)
      select id_periodo,id_colaborador,numero_calculo,estado_liquidacion,colaborador_snapshot,total_sueldo,total_bonos,total_comisiones,total_descuentos,total_pagar,total_pagado,fecha_calculo,fecha_aprobacion,id_usuario_calcula
      from jsonb_populate_record(null::public.tb_compensacion_liquidacion,$1::jsonb) returning *`, [JSON.stringify(record)]))[0];
  };
  const calculate = async p => {
    await claim(calculator);
    const simulation = await val('select public.f_private_compensacion_liquidacion_simular($1,$2) v', [p.id, target.id]);
    assert.equal(simulation.puede_calcular, true, 'Fixture de cálculo bloqueada: ' + JSON.stringify(simulation.bloqueos));
    const result = await rpc('select public.f_post_tb_compensacion_liquidacion_calcular($1,$2,$3) v', [p.id, target.id, COMMENT]);
    assert.ok(result.id);
    await claim(admin);
    return result.id;
  };
  const dto = id => rpc('select public.f_get_compensacion_sueldo_revision($1) v', [id]);
  const review = async (id, action, comment = COMMENT) => rpc(REVIEW, [id, (await dto(id)).version, action, comment]);
  const payArgs = (id, component, amount, suffix, patch = {}) => {
    const args = [id, component, amount, '2026-01-01T12:00:00Z', token + '-' + suffix, 'TRANSFERENCIA', null, COMMENT];
    for (const [i, value] of Object.entries(patch)) args[Number(i)] = value;
    return args;
  };
  const balance = async id => {
    const l = (await rows('select * from public.tb_compensacion_liquidacion where id=$1', [id]))[0];
    const paid = Number(await val("select coalesce(sum(case tipo_movimiento when 'PAGO' then monto else -monto end),0) v from public.tb_compensacion_pago where id_liquidacion=$1", [id]));
    const summary = await val('select public.f_private_compensacion_pago_resumen($1) v', [id]);
    assert.equal(Number(l.total_pagado), paid);
    assert.equal(Number(summary.pagado_acumulado), paid);
    assert.equal(Number(summary.saldo_total), Number(l.total_pagar) - paid);
    assert.equal(Number(summary.objetivo_sueldo), Math.max(Number(l.total_sueldo) - Number(l.total_descuentos), 0));
    assert.equal(Number(summary.objetivo_comisiones), Number(l.total_pagar) - Number(summary.objetivo_sueldo));
    return summary;
  };
  await claim(admin);

  await scenario('Contrato/ACL: legacy privados, wrappers públicos y fecha implícita NULL', async () => {
    for (const [name, signature] of LEGACY) {
      const signatureName = `public.${name}(${signature})`;
      assert.equal(await val("select has_function_privilege('authenticated',$1,'EXECUTE') v", [signatureName]), false, signatureName);
      const args = name.includes('cierre') ? [-1, true] : [-1, COMMENT];
      await denied(`select public.${name}($1,$2) v`, args, /permission denied/i, '42501');
    }
    for (const name of ['f_get_compensacion_sueldo_revision', 'f_post_compensacion_sueldo_revision', 'f_post_compensacion_cierre_versionado', 'f_get_compensacion_cierre_periodos']) {
      const acl = await rows("select has_function_privilege('authenticated',oid,'EXECUTE') allowed,has_function_privilege('anon',oid,'EXECUTE') anonymous from pg_proc where pronamespace='public'::regnamespace and proname=$1", [name]);
      assert.equal(acl.length, 1, name); assert.equal(acl[0].allowed, true); assert.equal(acl[0].anonymous, false);
    }
    const defaults = await val("select pg_get_function_arguments(oid) v from pg_proc where pronamespace='public'::regnamespace and proname='f_post_tb_compensacion_pago_reversar'");
    assert.match(defaults, /p_fecha_reversa[^,]*DEFAULT NULL/i, 'now() por defecto impide reintentos entre transacciones');
    await denied('select public.f_private_compensacion_sueldo_version($1) v', [-1], /permission denied/i, '42501');
  });

  await scenario('Review: fuente vigente, versión estable y aprobación positiva independiente', async () => {
    const p = await period(), id = await calculate(p), current = await dto(id);
    assert.equal(current.fuente_vigente, true); assert.equal(current.puede_aprobar, true);
    assert.equal((await dto(id)).version, current.version);
    assert.equal(typeof current.version, 'string'); assert.ok(current.version.length);
    const result = await rpc(REVIEW, [id, current.version, 'APROBAR', COMMENT]);
    assert.equal(result.estado_liquidacion, 'APROBADA');
    assert.equal(Number(await val("select count(*) v from public.tb_compensacion_aprobacion where id_liquidacion=$1 and etapa='REVISION_LIQUIDACION'", [id])), 1);
    await denied(REVIEW, [id, current.version, 'APROBAR', COMMENT], /cambio/i);
    assert.equal(Number(await val("select count(*) v from public.tb_compensacion_aprobacion where id_liquidacion=$1 and etapa='REVISION_LIQUIDACION'", [id])), 1);
  });

  await scenario('Review: cambios concurrentes de ficha y fuente invalidan la decisión', async () => {
    const p = await period(), id = await calculate(p), old = await dto(id);
    await client.query('update public.tb_compensacion_liquidacion set observacion=$2 where id=$1', [id, token]);
    await denied(REVIEW, [id, old.version, 'APROBAR', COMMENT], /cambio/i);
    const fresh = await dto(id); assert.notEqual(fresh.version, old.version);
    await client.query('update public.tb_compensacion_regla set monto=monto+1 where id=$1', [rule.id]);
    const staleSource = await dto(id); assert.equal(staleSource.fuente_vigente, false); assert.equal(staleSource.puede_aprobar, false);
    await denied(REVIEW, [id, staleSource.version, 'APROBAR', COMMENT], /fuente|bloqueo|accion/i);
    await review(id, 'OBSERVAR');
    assert.equal((await dto(id)).estado, 'OBSERVADA');
  });

  await scenario('Review: calculador no decide; motivo mínimo y rechazo versionado', async () => {
    const p = await period(), id = await calculate(p);
    await claim(calculator); const ownCalculation = await dto(id);
    assert.equal(ownCalculation.puede_aprobar, false); assert.equal(ownCalculation.puede_observar, false);
    await denied(REVIEW, [id, ownCalculation.version, 'OBSERVAR', COMMENT], /independiente|accion/i);
    await claim(admin); const current = await dto(id);
    await denied(REVIEW, [id, current.version, 'RECHAZAR', 'corto'], /diez|motivo/i);
    await review(id, 'RECHAZAR'); assert.equal((await dto(id)).estado, 'ANULADA');
  });

  await scenario('Review/pago: ficha propia bloqueada incluso con flag_super_admin', async () => {
    const p = await period(), l = await manual(p, admin.colaborador, { estado_liquidacion: 'CALCULADA' });
    const current = await dto(l.id);
    for (const capability of ['puede_aprobar','puede_observar','puede_rechazar','puede_reabrir','puede_pagar']) assert.equal(current[capability], false);
    await denied(REVIEW, [l.id, current.version, 'OBSERVAR', COMMENT], /independiente|accion/i);
    await client.query("update public.tb_compensacion_liquidacion set estado_liquidacion='APROBADA' where id=$1", [l.id]);
    await denied(PAYMENT, payArgs(l.id, 'TOTAL', 1, 'propio'), /propia|propio|beneficiario/i);
    await client.query('update public.tb_usuario set flag_super_admin=true where id=$1', [admin.id]);
    await denied(PAYMENT, payArgs(l.id, 'TOTAL', 1, 'propio-flag'), /propia|propio|beneficiario/i);
  });

  await scenario('Review: reabrir sin pagos conserva trazabilidad y con movimientos se deniega', async () => {
    const p = await period(), id = await calculate(p); await review(id, 'APROBAR');
    const approved = await dto(id); assert.equal(approved.puede_reabrir, true);
    await rpc(REVIEW, [id, approved.version, 'REABRIR', COMMENT]);
    assert.equal((await dto(id)).estado, 'OBSERVADA');
    assert.equal(Number(await val("select count(*) v from public.tb_compensacion_aprobacion where id_liquidacion=$1 and etapa='REAPERTURA_REVISION'", [id])), 1);
    const p2 = await period(), paid = await manual(p2); await rpc(PAYMENT, payArgs(paid.id, 'TOTAL', 1, 'reabrir-pago'));
    const paidDto = await dto(paid.id); assert.equal(paidDto.puede_reabrir, false);
    await denied(REVIEW, [paid.id, paidDto.version, 'REABRIR', COMMENT], /accion|pago/i);
  });

  await scenario('Permiso exacto Sueldos y denegación de roles no administrativos', async () => {
    const p = await period(), l = await manual(p), current = await dto(l.id);
    await client.query("update public.tb_permiso_usuario set id_estado=$2 where id_usuario=$1 and id_permiso_menu in(select id from public.tb_permiso_menu where ruta='/compensaciones/liquidaciones')", [admin.id, inactive]);
    await denied('select public.f_get_compensacion_sueldo_revision($1) v', [l.id], /acceso|permiso/i);
    await denied(REVIEW, [l.id, current.version, 'OBSERVAR', COMMENT], /acceso|permiso/i);
    await denied(PAYMENT, payArgs(l.id, 'TOTAL', 1, 'exactperm'), /acceso|permiso/i);
    for (const role of [2,3,4,5,6]) {
      const actor = users.find(u => Number(u.id_rol) === role); assert.ok(actor, 'Falta fixture autenticada rol ' + role);
      await claim(actor);
      await denied(REVIEW, [l.id, current.version, 'OBSERVAR', COMMENT]);
      await denied(PAYMENT, payArgs(l.id, 'TOTAL', 1, 'rol-' + role));
    }
    await claim(admin);
  });

  await scenario('Pagos: componentes, idempotencia, payload exacto, sobrepago y balance', async () => {
    const p = await period(), l = await manual(p), start = await balance(l.id);
    const args = payArgs(l.id, 'SUELDO', Number(start.objetivo_sueldo), 'sueldo');
    const payment = await rpc(PAYMENT, args), retry = await rpc(PAYMENT, args);
    assert.equal(retry.id_pago, payment.id_pago); assert.equal(retry.reutilizado, true);
    for (const patch of [{2: args[2]-1}, {3:'2026-01-02T12:00:00Z'}, {5:'EFECTIVO'}, {7:COMMENT+' modificado'}, {1:'TOTAL'}]) {
      const different = [...args]; for (const [key, value] of Object.entries(patch)) different[Number(key)] = value;
      await denied(PAYMENT, different, /payload|referencia/i);
    }
    await denied(PAYMENT, payArgs(l.id, 'TOTAL', 1, 'mezcla-total'), /componentes/i);
    await denied(PAYMENT, payArgs(l.id, 'COMISIONES', Number(start.objetivo_comisiones)+0.01, 'overpay'), /saldo|excede/i);
    const commissions = await rpc(PAYMENT, payArgs(l.id, 'COMISIONES', Number(start.objetivo_comisiones), 'comisiones'));
    const end = await balance(l.id); assert.equal(Number(end.saldo_total), 0);
    assert.equal(await val('select estado_liquidacion v from public.tb_compensacion_liquidacion where id=$1', [l.id]), 'PAGADA');
    assert.equal(Number(await val("select count(*) v from public.tb_compensacion_pago where id_liquidacion=$1 and tipo_movimiento='PAGO'", [l.id])), 2);
    assert.ok(commissions.id_pago);
  });

  await scenario('Pagos TOTAL: retry tras pago completo, no mezclar y exactitud monetaria', async () => {
    const p = await period(), l = await manual(p), start = await balance(l.id);
    await denied(PAYMENT, payArgs(l.id, 'TOTAL', Number(start.saldo_total)+0.01, 'total-over'), /saldo|excede/i);
    await denied(PAYMENT, payArgs(l.id, 'TOTAL', 1.001, 'decimales'), /exacto/i);
    const optional = payArgs(l.id, 'TOTAL', 1, 'optional-observation', {7:null});
    const optionalPaid = await rpc(PAYMENT, optional); assert.equal((await rpc(PAYMENT, optional)).id_pago, optionalPaid.id_pago);
    const partial = payArgs(l.id, 'TOTAL', 1, 'total-partial'); await rpc(PAYMENT, partial);
    await denied(PAYMENT, payArgs(l.id, 'SUELDO', 1, 'mezcla-componentes'), /total/i);
    const args = payArgs(l.id, 'TOTAL', Number(start.saldo_total)-2, 'total-final');
    const paid = await rpc(PAYMENT, args); assert.equal((await rpc(PAYMENT, args)).id_pago, paid.id_pago);
    assert.equal(Number((await balance(l.id)).saldo_total), 0);
  });

  await scenario('Reversa: default NULL, retry implícito y fecha explícita diferente rechazada', async () => {
    const p = await period(), l = await manual(p), start = await balance(l.id);
    const payment = await rpc(PAYMENT, payArgs(l.id, 'TOTAL', Number(start.saldo_total), 'rev-pago'));
    // NULL es la solicitud implícita estable, aun cuando now() cambia entre TX.
    const args = [payment.id_pago, token+'-reversa-implicit', COMMENT, null];
    const reversed = await rpc(REVERSAL, args), retry = await rpc(REVERSAL, args);
    assert.equal(retry.id_reversa, reversed.id_reversa);
    await denied(REVERSAL, [payment.id_pago, args[1], COMMENT, '2026-01-03T12:00:00Z'], /payload|referencia/i);
    await denied(REVERSAL, [payment.id_pago, token+'-otra-reversa', COMMENT, null], /reversado|reversa/i);
    assert.equal(Number(await val("select count(*) v from public.tb_compensacion_pago where id_pago_origen=$1 and tipo_movimiento='REVERSA'", [payment.id_pago])), 1);
    assert.equal(Number((await balance(l.id)).saldo_total), Number(start.saldo_total));
    assert.equal(await val('select estado_liquidacion v from public.tb_compensacion_liquidacion where id=$1', [l.id]), 'APROBADA');
  });

  await scenario('Reversa: motivo y cronología; referencias de pago no se reciclan', async () => {
    const p = await period(), l = await manual(p), args = payArgs(l.id,'TOTAL',10,'explicit-pay');
    const payment = await rpc(PAYMENT,args);
    await denied(REVERSAL,[payment.id_pago,token+'-short','corto',null],/diez|motivo/i);
    await denied(REVERSAL,[payment.id_pago,token+'-before',COMMENT,'2025-12-31T12:00:00Z'],/anterior/i);
    const explicit=[payment.id_pago,token+'-explicit',COMMENT,'2026-01-03T12:00:00Z'];
    const reversed=await rpc(REVERSAL,explicit); assert.equal((await rpc(REVERSAL,explicit)).id_reversa,reversed.id_reversa);
    await denied(REVERSAL,[payment.id_pago,explicit[1],COMMENT,'2026-01-04T12:00:00Z'],/payload|referencia/i);
    assert.equal((await rpc(PAYMENT,args)).id_pago,payment.id_pago);
    assert.equal(Number((await balance(l.id)).pagado_acumulado),0);
  });

  const prepareClosure = async (p) => {
    await client.query("update public.tb_compensacion_asignacion set fecha_fin=$1::date-1 where id_colaborador<>$2 and fecha_inicio<$1::date and (fecha_fin is null or fecha_fin>=$1::date)", [p.fecha_inicio, target.id]);
    await client.query("update public.tb_compensacion_periodo set estado_periodo='EN_REVISION' where id=$1", [p.id]);
  };
  const validation = (p, paid) => rpc('select public.f_get_tb_compensacion_cierre_prevalidar($1,$2) v', [p.id, paid]);
  const close = (p, version, paid) => rpc('select public.f_post_compensacion_cierre_versionado($1,$2,$3) v', [p.id, version, paid]);

  await scenario('Cierres: permiso propio sin Sueldos y catálogo mínimo', async () => {
    await client.query("update public.tb_permiso_usuario set id_estado=$2 where id_usuario=$1 and id_permiso_menu in(select id from public.tb_permiso_menu where ruta='/compensaciones/liquidaciones')", [admin.id, inactive]);
    const catalog = await rpc('select coalesce(jsonb_agg(x),\'[]\'::jsonb) v from public.f_get_compensacion_cierre_periodos() x');
    assert.ok(Array.isArray(catalog));
    for (const p of catalog) { assert.ok(p.id); assert.equal(p.total_pagar, undefined); assert.equal(p.total_pagado, undefined); }
    await client.query("update public.tb_permiso_usuario set id_estado=$2 where id_usuario=$1 and id_permiso_menu in(select id from public.tb_permiso_menu where ruta='/compensaciones/cierres')", [admin.id, inactive]);
    await denied('select coalesce(jsonb_agg(x),\'[]\'::jsonb) v from public.f_get_compensacion_cierre_periodos() x', [], /acceso|permiso/i);
  });

  await scenario('Cierre: saldos bloquean total; versión, política e integridad', async () => {
    const p = await period(), l = await manual(p); await prepareClosure(p);
    const full = await validation(p, true), credit = await validation(p, false);
    assert.equal(full.puede_cerrar, false); assert.equal(credit.puede_cerrar, true, JSON.stringify(credit.bloqueos));
    assert.notEqual(full.version, credit.version);
    await denied('select public.f_post_compensacion_cierre_versionado($1,$2,$3) v', [p.id, full.version, false], /cambio/i);
    const paid = await rpc(PAYMENT, payArgs(l.id,'TOTAL',1,'closure-partial'));
    await denied('select public.f_post_compensacion_cierre_versionado($1,$2,$3) v', [p.id, credit.version, false], /cambio/i);
    const fresh = await validation(p, false), closed = await close(p, fresh.version, false);
    assert.ok(closed.id_cierre);
    assert.equal((await rpc('select public.f_get_tb_compensacion_cierre_validar_integridad($1) v', [closed.id_cierre])).integro, true);
    await denied('select public.f_post_compensacion_cierre_versionado($1,$2,$3) v', [p.id, fresh.version, false], /cambio/i);
    assert.equal(Number(await val("select count(*) v from public.tb_compensacion_cierre where id_periodo=$1 and estado_cierre='VIGENTE'",[p.id])),1);
    await denied(REVERSAL,[paid.id_pago,token+'-frozen-reverse',COMMENT,null],/reabrir|cierre|congelad/i);
    await rpc(PAYMENT,payArgs(l.id,'TOTAL',1,'after-closure'));
    assert.equal((await rpc('select public.f_get_tb_compensacion_cierre_validar_integridad($1) v',[closed.id_cierre])).integro,true,'Pago posterior no altera snapshot');
    await client.query("update public.tb_compensacion_cierre set snapshot_resumen=snapshot_resumen||'{\"QA98\":true}'::jsonb where id=$1",[closed.id_cierre]);
    assert.equal((await rpc('select public.f_get_tb_compensacion_cierre_validar_integridad($1) v',[closed.id_cierre])).integro,false);
  });

  await scenario('Cierre: pago completo, reapertura motivada e historial conservado', async () => {
    const p = await period(), l = await manual(p); await prepareClosure(p);
    await rpc(PAYMENT,payArgs(l.id,'TOTAL',140,'close-paid'));
    const ready=await validation(p,true); assert.equal(ready.puede_cerrar,true,JSON.stringify(ready.bloqueos));
    const closed=await close(p,ready.version,true);
    await denied('select public.f_post_tb_compensacion_cierre_reabrir($1,$2) v',[p.id,'corto'],/diez/i);
    await rpc('select public.f_post_tb_compensacion_cierre_reabrir($1,$2) v',[p.id,COMMENT]);
    assert.equal(await val('select estado_periodo v from public.tb_compensacion_periodo where id=$1',[p.id]),'REABIERTO');
    assert.equal(await val('select estado_cierre v from public.tb_compensacion_cierre where id=$1',[closed.id_cierre]),'REVERTIDO');
    assert.equal(Number(await val('select count(*) v from public.tb_compensacion_pago where id_liquidacion=$1',[l.id])),1);
    assert.equal((await rpc('select public.f_get_tb_compensacion_cierre_validar_integridad($1) v',[closed.id_cierre])).integro,true);
  });

  await scenario('Ajustes: solicitud idempotente, contenido, independencia y cálculo posterior', async () => {
    const p=await period(), key=crypto.randomUUID();
    const args=[p.id,target.id,concept.id,'INGRESO',5,COMMENT,null,JSON.stringify([{tipo:'SOLICITUD_AJUSTE',clave:key}])];
    const created=await rpc(ADJUSTMENT,args), retry=await rpc(ADJUSTMENT,args);
    assert.equal(created.id,retry.id); assert.equal(retry.reutilizado,true);
    const changed=[...args]; changed[4]=6; await denied(ADJUSTMENT,changed,/payload/i);
    await denied('select public.f_post_tb_compensacion_ajuste_decidir($1,$2,$3) v',[created.id,'APROBADO',COMMENT],/solicito/i);
    await claim(calculator);
    await denied('select public.f_post_tb_compensacion_ajuste_decidir($1,$2,$3) v',[created.id,'APROBADO','corto'],/diez/i);
    await rpc('select public.f_post_tb_compensacion_ajuste_decidir($1,$2,$3) v',[created.id,'APROBADO',COMMENT]);
    await claim(admin); assert.equal((await rpc(ADJUSTMENT,args)).id,created.id,'Reintento después de revisión conserva solicitud');
    const id=await calculate(p);
    assert.equal(Number(await val("select count(*) v from public.tb_compensacion_liquidacion_detalle where id_liquidacion=$1 and tipo_origen='AJUSTE' and clave_origen=$2",[id,'AJUSTE:'+created.id])),1);
    await review(id,'APROBAR');
  });
}

module.exports = { main, options, guard };
if (require.main === module) main().catch(error => { console.error(error.code ?? 'ASSERT', error.message); process.exitCode = 1; });
