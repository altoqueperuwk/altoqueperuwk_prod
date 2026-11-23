const fs = require('node:fs');
const path = require('node:path');
const { root, connection } = require('./db-development.cjs');
const folder = path.join(root, 'archivo-historico/refactorizacion_compensaciones/capturas/operaciones-dom-2026-10-06');
const expected = JSON.parse(fs.readFileSync(path.join(folder, 'registros-creados.json'), 'utf8'));
const client = connection(process.argv[2]);
(async () => {
  try {
    await client.connect();
    await client.query('BEGIN READ ONLY');
    const rows = (await client.query(`SELECT op.id, op.dni_cliente, op.nombre_cliente, op.ruta_origen,
      op.ruta_destino, op.nombre_estado, op.monto_deposito_cliente, op.id_usuario_gestor,
      u.username, bc.nombre AS entidad, bd.nombre AS banco_destino
      FROM tb_operacion_proceso op LEFT JOIN tb_usuario u ON u.id=op.id_usuario_gestor
      LEFT JOIN tb_banco bc ON bc.id=op.id_banco_cliente
      LEFT JOIN tb_banco bd ON bd.id=op.id_banco_cliente_transferencia
      WHERE op.dni_cliente=ANY($1::text[]) AND op.id_operacion_padre IS NULL ORDER BY op.id`, [expected.map(x => x.dni)])).rows;
    const children = (await client.query(`SELECT id,id_operacion_padre,dni_cliente,ruta_origen
      FROM tb_operacion_proceso WHERE dni_cliente=ANY($1::text[]) AND id_operacion_padre IS NOT NULL ORDER BY id`,
      [expected.map(x => x.dni)])).rows;
    if (rows.length !== 15) throw Error('No se encontraron exactamente 15 operaciones raíz');
    for (const item of expected) {
      const matched = rows.filter(row => row.dni_cliente === item.dni);
      const row = matched[0];
      if (matched.length !== 1 || Number(row.monto_deposito_cliente) !== item.amount || row.username !== 'jefe_lince'
        || row.ruta_origen !== (item.route === 'pagodeuda' ? 'deuda' : item.route)) {
        throw Error('Persistencia o atribución no coincide: ' + item.dni);
      }
      if (item.entity && row.entidad !== item.entity) throw Error('Entidad no coincide: ' + item.dni);
      if (item.route === 'pagodeuda' && row.entidad !== item.bank) throw Error('Banco solicitado no coincide: ' + item.dni);
      if (item.route === 'pos' && row.banco_destino !== item.bank) throw Error('Banco transferir no coincide: ' + item.dni);
    }
    await client.query('ROLLBACK');
    fs.writeFileSync(path.join(folder, 'persistencia-verificada.json'), JSON.stringify({ status: 'verified', rows, children }, null, 2));
    console.log(JSON.stringify({ status: 'verified', count: rows.length, children:children.length, ids: rows.map(x => x.id) }));
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    console.error(error.message);
    process.exitCode = 1;
  } finally { await client.end(); }
})();
