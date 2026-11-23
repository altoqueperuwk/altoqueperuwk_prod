// Solo lectura. Conciliación técnica; no certifica una nómina real.
const fs = require('node:fs');
const path = require('node:path');
const { connection, artifactDir } = require('./db-development.cjs');
const client = connection(process.argv[2]);
const report = { environment: 'development', readOnly: true, checks: [], periods: [] };
const cents = (value) => {
  if (value == null || !Number.isFinite(Number(value))) throw Error('Importe ausente o inválido');
  return Math.round(Number(value) * 100);
};
const check = (name, condition) => {
  report.checks.push({ name, passed: Boolean(condition) });
  if (!condition) throw Error(`No concilia: ${name}`);
};
(async () => {
  let dir;
  try {
    await client.connect();
    await client.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
    const periods = (await client.query(`SELECT id, nombre LIKE '[FICTICIO DOM]%' AS ficticio FROM tb_compensacion_periodo ORDER BY periodo`)).rows;
    const source = (await client.query(`SELECT l.id, l.id_periodo, l.id_colaborador, l.total_sueldo, l.total_bonos,
      l.total_comisiones, l.total_descuentos, l.total_pagar, l.total_pagado,
      coalesce((SELECT sum(CASE WHEN d.naturaleza_snapshot='DESCUENTO' THEN -d.importe ELSE d.importe END)
      FROM tb_compensacion_liquidacion_detalle d WHERE d.id_liquidacion=l.id),0) AS detalle_neto
      FROM tb_compensacion_liquidacion l WHERE l.estado_liquidacion NOT IN ('ANULADA','REEMPLAZADA')`)).rows;
    const actor = (await client.query(`SELECT auth_user_id FROM tb_usuario WHERE id_estado=1 AND auth_user_id IS NOT NULL
      AND (id_rol=1 OR coalesce(flag_super_admin,false)) ORDER BY id LIMIT 1`)).rows[0];
    if (!actor) throw Error('Sin administrador activo');
    await client.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [actor.auth_user_id]);
    await client.query('SET LOCAL ROLE authenticated');
    for (const p of periods) {
      const financial = (await client.query('SELECT f_get_tb_compensacion_reporte_financiero($1,NULL,NULL) AS v', [p.id])).rows[0].v;
      const branches = (await client.query('SELECT f_get_tb_compensacion_reporte_sedes($1,NULL) AS v', [p.id])).rows[0].v;
      // Solo los períodos abiertos se comparan con cálculos actuales; cierres requieren su snapshot.
      if (financial.fuente === 'CIERRE') {
        report.periods.push({ id: p.id, fixture: p.ficticio, source: financial.fuente, status: 'snapshot_requires_separate_audit' });
        continue;
      }
      const current = source.filter(x => x.id_periodo === p.id);
      check(`periodo_${p.id}_cantidad`, current.length === financial.items.length);
      for (const row of current) {
        check(`liquidacion_${row.id}_componentes`, cents(row.total_pagar) === cents(row.total_sueldo)+cents(row.total_bonos)+cents(row.total_comisiones)-cents(row.total_descuentos));
        check(`liquidacion_${row.id}_detalle`, cents(row.total_pagar) === cents(row.detalle_neto));
        const exported = financial.items.find(x => Number(x.id_colaborador) === Number(row.id_colaborador));
        check(`liquidacion_${row.id}_reporte`, exported && ['total_sueldo','total_bonos','total_comisiones','total_descuentos','total_pagar','total_pagado'].every(k => cents(exported[k]) === cents(row[k])));
        check(`liquidacion_${row.id}_saldo`, cents(exported.total_pendiente) === cents(row.total_pagar)-cents(row.total_pagado));
      }
      for (const key of ['total_pagar','total_pagado','total_pendiente']) {
        const total = financial.items.reduce((sum,x)=>sum+cents(x[key]),0);
        check(`periodo_${p.id}_${key}_resumen`, total === cents(financial.resumen[key]));
        check(`periodo_${p.id}_${key}_sedes`, total === branches.items.reduce((sum,x)=>sum+cents(x[key]),0));
      }
      report.periods.push({ id: p.id, fixture: p.ficticio, source: financial.fuente, rows: current.length,
        total: Number(financial.resumen.total_pagar), paid: Number(financial.resumen.total_pagado),
        pending: Number(financial.resumen.total_pendiente), status: 'reconciled' });
    }
    report.realPeriodsAvailable = periods.filter(p => !p.ficticio).length;
    report.realPayrollAcceptance = false;
    report.status = 'read_only_ok';
    await client.query('ROLLBACK');
    dir = artifactDir('FINANZAS-CONCILIACION');
    fs.writeFileSync(path.join(dir,'resultado.json'), JSON.stringify(report,null,2));
    console.log(JSON.stringify({status:report.status,checks:report.checks.length,periods:report.periods,realPeriodsAvailable:report.realPeriodsAvailable,artifact:dir}));
  } catch (e) {
    await client.query('ROLLBACK').catch(()=>{});
    dir = artifactDir('FINANZAS-CONCILIACION-ERROR');
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,status:'failed',code:e.code},null,2));
    console.error(JSON.stringify({status:'failed',code:e.code,message:e.message}));
    process.exitCode=1;
  } finally { await client.end(); }
})();
