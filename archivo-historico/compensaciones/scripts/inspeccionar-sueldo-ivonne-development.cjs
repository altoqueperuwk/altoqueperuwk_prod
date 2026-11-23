// Inventario de solo lectura para el recorrido de nómina ATC en desarrollo.
const { connection } = require('./db-development.cjs');
const client = connection(process.argv[2]);

(async () => {
  await client.connect();
  try {
    await client.query('BEGIN READ ONLY');
    const queries = {
      periods: `SELECT id,periodo,nombre,fecha_inicio,fecha_fin,estado_periodo
        FROM tb_compensacion_periodo ORDER BY periodo`,
      assignments: `SELECT id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado
        FROM tb_compensacion_asignacion WHERE id_colaborador=15 ORDER BY fecha_inicio`,
      planVersions: `SELECT id,id_plan,numero_version,fecha_inicio,fecha_fin,estado_version
        FROM tb_compensacion_plan_version WHERE id_plan=1 ORDER BY numero_version`,
      actors: `SELECT id,username,id_rol,(auth_user_id IS NOT NULL) tiene_auth
        FROM tb_usuario WHERE id_rol IN (1,4) AND id_estado=1 ORDER BY id`,
      attendance: `SELECT date_trunc('month',fecha)::date mes,count(*) n,
        count(*) FILTER(WHERE estado_dia='COMPLETO') completos
        FROM tb_asistencia_jornada WHERE id_colaborador=15 GROUP BY 1 ORDER BY 1`,
      events: `SELECT id,id_tipo_evento,fuente,clave_origen,estado_evento,periodo_imputacion,
        cantidad,tarifa_aplicada,importe_aprobado FROM tb_compensacion_evento
        WHERE id_colaborador_beneficiario=15 ORDER BY id DESC LIMIT 30`,
    };
    for (const [name, sql] of Object.entries(queries)) {
      console.log(name, JSON.stringify((await client.query(sql)).rows));
    }
    const admin = (await client.query(`SELECT auth_user_id FROM tb_usuario
      WHERE id_rol=1 AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1`)).rows[0];
    if (admin) {
      await client.query(`SELECT set_config('request.jwt.claim.sub',$1,true)`, [admin.auth_user_id]);
      await client.query('SET LOCAL ROLE authenticated');
      console.log('simulation', JSON.stringify((await client.query(
        'SELECT f_get_tb_compensacion_liquidacion_simular(30,15) AS value')).rows));
    }
    await client.query('ROLLBACK');
  } finally {
    await client.end();
  }
})().catch((error) => { console.error(error.message); process.exitCode = 1; });
