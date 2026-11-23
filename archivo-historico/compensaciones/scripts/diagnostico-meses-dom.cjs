// Diagnóstico de solo lectura. No registra PII ni credenciales en el artefacto.
const fs = require('node:fs');
const path = require('node:path');
const { connection, artifactDir } = require('./db-development.cjs');
const client = connection(process.argv[2]);
(async () => {
  const report = { environment: 'development', readOnly: true };
  try {
    await client.connect();
    await client.query('BEGIN READ ONLY');
    report.counts = (await client.query(`SELECT
      (SELECT count(*) FROM tb_compensacion_periodo) AS periodos,
      (SELECT count(*) FROM tb_compensacion_liquidacion) AS liquidaciones,
      (SELECT count(*) FROM tb_compensacion_pago) AS pagos,
      (SELECT count(*) FROM tb_compensacion_cierre) AS cierres,
      (SELECT count(*) FROM tb_compensacion_colaborador WHERE id BETWEEN -96999 AND -96000 AND nombre_completo LIKE '[FICTICIO DOM]%') AS colaboradores_fixture`)).rows[0];
    const actor = (await client.query(`SELECT u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado
      WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false)) ORDER BY u.id LIMIT 1`)).rows[0];
    if (!actor) throw Error('No existe administrador activo para diagnóstico');
    await client.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [actor.auth_user_id]);
    await client.query('SET LOCAL ROLE authenticated');
    report.periods = (await client.query('SELECT public.f_get_tb_compensacion_periodo() AS v')).rows.map(({v}) => ({ id: v.id, periodo: v.periodo, estado: v.estado_periodo, liquidaciones: v.total_liquidaciones }));
    report.status = 'read_only_ok';
    await client.query('ROLLBACK');
    const dir = artifactDir('DOM-MESES-DIAGNOSTICO');
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify(report));
  } catch (e) {
    await client.query('ROLLBACK').catch(() => {});
    console.error(JSON.stringify({ status: 'failed', code: e.code, message: e.message }));
    process.exitCode = 1;
  } finally { await client.end(); }
})();
