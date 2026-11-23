// Limpieza acotada al lote visual original. Inspección/rollback por defecto.
const fs = require('node:fs');
const path = require('node:path');
const { connection, artifactDir, hash } = require('./db-development.cjs');
const c = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const report = { environment: 'development', committed: false, checks: [], counts: {} };
const dir = artifactDir('LIMPIEZA-FICTICIO-DOM');
const q = name => { if (!/^\w+$/.test(name)) throw Error('Identificador inesperado'); return '"' + name + '"'; };
const assert = (name, ok) => { if (!ok) throw Error(name); report.checks.push(name); };
const ids = rows => rows.map(r => String(r.id));
const list = values => values.length ? values.map(v => { if (!/^-?\d+$/.test(v)) throw Error('ID inválido'); return v; }).join(',') : 'NULL';
(async () => {
  try {
    await c.connect();
    await c.query('BEGIN ISOLATION LEVEL SERIALIZABLE');
    await c.query("SET LOCAL lock_timeout='5s'");
    await c.query("SELECT pg_advisory_xact_lock(hashtext('DOM_BETA_FICTICIO'))");
    const collaborators = (await c.query("SELECT * FROM tb_compensacion_colaborador WHERE nombre_completo LIKE '[FICTICIO DOM]%' ORDER BY id")).rows;
    assert('cinco_fichas_originales', collaborators.length === 5 && ids(collaborators).sort().join() === ['-96010','-96011','-96012','-96013','-96014'].sort().join());
    assert('identidad_fixture_verificada', collaborators.every(r => r.email?.startsWith('dom-beta-') && r.email.endsWith('@example.invalid') && r.codigo_huellero?.startsWith('DOM_BETA_FICTICIO_')));
    const plans = (await c.query("SELECT * FROM tb_compensacion_plan WHERE nombre LIKE '[FICTICIO DOM]%'")).rows;
    assert('plan_original', plans.length === 1 && String(plans[0].id) === '-96001' && plans[0].codigo === 'DOM_BETA_FICTICIO');
    const periods = (await c.query("SELECT * FROM tb_compensacion_periodo WHERE nombre LIKE '[FICTICIO DOM]%'")).rows;
    assert('mes_original', periods.length === 1 && periods[0].nombre === '[FICTICIO DOM] Octubre 2026 — prueba financiera');
    const col = list(ids(collaborators)), per = list(ids(periods));
    const liquidations = (await c.query(`SELECT * FROM tb_compensacion_liquidacion WHERE id_colaborador IN (${col}) OR id_periodo IN (${per})`)).rows;
    assert('liquidaciones_solo_fixture_sin_aprobacion', liquidations.every(r => ids(collaborators).includes(String(r.id_colaborador)) && ids(periods).includes(String(r.id_periodo)) && ['CALCULADA','BORRADOR'].includes(r.estado_liquidacion)));
    const liq = list(ids(liquidations));
    const spec = new Map();
    // Orden hijos → padres. No se incluyen pagos, cierres, usuarios, operaciones ni clientes.
    spec.set('tb_compensacion_liquidacion_detalle', `id_liquidacion IN (${liq})`);
    spec.set('tb_compensacion_liquidacion_tramo', `id_liquidacion IN (${liq})`);
    spec.set('tb_compensacion_liquidacion', `id IN (${liq})`);
    spec.set('tb_compensacion_exportacion', `id_periodo IN (${per}) AND id_cierre IS NULL`);
    spec.set('tb_compensacion_periodo', `id IN (${per})`);
    spec.set('tb_asistencia_jornada', `id_colaborador IN (${col})`);
    spec.set('tb_asistencia_carga', "id IN (-96200,-96201) AND nombre_archivo LIKE 'DOM_BETA_FICTICIO_sede_%'");
    spec.set('tb_compensacion_cuenta_pago', `id_colaborador IN (${col})`);
    spec.set('tb_compensacion_asignacion', `id_colaborador IN (${col})`);
    spec.set('tb_compensacion_colaborador', `id IN (${col})`);
    spec.set('tb_compensacion_regla', 'id_plan_version=-96002');
    spec.set('tb_compensacion_plan_version', 'id_plan=-96001');
    spec.set('tb_compensacion_plan', 'id=-96001');
    const tables = (await c.query("SELECT tablename FROM pg_tables WHERE schemaname='public' AND (tablename LIKE 'tb_compensacion%' OR tablename LIKE 'tb_asistencia%' OR tablename='tb_usuario') ORDER BY tablename")).rows.map(r => r.tablename);
    const selected = {};
    for (const [table, condition] of spec) {
      selected[table] = (await c.query(`SELECT * FROM public.${q(table)} WHERE ${condition} ORDER BY id`)).rows;
      report.counts[table] = selected[table].length;
    }
    assert('asignaciones_originales', selected.tb_compensacion_asignacion.every(r => r.id_plan === '-96001' && Number(r.id) <= -96020 && Number(r.id) >= -96024));
    assert('jornadas_sinteticas', selected.tb_asistencia_jornada.every(r => /DOM_BETA_FICTICIO|DOM_FINANZAS_FICTICIO/.test(r.observacion || '') && Number(r.id) >= -96999 && Number(r.id) <= -96000));
    assert('cuentas_sinteticas', selected.tb_compensacion_cuenta_pago.every(r => String(r.titular).startsWith('[FICTICIO DOM]')));
    assert('version_original', selected.tb_compensacion_plan_version.length === 1 && String(selected.tb_compensacion_plan_version[0].id) === '-96002');
    assert('reglas_originales', selected.tb_compensacion_regla.every(r => r.configuracion?.fixture === 'DOM_BETA_FICTICIO'));
    // Historial por ID de origen; se respalda sin borrar snapshots ajenos.
    for (const [table, rows] of Object.entries(selected)) {
      const history = table + '_his';
      if (!tables.includes(history)) continue;
      spec.set(history, `id IN (${list(ids(rows))})`);
    }
    // Cada FK entrante debe quedar íntegramente dentro del lote seleccionado.
    // Dependencias no previstas (pagos, cierres, eventos reales, etc.) abortan.
    const foreignKeys = (await c.query(`SELECT child.relname child,parent.relname parent,
      ARRAY(SELECT a.attname::text FROM unnest(f.conkey) WITH ORDINALITY k(n,i) JOIN pg_attribute a ON a.attrelid=f.conrelid AND a.attnum=k.n ORDER BY i) child_columns,
      ARRAY(SELECT a.attname::text FROM unnest(f.confkey) WITH ORDINALITY k(n,i) JOIN pg_attribute a ON a.attrelid=f.confrelid AND a.attnum=k.n ORDER BY i) parent_columns
      FROM pg_constraint f JOIN pg_class child ON child.oid=f.conrelid JOIN pg_class parent ON parent.oid=f.confrelid
      WHERE f.contype='f' AND f.confrelid IN (SELECT oid FROM pg_class WHERE relnamespace='public'::regnamespace)`)).rows;
    for (const f of foreignKeys) {
      if (!spec.has(f.parent)) continue;
      const join = f.child_columns.map((column,i) => `ch.${q(column)}=pa.${q(f.parent_columns[i])}`).join(' AND ');
      const childFilter = spec.has(f.child) ? `AND ch.id NOT IN (SELECT id FROM public.${q(f.child)} WHERE ${spec.get(f.child)})` : '';
      const n = Number((await c.query(`SELECT count(*) n FROM public.${q(f.child)} ch JOIN (SELECT * FROM public.${q(f.parent)} WHERE ${spec.get(f.parent)}) pa ON ${join} WHERE true ${childFilter}`)).rows[0].n);
      assert('sin_dependencias_ajenas_' + f.child + '_' + f.parent + '_' + f.child_columns.join('_'), n === 0);
    }
    const protectedState = async () => {
      const state = {};
      for (const table of tables) {
        const exclude = spec.has(table) ? `WHERE NOT (${spec.get(table)})` : '';
        state[table] = (await c.query(`SELECT md5(COALESCE(string_agg(r::text,'' ORDER BY r::text),'')) digest FROM (SELECT row_to_json(t) r FROM public.${q(table)} t ${exclude}) s`)).rows[0].digest;
      }
      return state;
    };
    const before = await protectedState();
    const backup = {};
    for (const [table, condition] of spec) backup[table] = (await c.query(`SELECT * FROM public.${q(table)} WHERE ${condition} ORDER BY id`)).rows;
    fs.writeFileSync(path.join(dir, 'respaldo-fixtures.json'), JSON.stringify(backup,null,2));
    report.backupHash = hash(JSON.stringify(backup));
    // Historia primero; triggers existentes son INSERT/UPDATE, no DELETE.
    const order = [...spec.keys()].filter(t => t.endsWith('_his')).concat([...spec.keys()].filter(t => !t.endsWith('_his')));
    report.deleted = {};
    for (const table of order) report.deleted[table] = (await c.query(`DELETE FROM public.${q(table)} WHERE ${spec.get(table)}`)).rowCount;
    assert('datos_ajenos_y_usuarios_permisos_intactos', JSON.stringify(before) === JSON.stringify(await protectedState()));
    for (const [table, condition] of spec) assert('sin_restos_' + table, Number((await c.query(`SELECT count(*) n FROM public.${q(table)} WHERE ${condition}`)).rows[0].n) === 0);
    report.status = apply ? 'validated_pending_commit' : 'validated_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    await c.query(apply ? 'COMMIT' : 'ROLLBACK');
    report.committed = apply;
    report.status = apply ? 'fixtures_removed' : 'validated_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify({ ...report, artifacts:dir }));
  } catch (e) {
    await c.query('ROLLBACK').catch(()=>{});
    report.error = {message:e.message,code:e.code};
    report.status = report.committed ? 'committed_artifact_error' : 'failed_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.error(JSON.stringify({ ...report, artifacts:dir })); process.exitCode=1;
  } finally { await c.end(); }
})();
