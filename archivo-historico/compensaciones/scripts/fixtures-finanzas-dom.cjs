// Lote financiero para DOM. Solo cinco fichas ficticias; sin aprobar/pagar/cerrar.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const client = connection(process.argv[2]);
const commit = process.argv.includes('--seed-development');
const name = '[FICTICIO DOM] Octubre 2026 — prueba financiera';
const fixtureFile = path.join(root, 'refactorizacion_compensaciones/ejecuciones/DOM-FIXTURES-2026-10-03T16-30-25-839Z/resultado.json');
const report = { environment: 'development', committed: false, checks: [], rows: [], blocked: [], newJourneyIds: [] };
const check = (label, ok) => { if (!ok) throw Error(label); report.checks.push(label); };
async function protectedState() {
  const result = {};
  for (const table of ['tb_usuario', 'tb_compensacion_acceso', 'tb_compensacion_colaborador', 'tb_compensacion_asignacion', 'tb_asistencia_jornada', 'tb_compensacion_regla', 'tb_compensacion_configuracion', 'tb_compensacion_pago', 'tb_compensacion_cierre']) {
    // Nombres fijos definidos en este script; solo hashes, nunca filas personales.
    const exists = (await client.query('SELECT to_regclass($1) AS v', ['public.' + table])).rows[0].v;
    if (!exists) continue;
    const filter = table === 'tb_asistencia_jornada' ? 'WHERE id NOT BETWEEN -96699 AND -96500' : '';
    result[table] = (await client.query(`SELECT md5(coalesce(string_agg(row_to_json(t)::text,'' ORDER BY id),'')) AS h FROM public.${table} t ${filter}`)).rows[0].h;
  }
  return result;
}
(async () => {
  const dir = artifactDir('DOM-FINANZAS');
  try {
    const saved = JSON.parse(fs.readFileSync(fixtureFile, 'utf8'));
    const p = client.connectionParameters;
    check('destino_coincide_con_lote_desarrollo', saved.status === 'fixtures_committed' && saved.targetFingerprint === hash([p.host,p.port,p.database,p.user].join('|')));
    await client.connect();
    await client.query('BEGIN ISOLATION LEVEL SERIALIZABLE');
    await client.query("SET LOCAL lock_timeout='5s'");
    await client.query("SELECT pg_advisory_xact_lock(hashtext('DOM_FINANZAS_OCTUBRE_2026'))");
    const before = await protectedState();
    const ids = saved.manifest.ids.tb_compensacion_colaborador;
    check('cinco_ids_ficticios', ids.length === 5 && ids.every(id => Number.isSafeInteger(id) && id >= -96999 && id <= -96000));
    const fixtures = (await client.query('SELECT * FROM tb_compensacion_colaborador WHERE id=ANY($1::bigint[]) ORDER BY id', [ids])).rows;
    check('fichas_originales_sin_cambios', hash(JSON.stringify(fixtures)) === saved.manifest.rowHashes.tb_compensacion_colaborador);
    check('ningun_periodo_preexistente', Number((await client.query('SELECT count(*) AS n FROM tb_compensacion_periodo')).rows[0].n) === 0);
    check('rango_jornadas_libre', Number((await client.query('SELECT count(*) AS n FROM tb_asistencia_jornada WHERE id BETWEEN -96699 AND -96500')).rows[0].n) === 0);
    const actor = (await client.query(`SELECT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false)) ORDER BY u.id LIMIT 1`)).rows[0];
    check('administrador_activo', !!actor);
    // Completar únicamente días faltantes de las cuatro fichas presenciales.
    // Se conservan las dos marcaciones incompletas originales; no se justifican.
    const missing = (await client.query(`SELECT a.id AS asignacion,c.id AS colaborador,gs::date::text AS fecha,
        j.hora_entrada::text AS entrada,j.hora_salida::text AS salida,j.minutos_descanso
      FROM tb_compensacion_colaborador c JOIN tb_compensacion_asignacion a ON a.id_colaborador=c.id
      JOIN tb_compensacion_cargo ca ON ca.id=a.id_cargo JOIN tb_compensacion_jornada j ON j.id=a.id_jornada
      CROSS JOIN generate_series('2026-10-01'::date,'2026-10-31'::date,interval '1 day') gs
      WHERE c.id=ANY($1::bigint[]) AND ca.codigo<>'ASISTENTE_VIRTUAL_PAGOS'
        AND gs::date BETWEEN a.fecha_inicio AND coalesce(a.fecha_fin,'2026-10-31'::date)
        AND extract(isodow FROM gs)::smallint=ANY(j.dias_semana)
        AND NOT EXISTS(SELECT 1 FROM tb_asistencia_jornada aj WHERE aj.id_colaborador=c.id AND aj.fecha=gs::date)
      ORDER BY c.id,gs`,[ids])).rows;
    check('jornadas_sinteticas_acotadas',missing.length <= 200);
    for (const [index,j] of missing.entries()) {
      const id = -96500-index;
      await client.query(`INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,fecha,entrada_programada,salida_programada,
        entrada_real,salida_real,minutos_trabajados,estado_dia,fuente,observacion,id_usuario) OVERRIDING SYSTEM VALUE
        VALUES($1,$2,$3,$4,($4::date+$5::time) AT TIME ZONE 'America/Lima',($4::date+$6::time) AT TIME ZONE 'America/Lima',
          ($4::date+$5::time) AT TIME ZONE 'America/Lima',($4::date+$6::time) AT TIME ZONE 'America/Lima',
          greatest(0,extract(epoch FROM ($6::time-$5::time))/60-$7)::integer,'COMPLETO','MANUAL',
          'DOM_FINANZAS_FICTICIO: jornada sintética del mes completo; no es marcación real ni importación',$8)`,
        [id,j.colaborador,j.asignacion,j.fecha,j.entrada,j.salida,j.minutos_descanso,actor.id]);
      report.newJourneyIds.push(id);
    }
    await client.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [actor.auth_user_id]);
    await client.query('SET LOCAL ROLE authenticated');
    const period = (await client.query("SELECT f_post_tb_compensacion_periodo_abrir('2026-10-01'::date,$1,'America/Lima') AS v", [name])).rows[0].v;
    check('mes_ficticio_creado_por_rpc', period.creado === true && period.nombre === name);
    report.periodId = period.id;
    for (const id of ids) {
      const simulation = (await client.query('SELECT f_get_tb_compensacion_liquidacion_simular($1,$2) AS v',[period.id,id])).rows[0].v;
      if (!simulation.puede_calcular) {
        check('bloqueo_esperado_por_marcacion_'+id, simulation.bloqueos.length > 0 && simulation.bloqueos.every(b=>b.codigo === 'ASISTENCIA_MARCACION_INCOMPLETA'));
        report.blocked.push({ collaboratorId:id,codes:simulation.bloqueos.map(b=>b.codigo) });
        continue;
      }
      const row = (await client.query('SELECT f_post_tb_compensacion_liquidacion_calcular($1,$2,$3) AS v', [period.id, id, 'DOM_FINANZAS_FICTICIO: cálculo de prueba, no aprobar ni pagar'])).rows[0].v;
      check('calculada_' + id, row.estado_liquidacion === 'CALCULADA');
      report.rows.push({ id: row.id, collaboratorId: id, state: row.estado_liquidacion, total: Number(row.total_pagar) });
    }
    const financial = (await client.query('SELECT f_get_tb_compensacion_reporte_financiero($1) AS v', [period.id])).rows[0].v;
    check('tres_calculos_y_dos_bloqueos',report.rows.length===3 && report.blocked.length===2);
    check('reporte_contiene_solo_fichas_calculadas', financial.items.length === 3 && financial.items.every(row => ids.includes(Number(row.id_colaborador))));
    check('reporte_concilia_calculos', Math.abs(Number(financial.resumen.total_pagar) - report.rows.reduce((sum,row) => sum+row.total,0)) < 0.01);
    check('reporte_sin_pagos', Number(financial.resumen.total_pagado) === 0);
    const validation = (await client.query('SELECT f_get_tb_compensacion_cierre_prevalidar($1,true) AS v', [period.id])).rows[0].v;
    check('cierre_bloqueado_sin_aprobaciones_pagos', validation.puede_cerrar === false);
    report.closureBlocks = validation.bloqueos.map(b => ({ code: b.codigo, count: b.cantidad }));
    await client.query('RESET ROLE');
    check('usuarios_fichas_reglas_pagos_cierres_intactos', JSON.stringify(before) === JSON.stringify(await protectedState()));
    report.protectedHashes = before;
    report.targetFingerprint = saved.targetFingerprint;
    report.manifest = {};
    for (const [table, query, args] of [
      ['tb_compensacion_periodo','SELECT * FROM tb_compensacion_periodo WHERE id=$1',[period.id]],
      ['tb_compensacion_liquidacion','SELECT * FROM tb_compensacion_liquidacion WHERE id_periodo=$1 ORDER BY id',[period.id]],
      ['tb_compensacion_liquidacion_tramo','SELECT t.* FROM tb_compensacion_liquidacion_tramo t JOIN tb_compensacion_liquidacion l ON l.id=t.id_liquidacion WHERE l.id_periodo=$1 ORDER BY t.id',[period.id]],
      ['tb_compensacion_liquidacion_detalle','SELECT d.* FROM tb_compensacion_liquidacion_detalle d JOIN tb_compensacion_liquidacion l ON l.id=d.id_liquidacion WHERE l.id_periodo=$1 ORDER BY d.id',[period.id]],
      ['tb_asistencia_jornada','SELECT * FROM tb_asistencia_jornada WHERE id=ANY($1::bigint[]) ORDER BY id',[report.newJourneyIds]],
    ]) {
      const rows = (await client.query(query,args)).rows;
      report.manifest[table] = { ids: rows.map(row=>row.id),hash:hash(JSON.stringify(rows)) };
    }
    // Guardar manifiesto antes del COMMIT; si falla su escritura, se revierte.
    report.status = commit ? 'ready_to_commit' : 'validated_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    await client.query(commit ? 'COMMIT' : 'ROLLBACK');
    report.committed = commit;
    report.status = commit ? 'fixtures_committed' : 'validated_rolled_back';
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify({ ...report, artifacts: path.relative(root,dir) }));
  } catch (e) {
    await client.query('ROLLBACK').catch(() => {});
    report.status = report.committed ? 'committed_artifact_error' : 'failed_rolled_back';
    report.error = { code: e.code, message: e.message };
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.error(JSON.stringify(report)); process.exitCode = 1;
  } finally { await client.end(); }
})();
