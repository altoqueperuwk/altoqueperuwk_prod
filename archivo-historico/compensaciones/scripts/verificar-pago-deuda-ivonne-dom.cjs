const fs = require('node:fs');
const path = require('node:path');
const { root, connection } = require('./db-development.cjs');
const folder = path.join(root, 'archivo-historico/refactorizacion_compensaciones/capturas/pago-deuda-ivonne-dom-2026-10-06');
const expected = JSON.parse(fs.readFileSync(path.join(folder, 'registros-creados.json'), 'utf8'));
const client = connection(process.argv[2]);
(async () => {
  try {
    await client.connect();
    await client.query('BEGIN READ ONLY');
    const rows = (await client.query(`SELECT op.id,op.dni_cliente,op.nombre_cliente,
      op.monto_deposito_cliente,op.nombre_estado,u.username,b.nombre AS banco,
      (SELECT count(*) FROM tb_operacion_proceso h WHERE h.id_operacion_padre=op.id) AS hijas
      FROM tb_operacion_proceso op JOIN tb_usuario u ON u.id=op.id_usuario_gestor
      JOIN tb_banco b ON b.id=op.id_banco_cliente
      WHERE op.dni_cliente=ANY($1::text[]) AND op.id_operacion_padre IS NULL AND op.ruta_origen='deuda'
      ORDER BY op.id`, [expected.map(x => x.dni)])).rows;
    if (rows.length !== 25 || expected.length !== 25) throw Error('Cantidad distinta de 25');
    for (const item of expected) {
      const matched = rows.filter(x => x.dni_cliente === item.dni);
      const row = matched[0];
      if (matched.length !== 1 || row.username !== 'atc_ivonne' || row.banco !== item.bank
        || Number(row.monto_deposito_cliente) !== item.amount || row.nombre_estado.toUpperCase() !== 'PENDIENTE') {
        throw Error('Registro no coincide: ' + JSON.stringify({expected:item,actual:row}));
      }
    }
    const banks = [...new Set(expected.map(x => x.bank))].map(bank => ({ bank,
      count: rows.filter(x => x.banco === bank).length,
      total: rows.filter(x => x.banco === bank).reduce((sum,x) => sum+Number(x.monto_deposito_cliente),0) }));
    if (banks.some(x => x.count !== 5 || x.total !== 1500)) throw Error('Reparto por banco no coincide');
    await client.query('ROLLBACK');
    fs.writeFileSync(path.join(folder, 'persistencia-verificada.json'), JSON.stringify({ status:'verified',banks,rows },null,2));
    console.log(JSON.stringify({ status:'verified',count:rows.length,banks,total:7500 }));
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    console.error(error.message);
    process.exitCode=1;
  } finally { await client.end(); }
})();
