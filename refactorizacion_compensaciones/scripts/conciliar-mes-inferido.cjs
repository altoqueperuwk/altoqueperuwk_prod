// Solo desarrollo. Escrituras transaccionales ficticias; siempre ROLLBACK, sin DDL.
const fs = require('node:fs');
const path = require('node:path');
const { connection, artifactDir } = require('./db-development.cjs');
const reference = require('../fixtures/conciliacion-inferida.json');
const client = connection(process.argv[2]);
const report = { environment: 'development', synthetic: true, productionCompared: false,
  reference, checks: [], snapshots: {}, rollback: false };
const cents = value => {
  if (value == null || !Number.isFinite(Number(value))) throw Error('Importe ausente o inválido');
  return Math.round(Number(value) * 100);
};
const check = (name, condition) => {
  if (!condition) throw Error('No concilia: ' + name);
  report.checks.push(name);
};
const compare = (name, row) => {
  check(name + '_fila_presente', Boolean(row));
  for (const [key, expected] of Object.entries(reference.expected)) {
    check(name + '_' + key, cents(row[key]) === cents(expected));
  }
};
(async () => {
  const dir = artifactDir('CONCILIACION-INFERIDA');
  try {
    await client.connect();
    await client.query('BEGIN');
    await client.query("SET LOCAL lock_timeout='5s'");
    const before = (await client.query(`SELECT
      (SELECT count(*) FROM tb_compensacion_periodo) AS periodos,
      (SELECT count(*) FROM tb_compensacion_liquidacion) AS liquidaciones,
      (SELECT count(*) FROM tb_operacion_proceso) AS operaciones`)).rows[0];
    const afterPayment = async (c, context) => {
      const financial = (await c.query('SELECT f_get_tb_compensacion_reporte_financiero(-204009) AS v')).rows[0].v;
      compare('abierto_independiente', financial.items.find(x => String(x.id_colaborador) === '-204005'));
      compare('resumen_independiente', { ...financial.resumen, total_sueldo: financial.resumen.total_sueldo_bruto });
      report.snapshots.open = financial;
      const details = (await c.query(`SELECT concepto_codigo_snapshot AS concepto, naturaleza_snapshot AS naturaleza, importe
        FROM tb_compensacion_liquidacion_detalle WHERE id_liquidacion=$1 ORDER BY id`, [context.liquidation.id])).rows;
      const net = details.reduce((sum, row) => sum + (row.naturaleza === 'DESCUENTO' ? -1 : 1) * cents(row.importe), 0);
      check('detalle_neto_independiente', net === cents(reference.expected.total_pagar));
      report.snapshots.details = details;
      const closingChecks = await require('./pruebas-configuracion-simple-09.cjs')(c, context);
      report.checks.push(...closingChecks);
      const closed = (await c.query('SELECT f_get_tb_compensacion_reporte_financiero(-204009) AS v')).rows[0].v;
      check('fuente_cierre', closed.fuente === 'CIERRE');
      compare('cerrado_independiente', closed.items.find(x => String(x.id_colaborador) === '-204005'));
      report.snapshots.closed = closed;
      return [];
    };
    // Fixtures y RPC existentes: meta 99.9/100%, maker-checker, duplicado, cálculo, pago y cierre.
    report.checks.push(...await require('./pruebas-configuracion-simple-08.cjs')(client, { afterPayment }));
    for (const suite of ['pruebas-configuracion-simple-02', 'pruebas-configuracion-simple-04',
      'pruebas-configuracion-simple-06', 'pruebas-configuracion-simple-07']) {
      await client.query('SAVEPOINT inferred_suite');
      report.checks.push(...await require('./' + suite + '.cjs')(client));
      await client.query('ROLLBACK TO SAVEPOINT inferred_suite');
    }
    await client.query('ROLLBACK');
    report.rollback = true;
    const after = (await client.query(`SELECT
      (SELECT count(*) FROM tb_compensacion_periodo) AS periodos,
      (SELECT count(*) FROM tb_compensacion_liquidacion) AS liquidaciones,
      (SELECT count(*) FROM tb_operacion_proceso) AS operaciones`)).rows[0];
    check('conteos_restaurados', JSON.stringify(before) === JSON.stringify(after));
    report.status = 'synthetic_reconciled_rolled_back';
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    report.status = 'failed';
    report.error = { message: error.message, code: error.code };
    process.exitCode = 1;
  } finally {
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ status: report.status, checks: report.checks.length, rollback: report.rollback,
      artifact: dir, error: report.error }));
    await client.end().catch(() => {});
  }
})();
