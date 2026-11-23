// Por defecto solo lee catalogos. --fixtures prueba el DO en un esquema aislado
// creado dentro de una transaccion siempre revertida; nunca limpia public.
// Incluye copias aisladas de las funciones instaladas de seguimiento y el
// trigger de snapshots existente, dirigido al esquema de fixtures por TG_TABLE_SCHEMA.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const { connection } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const client = connection('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const sql = fs.readFileSync('backend/backend_implementacion/07.limpieza_operaciones_global.sql', 'utf8');
assert.ok(!/\$\d+/.test(sql), 'el archivo SQL no debe solicitar parametros al editor');
const array = name => [...sql.match(new RegExp(`${name} constant text\\[\\] := ARRAY\\[([\\s\\S]*?)\\n  \\];`))[1].matchAll(/'([^']+)'/g)].map(m => m[1]);
const operativas = array('v_operativas');
const configuracion = array('v_configuracion');
const clientes = ['tb_cliente', 'tb_cliente_his'];
const tests = [];
let seguimientoFunctions = [];
async function main() {
  assert.match(client.connectionParameters.host + ' ' + client.connectionParameters.user, /ouehhtlrcvcixurgonrb/, 'solo proyecto desarrollo');
  await client.connect();
  try {
    await client.query('BEGIN READ ONLY');
    const identity = await client.query("SELECT system_identifier::text FROM pg_control_system()");
    const tables = await client.query("SELECT tablename FROM pg_tables WHERE schemaname='public' ORDER BY tablename");
    const fks = await client.query(`SELECT conrelid::regclass::text AS child, confrelid::regclass::text AS parent
      FROM pg_constraint WHERE contype='f' AND confrelid IN
      (SELECT oid FROM pg_class WHERE relnamespace='public'::regnamespace) ORDER BY 2,1`);
    assert.equal(identity.rows[0].system_identifier, '7666007964130682852');
    const names = tables.rows.map(t => t.tablename);
    assert.equal(new Set(operativas).size, operativas.length);
    assert.equal(new Set(configuracion).size, configuracion.length);
    assert.ok(configuracion.every(t => !operativas.includes(t)));
    assert.ok(clientes.every(t => !operativas.includes(t)), 'clientes e historial protegidos');
    const unknown = names.filter(t => /^(tb_compensacion_|tb_asistencia_)/.test(t) && ![...operativas,...configuracion].includes(t));
    assert.deepEqual(unknown, [], 'todas las tablas de Compensaciones clasificadas');
    const missing = operativas.filter(t => !names.includes(t));
    assert.deepEqual(missing, [], 'todas las tablas operativas esperadas instaladas');
    const external = fks.rows.filter(f => operativas.includes(f.parent) && !operativas.includes(f.child));
    assert.deepEqual(external, [], 'dependencias reales cubiertas sin CASCADE');
    const columns = (await client.query(`SELECT table_name, column_name FROM information_schema.columns WHERE table_schema='public'`)).rows;
    for (const update of sql.matchAll(/UPDATE public\.(\w+)\s+SET ([\s\S]*?);/g)) {
      for (const field of update[2].matchAll(/\b(\w+)\s*=/g)) {
        assert.ok(columns.some(c => c.table_name === update[1] && c.column_name === field[1]), `${update[1]}.${field[1]} debe existir`);
      }
    }
    tests.push('identidad de desarrollo', 'cobertura de tablas reales', 'sin dependencias FK externas', 'configuracion separada');
    tests.push('columnas de acumulados y certificacion instaladas');
    seguimientoFunctions = (await client.query(`SELECT p.proname,pg_get_functiondef(p.oid) definition FROM pg_proc p
      JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public'
      AND p.proname IN('f_private_compensacion_seguimiento_evento','f_private_compensacion_seguimiento_encolar')`)).rows;
    assert.equal(seguimientoFunctions.length,2,'funciones reales de seguimiento disponibles');
    await client.query('ROLLBACK');
    if (process.argv.includes('--fixtures')) await fixtures();
    console.log(JSON.stringify({tests, operationalTables: operativas.length, configurationTables: configuracion.length,
      realDataChanged: false, fixturesRolledBack: true}));
  } finally {
    await client.query('ROLLBACK');
    await client.end();
  }
}
async function fixtures() {
  const schema = 'test_reinicio_global_' + process.pid;
  const block = sql.match(/DO \$reinicio_global\$[\s\S]*?\$reinicio_global\$;/)[0]
    .replaceAll('public.', schema + '.').replaceAll("'public'", "'" + schema + "'");
  assert.ok(!block.includes('public.'), 'el bloque de pruebas no puede tocar public');
  await client.query('BEGIN');
  await client.query(`CREATE SCHEMA ${schema}`);
  for (const table of [...operativas, ...configuracion, ...clientes]) {
    let extra = table === 'tb_compensacion_pancake_mes' ? ", certificacion jsonb DEFAULT '{}'::jsonb, revision bigint DEFAULT 1" : '';
    if (['tb_cliente','tb_cliente_his','tb_compensacion_colaborador'].includes(table)) extra += ', id_usuario bigint';
    if (['tb_cliente','tb_cliente_his'].includes(table)) extra += ', fecha_registro timestamptz DEFAULT now()';
    if (table === 'tb_compensacion_colaborador') extra += ', id_estado bigint DEFAULT 1';
    if (table === 'tb_compensacion_asignacion') extra += ", id_colaborador bigint DEFAULT 1,id_estado bigint DEFAULT 1,fecha_inicio date DEFAULT '2026-01-01',fecha_fin date";
    if (table === 'tb_compensacion_seguimiento_invalidacion') extra += ', periodo date,id_colaborador bigint,motivo text';
    const identity = table === 'tb_cliente_his' ? 'bigint DEFAULT 1' : 'bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY';
    await client.query(`CREATE TABLE ${schema}.${table} (id ${identity}, etiqueta text DEFAULT 'conservar' ${extra})`);
    await client.query(`INSERT INTO ${schema}.${table} DEFAULT VALUES`);
  }
  const caja = ['saldo_inicial','saldo_total','saldo_actual','total_recaudado','ingresos','ingresos_retenido',
    'gastos','ganancia','ganancia_retenido','salida','operaciones','fuera_horario'];
  const kpi = ['caja_inicial','caja_actual','total_recaudado','ingresos','salidas','gastos_operacionales','ganancias',
    'ingresos_retenidos','fuera_horario','pendiente_depositar','total_efectivizacion','total_pago_deuda'];
  for (const [table, fields] of [['tb_caja_operativa', caja], ['tb_ruta_operacion_kpi', kpi]]) {
    await client.query(`CREATE TABLE ${schema}.${table} (id bigint PRIMARY KEY, etiqueta text, ${fields.map(f => f + ' numeric DEFAULT 50').join(',')}, fecha_apertura timestamptz DEFAULT now())`);
    await client.query(`INSERT INTO ${schema}.${table}(id,etiqueta) VALUES (7,'conservar')`);
  }
  await client.query(`ALTER TABLE ${schema}.tb_compensacion_evento_referencia ADD COLUMN id_operacion bigint DEFAULT 1 REFERENCES ${schema}.tb_operacion_proceso(id)`);
  await client.query(`ALTER TABLE ${schema}.tb_compensacion_evento_referencia ADD COLUMN id_cliente bigint DEFAULT 1 REFERENCES ${schema}.tb_cliente(id)`);
  await client.query(`UPDATE ${schema}.tb_compensacion_colaborador SET id_usuario=10;
    UPDATE ${schema}.tb_cliente SET id_usuario=10;
    UPDATE ${schema}.tb_cliente_his SET id_usuario=10;
    INSERT INTO ${schema}.tb_cliente(etiqueta,id_usuario) VALUES ('sin asociacion a Compensaciones',20),('sin registrador',NULL);
    CREATE TRIGGER trg_tb_cliente_his AFTER INSERT OR UPDATE ON ${schema}.tb_cliente
    FOR EACH ROW EXECUTE FUNCTION public.f_private_append_snapshot_his()`);
  await client.query(`ALTER TABLE ${schema}.tb_compensacion_liquidacion_detalle ADD COLUMN id_evento bigint DEFAULT 1 REFERENCES ${schema}.tb_compensacion_evento(id)`);
  await client.query(`CREATE TABLE ${schema}.tb_usuario(id bigint PRIMARY KEY,id_rol bigint,id_estado bigint,flag_super_admin boolean);
    INSERT INTO ${schema}.tb_usuario VALUES(10,4,1,false);
    CREATE TABLE ${schema}.tb_estado(id bigint PRIMARY KEY,nombre text);
    INSERT INTO ${schema}.tb_estado VALUES(1,'ACTIVO')`);
  for (const fn of seguimientoFunctions) await client.query(fn.definition.replaceAll('public.',schema+'.').replaceAll("'public'","'"+schema+"'"));
  await client.query(`CREATE TRIGGER trg_compensacion_seguimiento AFTER INSERT OR UPDATE OR DELETE ON ${schema}.tb_cliente
    FOR EACH ROW EXECUTE FUNCTION ${schema}.f_private_compensacion_seguimiento_evento()`);
  await client.query('SAVEPOINT baseline');
  const resetBaseline = async () => client.query('ROLLBACK TO SAVEPOINT baseline');
  const expectError = async (candidate, pattern) => {
    let failed = false;
    try { await client.query(candidate); } catch (e) { failed = true; assert.match(e.message, pattern); }
    assert.ok(failed, 'el caso debe bloquear la limpieza');
    await resetBaseline();
  };
  const invalidationsBefore=(await client.query(`SELECT count(*)::int n FROM ${schema}.tb_compensacion_seguimiento_invalidacion`)).rows[0].n;
  await client.query(`UPDATE ${schema}.tb_cliente SET id_usuario=NULL WHERE id_usuario=10`);
  assert.ok((await client.query(`SELECT count(*)::int n FROM ${schema}.tb_compensacion_seguimiento_invalidacion`)).rows[0].n > invalidationsBefore);
  await resetBaseline();tests.push('trigger real de seguimiento genera invalidaciones');
  const truncateStart=block.indexOf("  SELECT string_agg(format('"+schema+".%I', nombre)");
  assert.ok(truncateStart > 0, 'ubica exclusivamente el TRUNCATE operativo');
  const truncateEnd=block.indexOf('  /* Mantener cajas/identificadores,',truncateStart);
  const truncateBlock=block.slice(truncateStart,truncateEnd);
  const oldOrder=block.replace(truncateBlock,'').replace('  /* Mantener el catalogo;',truncateBlock+'  /* Mantener el catalogo;');
  await expectError(oldOrder,/La tabla tb_compensacion_seguimiento_invalidacion no quedo vacia/);
  tests.push('reproduce el fallo con TRUNCATE antes del UPDATE');
  await expectError(block.replace("'7666007964130682852'", "'0'"), /Reinicio bloqueado/);
  tests.push('candado rechaza otro servidor');
  await client.query(`CREATE TABLE ${schema}.tb_compensacion_futura(id bigint)`);
  await expectError(block, /Revisar tablas nuevas/);
  tests.push('tabla nueva exige clasificacion');
  await client.query(`CREATE TABLE ${schema}.config_externa(id bigint REFERENCES ${schema}.tb_operacion_proceso(id))`);
  await expectError(block, /Dependencias fuera del alcance/);
  tests.push('FK externa bloquea sin cascada');
  await client.query(block);
  for (const table of operativas) assert.equal((await client.query(`SELECT count(*)::int n FROM ${schema}.${table}`)).rows[0].n, 0);
  for (const table of configuracion) assert.equal((await client.query(`SELECT count(*)::int n FROM ${schema}.${table}`)).rows[0].n, 1);
  const rows = (await client.query(`SELECT id,etiqueta FROM ${schema}.tb_cliente ORDER BY id`)).rows;
  assert.deepEqual(rows, [{id:'1', etiqueta:'conservar'}, {id:'2', etiqueta:'sin asociacion a Compensaciones'}, {id:'3', etiqueta:'sin registrador'}]);
  assert.deepEqual((await client.query(`SELECT id::int,id_usuario::int FROM ${schema}.tb_cliente ORDER BY id`)).rows,
    [{id:1,id_usuario:null},{id:2,id_usuario:20},{id:3,id_usuario:null}]);
  assert.equal((await client.query(`SELECT count(*)::int n FROM ${schema}.tb_cliente c JOIN ${schema}.tb_compensacion_colaborador col ON col.id_usuario=c.id_usuario`)).rows[0].n,0);
  tests.push('Registro Nuevo sin atribuciones', 'solo clientes vinculados se desvinculan');
  assert.deepEqual((await client.query(`SELECT id::int,etiqueta,id_usuario::int FROM ${schema}.tb_cliente_his ORDER BY id_usuario NULLS LAST`)).rows,
    [{id:1,etiqueta:'conservar',id_usuario:10},{id:1,etiqueta:'conservar',id_usuario:null}]);
  assert.equal((await client.query(`INSERT INTO ${schema}.tb_cliente DEFAULT VALUES RETURNING id`)).rows[0].id, '4');
  assert.equal((await client.query(`INSERT INTO ${schema}.tb_operacion_proceso DEFAULT VALUES RETURNING id`)).rows[0].id, '1');
  assert.equal((await client.query(`SELECT saldo_actual::int n FROM ${schema}.tb_caja_operativa`)).rows[0].n, 0);
  assert.equal((await client.query(`SELECT ganancias::int n FROM ${schema}.tb_ruta_operacion_kpi`)).rows[0].n, 0);
  assert.equal((await client.query(`SELECT certificacion FROM ${schema}.tb_compensacion_pancake_mes`)).rows[0].certificacion, null);
  tests.push('reset con FK cruzadas', 'operativas vacias', 'configuracion y colaboradores intactos',
    'identidades reiniciadas', 'cajas y KPI en cero', 'certificacion Pancake invalidada');
  tests.push('clientes conservados con atribucion selectiva', 'historial previo conservado y snapshot de desvinculacion', 'secuencia de clientes conservada');
  await resetBaseline();
  await client.query(`CREATE FUNCTION ${schema}.alterar_cliente() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN UPDATE ${schema}.tb_cliente SET etiqueta='cambio'; RETURN NEW; END $$`);
  await client.query(`CREATE TRIGGER alterar_cliente AFTER UPDATE ON ${schema}.tb_caja_operativa FOR EACH ROW EXECUTE FUNCTION ${schema}.alterar_cliente()`);
  await expectError(block, /Cambio inesperado en tabla protegida/);
  tests.push('detecta cambios inesperados en clientes');
  await client.query(`CREATE FUNCTION ${schema}.alterar_config() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN UPDATE ${schema}.tb_compensacion_colaborador SET etiqueta='cambio'; RETURN NEW; END $$`);
  await client.query(`CREATE TRIGGER alterar_config AFTER UPDATE ON ${schema}.tb_caja_operativa FOR EACH ROW EXECUTE FUNCTION ${schema}.alterar_config()`);
  await expectError(block, /Cambio inesperado en tabla protegida/);
  tests.push('detecta cambios de configuracion por trigger');
  await client.query(`CREATE FUNCTION ${schema}.alterar_saldo() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN NEW.saldo_actual:=1; RETURN NEW; END $$`);
  await client.query(`CREATE TRIGGER alterar_saldo BEFORE UPDATE ON ${schema}.tb_caja_operativa FOR EACH ROW EXECUTE FUNCTION ${schema}.alterar_saldo()`);
  await expectError(block, /Cajas o KPI no quedaron en cero/);
  tests.push('detecta acumulados recreados por trigger');
  // Idempotencia: los temporales normalmente desaparecen con COMMIT; aqui se
  // retiran dentro del fixture para mantener todo en una sola transaccion.
  await client.query(block);
  await client.query('DROP TABLE pg_temp.tmp_reinicio_global_tablas, pg_temp.tmp_reinicio_global_protegidas, pg_temp.tmp_reinicio_global_resumen, pg_temp.tmp_reinicio_global_clientes');
  await client.query(block);
  tests.push('reinicio repetible');
  await client.query('ROLLBACK');
  assert.equal((await client.query('SELECT to_regnamespace($1) n', [schema])).rows[0].n, null);
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });
