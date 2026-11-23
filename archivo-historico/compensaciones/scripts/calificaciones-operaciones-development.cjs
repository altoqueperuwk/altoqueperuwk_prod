const fs = require('node:fs'), path = require('node:path'), assert = require('node:assert/strict');
const { connection, root, artifactDir } = require('./db-development.cjs');
const c = connection(path.join(root, 'tmp/liderazgo-runtime/node_modules/pg'));
(async () => { await c.connect(); try {
  await c.query('BEGIN');
  const dir = artifactDir('calificaciones-operaciones'), checks = [];
  const ok = (name) => { checks.push(name); console.log('OK ' + name); };
  const actor = async (user) => { await c.query('RESET ROLE'); await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [user.auth_user_id, JSON.stringify({ sub: user.auth_user_id, role: 'authenticated' })]); };
  const users = (await c.query('SELECT id,id_rol,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL ORDER BY id')).rows;
  const atc = users.find((u) => Number(u.id) === 24); assert.ok(atc);
  const sql = fs.readFileSync(path.join(root, 'backend/backend_implementacion/62.compensaciones_calificaciones_operaciones.sql'), 'utf8');
  await c.query(sql); ok('functions-installed');
  await actor(atc);
  const ev = (await c.query("SELECT e.id,e.datos,e.importe_aprobado,e.estado_evento,e.id_colaborador_beneficiario FROM tb_compensacion_evento e JOIN tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento JOIN tb_compensacion_colaborador co ON co.id=e.id_colaborador_beneficiario WHERE co.id_usuario=$1 AND t.categoria='CALIFICACION' AND e.estado_evento='PENDIENTE' ORDER BY e.id DESC LIMIT 1", [atc.id])).rows[0]; assert.ok(ev);
  await c.query('SET LOCAL ROLE authenticated');
  const get = async () => (await c.query('SELECT f_get_compensacion_calificacion_operaciones($1) v', [ev.id])).rows[0].v;
  const initial = await get(); assert.ok(Array.isArray(initial.items));
  for (const op of initial.items) { assert.equal(op.dni, initial.dni); assert.ok(['Efectivización', 'Pago Deuda'].includes(op.servicio)); if (op.servicio === 'Pago Deuda') assert.equal(op.paso, 4); }
  ok('only-exact-dni-and-eligible-services');
  const deny = async (query, args, pattern) => { await c.query('SAVEPOINT invalid'); await assert.rejects(() => c.query(query, args), pattern); await c.query('ROLLBACK TO SAVEPOINT invalid'); };
  await deny('SELECT f_post_compensacion_calificacion_operaciones($1,$2)', [ev.id, []], /Selecciona/);
  await deny('SELECT f_post_compensacion_calificacion_operaciones($1,$2)', [ev.id, [-1]], /Operacion no disponible|ya fueron guardadas/); ok('invalid-selection-denied');
  if (!initial.guardadas && initial.items.length) {
    await deny('SELECT f_post_compensacion_calificacion_operaciones($1,ARRAY[$2::bigint,9223372036854775807])', [ev.id, initial.items[0].id], /Operacion no disponible/);
    assert.equal((await get()).guardadas, false); ok('mixed-invalid-selection-is-atomic');
    await c.query('RESET ROLE');
    await c.query('SAVEPOINT eligibility_fixture');
    await c.query("UPDATE tb_operacion_proceso SET tipo_servicio='POS' WHERE id=$1", [initial.items[0].raiz]);
    assert.equal((await c.query('SELECT f_private_compensacion_calificacion_operacion($1) v', [initial.items[0].id])).rows[0].v, null);
    await c.query('ROLLBACK TO SAVEPOINT eligibility_fixture'); ok('pos-excluded-on-server');
    const debt = initial.items.find((op) => op.servicio === 'Pago Deuda');
    if (debt) {
      await c.query('SAVEPOINT debt_fixture');
      await c.query("UPDATE tb_operacion_proceso SET nombre_estado='PROCESADO' WHERE id=$1", [debt.raiz]);
      assert.equal((await c.query('SELECT f_private_compensacion_calificacion_operacion($1) v', [debt.id])).rows[0].v, null);
      await c.query('ROLLBACK TO SAVEPOINT debt_fixture'); ok('debt-before-step-four-excluded');
    }
    await c.query('SET LOCAL ROLE authenticated');
    await c.query('SAVEPOINT selection_fixture');
    const ids = initial.items.map((op) => op.id);
    const args = [ev.id, ids];
    await c.query('SELECT f_post_compensacion_calificacion_operaciones($1,$2)', args);
    await c.query('SELECT f_post_compensacion_calificacion_operaciones($1,$2)', args);
    const saved = await get(); assert.equal(saved.guardadas, true); assert.equal(saved.items.length, ids.length); ok('select-all-atomic-and-idempotent');
    if (ids.length > 1) await deny('SELECT f_post_compensacion_calificacion_operaciones($1,$2)', [ev.id, ids.slice(1)], /ya fueron guardadas/);
    await c.query('RESET ROLE');
    const unchanged = (await c.query('SELECT importe_aprobado,estado_evento FROM tb_compensacion_evento WHERE id=$1', [ev.id])).rows[0];
    assert.equal(unchanged.importe_aprobado, ev.importe_aprobado); assert.equal(unchanged.estado_evento, ev.estado_evento); ok('no-approval-or-economic-change');
    await c.query('ROLLBACK TO SAVEPOINT selection_fixture');
  } else throw new Error('No hay operaciones candidatas para verificar guardado multiple');
  await c.query('RESET ROLE');
  const foreign = (await c.query("SELECT e.id FROM tb_compensacion_evento e JOIN tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE t.categoria='CALIFICACION' AND e.id_colaborador_beneficiario<>$1 LIMIT 1", [ev.id_colaborador_beneficiario])).rows[0];
  if (foreign) { await c.query('SET LOCAL ROLE authenticated'); await deny('SELECT f_get_compensacion_calificacion_operaciones($1)', [foreign.id], /acceso|permiso|propio|alcance|ajeno/i); ok('foreign-rating-denied'); }
  await c.query('RESET ROLE'); await c.query('SET LOCAL ROLE anon');
  await deny('SELECT f_get_compensacion_calificacion_operaciones($1)', [ev.id], /permission denied/i); ok('anonymous-denied');
  await c.query('RESET ROLE');
  const apply = process.argv.includes('--apply-development');
  await c.query(apply ? 'COMMIT' : 'ROLLBACK');
  const result = { development: true, applied: apply, checks, fixturesReverted: true };
  fs.writeFileSync(path.join(dir, 'report.json'), JSON.stringify(result, null, 2)); console.log(JSON.stringify(result));
} catch (error) { await c.query('ROLLBACK'); console.error(error.message, error.where ?? ''); process.exitCode = 1; } finally { await c.end(); } })();
