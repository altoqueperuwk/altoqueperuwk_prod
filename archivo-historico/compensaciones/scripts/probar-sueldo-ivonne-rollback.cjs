// Prueba estrictamente transaccional: no deja datos financieros ni de asistencia.
// Usa la fuente aprobada existente de Ivonne, completa solo el contexto faltante
// dentro de BEGIN/ROLLBACK y prueba el contrato financiero instalado.
const { connection } = require('./db-development.cjs');
const fs = require('node:fs');
const path = require('node:path');
const client = connection(process.argv[2]);
const checks = [];
function check(name, condition) {
  if (!condition) throw new Error(name);
  checks.push(name);
}
const rpc = async (sql, args = []) => (await client.query(sql, args)).rows[0]?.value;
const actor = async (authId) => {
  await client.query('RESET ROLE');
  await client.query(`SELECT set_config('request.jwt.claim.sub',$1,true)`, [authId]);
  await client.query('SET LOCAL ROLE authenticated');
};
(async () => {
  await client.connect();
  try {
    await client.query('BEGIN');
    await client.query("SET LOCAL lock_timeout='5s'");
    await client.query('SET LOCAL jit=off');
    if (!process.argv.includes('--use-installed')) {
      // Ensaya la corrección SQL en esta misma transacción; ROLLBACK restaura la función instalada.
      const sourceSql = fs.readFileSync(path.resolve(__dirname,
        '../../backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql'), 'utf8');
      const functionStart = sourceSql.indexOf('CREATE OR REPLACE FUNCTION public.f_private_compensacion_liquidacion_simular(');
      const functionEnd = sourceSql.indexOf('$$;', functionStart) + 3;
      check('definicion_sql_localizada', functionStart >= 0 && functionEnd > functionStart);
      await client.query(sourceSql.slice(functionStart, functionEnd));
    }
    const identities = (await client.query(`SELECT id,username,id_rol,auth_user_id
      FROM tb_usuario WHERE id IN (1,20,24,30) AND id_estado=1 ORDER BY id`)).rows;
    check('actores_auth', identities.length === 4 && identities.every((v) => v.auth_user_id));
    const [adminB, adminA, atc, otherAtc] = identities;
    check('roles', adminA.id_rol === '1' && adminB.id_rol === '1' && atc.id_rol === '4' && otherAtc.id_rol === '4');
    const period = (await client.query(`SELECT id,estado_periodo FROM tb_compensacion_periodo
      WHERE periodo='2026-10-01'::date`)).rows[0];
    check('periodo_abierto', period?.estado_periodo === 'ABIERTO');
    const source = (await client.query(`SELECT id,importe_aprobado FROM tb_compensacion_evento
      WHERE id_colaborador_beneficiario=15 AND periodo_imputacion='2026-10-01'::date
        AND estado_evento='APROBADO' ORDER BY id`)).rows;
    check('fuente_aprobada', source.length === 1 && Number(source[0].importe_aprobado) === 12);
    const missing = (await client.query(`SELECT gs::date AS fecha
      FROM generate_series('2026-10-10'::date,'2026-10-31'::date,interval '1 day') gs
      WHERE extract(isodow FROM gs)::smallint=ANY(ARRAY[1,2,3,4,5,6]::smallint[])
        AND NOT EXISTS(SELECT 1 FROM tb_asistencia_jornada j WHERE j.id_colaborador=15 AND j.fecha=gs::date)
      ORDER BY gs`)).rows;
    check('jornadas_faltantes_acotadas', missing.length > 0 && missing.length < 25);
    for (const [index, row] of missing.entries()) {
      await client.query(`INSERT INTO tb_asistencia_jornada
        (id,id_colaborador,id_asignacion,fecha,entrada_programada,salida_programada,
         entrada_real,salida_real,estado_dia,fuente,observacion,id_usuario)
        OVERRIDING SYSTEM VALUE VALUES($1,15,15,$2,
         ($2::date+time '09:00') AT TIME ZONE 'America/Lima',
         ($2::date+time '18:00') AT TIME ZONE 'America/Lima',
         ($2::date+time '09:00') AT TIME ZONE 'America/Lima',
         ($2::date+time '18:00') AT TIME ZONE 'America/Lima',
         'COMPLETO','MANUAL','QA ROLLBACK: jornada sintética, no es asistencia real',20)`,
        [-95400 - index, row.fecha]);
    }
    const pending = (await client.query(`UPDATE tb_compensacion_evento
      SET estado_evento='RECHAZADO',descripcion=coalesce(descripcion,'') || ' [QA ROLLBACK: decisión transitoria]'
      WHERE id_colaborador_beneficiario=15 AND periodo_imputacion='2026-10-01'::date
        AND estado_evento='PENDIENTE' RETURNING id`)).rows;
    check('pendientes_transitorios_acotados', pending.length > 0 && pending.length < 20);
    await actor(adminA.auth_user_id);
    const simulation = await rpc('SELECT f_get_tb_compensacion_liquidacion_simular($1,15) value', [period.id]);
    check('simulacion_sin_bloqueos', simulation?.puede_calcular === true && simulation.bloqueos.length === 0);
    const sourceLines = simulation.detalles.filter((line) => line.clave_origen === `EVENTO:${source[0].id}`);
    check('bono_fuente_una_vez', sourceLines.length === 1 && Number(sourceLines[0].importe) === 12);
    const calculation = await rpc(`SELECT f_post_tb_compensacion_liquidacion_calcular($1,15,'QA ROLLBACK ATC Ivonne') value`, [period.id]);
    check('calculo_persistido_en_transaccion', calculation?.estado_liquidacion === 'CALCULADA');
    const salaryResult = await rpc('SELECT f_get_tb_compensacion_liquidacion(p_id_periodo=>$1,p_id_colaborador=>15) value', [period.id]);
    check('liquidacion_consultable', Array.isArray(salaryResult?.items) && salaryResult.items.length === 1);
    const salary = salaryResult.items[0];
    check('total_simulacion_concilia', Math.round(Number(salary.total_pagar) * 100) === Math.round(Number(simulation.total_pagar) * 100));
    await client.query('RESET ROLE');
    const detailCheck = (await client.query(`SELECT
      count(*) FILTER(WHERE clave_origen=$2) AS fuentes,
      count(*) FILTER(WHERE concepto_codigo_snapshot='BONO_PUNTUALIDAD' AND id_tramo IS NOT NULL) AS puntualidad_con_tramo,
      coalesce(sum(CASE WHEN naturaleza_snapshot='DESCUENTO' THEN -importe ELSE importe END),0) AS total
      FROM tb_compensacion_liquidacion_detalle WHERE id_liquidacion=$1`,
      [salary.id, `EVENTO:${source[0].id}`])).rows[0];
    check('fuente_persistida_una_vez', Number(detailCheck.fuentes) === 1);
    check('puntualidad_persistida_con_tramo', Number(detailCheck.puntualidad_con_tramo) === 1);
    check('detalle_centavos_concilia', Math.round(Number(detailCheck.total) * 100) === Math.round(Number(salary.total_pagar) * 100));
    await actor(adminA.auth_user_id);
    await client.query('SAVEPOINT qa_self_approval');
    let rejected = false;
    try { await rpc(`SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'QA autoaprobación') value`, [salary.id]); }
    catch (_) { rejected = true; }
    await client.query('ROLLBACK TO SAVEPOINT qa_self_approval');
    check('autoaprobacion_denegada', rejected);
    await actor(adminB.auth_user_id);
    const approval = await rpc(`SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'QA aprobación por segundo administrador') value`, [salary.id]);
    check('aprobacion_otro_actor', approval?.estado_liquidacion === 'APROBADA');
    await actor(atc.auth_user_id);
    const personal = (await rpc('SELECT f_get_tb_compensacion_liquidacion(p_id_periodo=>$1,p_id_colaborador=>15) value', [period.id])).items[0];
    check('atc_consulta_sueldo_propio', personal?.id === salary.id);
    await client.query('SAVEPOINT qa_atc_approval');
    let atcApprovalDenied = false;
    try { await rpc(`SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'QA ATC denegado') value`, [salary.id]); }
    catch (_) { atcApprovalDenied = true; }
    await client.query('ROLLBACK TO SAVEPOINT qa_atc_approval');
    check('atc_aprobacion_denegada', atcApprovalDenied);
    await client.query('SAVEPOINT qa_atc_payment');
    let atcPaymentDenied = false;
    try { await rpc(`SELECT f_post_tb_compensacion_pago($1,'TOTAL',1,now(),'QA_ATC_NEGADO','TRANSFERENCIA',NULL,'QA') value`, [salary.id]); }
    catch (_) { atcPaymentDenied = true; }
    await client.query('ROLLBACK TO SAVEPOINT qa_atc_payment');
    check('atc_pago_denegado', atcPaymentDenied);
    await actor(adminA.auth_user_id);
    const amount = Number(salary.total_pagar);
    const payment = await rpc(`SELECT f_post_tb_compensacion_pago($1,'TOTAL',$2,now(),$3,'TRANSFERENCIA',NULL,'QA ROLLBACK ATC Ivonne') value`,
      [salary.id, amount, `QA_IVONNE_ROLLBACK_${salary.id}`]);
    check('pago_completo', Math.round(Number(payment?.resumen?.pagado_acumulado) * 100) === Math.round(amount * 100));
    await actor(atc.auth_user_id);
    const ownPayments = await rpc('SELECT f_get_tb_compensacion_pago($1) value', [salary.id]);
    check('atc_ve_pago_propio', ownPayments.movimientos.length === 1);
    await actor(otherAtc.auth_user_id);
    const foreignSalary = await rpc('SELECT f_get_tb_compensacion_liquidacion(p_id=>$1) value', [salary.id]);
    check('otra_atc_no_lista_sueldo', foreignSalary.items.length === 0);
    await client.query('SAVEPOINT qa_foreign_payment');
    let foreignPaymentDenied = false;
    try { await rpc('SELECT f_get_tb_compensacion_pago($1) value', [salary.id]); }
    catch (_) { foreignPaymentDenied = true; }
    await client.query('ROLLBACK TO SAVEPOINT qa_foreign_payment');
    check('otra_atc_no_ve_pagos', foreignPaymentDenied);
    await actor(adminA.auth_user_id);
    const reversed = await rpc(`SELECT f_post_tb_compensacion_pago_reversar($1,$2,'QA ROLLBACK ATC Ivonne') value`,
      [payment.id_pago, `QA_IVONNE_REVERSA_ROLLBACK_${salary.id}`]);
    check('reversa_vinculada', reversed?.id_pago_origen === payment.id_pago);
    const final = await rpc('SELECT f_get_tb_compensacion_pago($1) value', [salary.id]);
    check('saldo_reabierto', Number(final.resumen.pagado_acumulado) === 0 && final.movimientos.length === 2);
    console.log(JSON.stringify({status:'PASS_ROLLED_BACK',periodId:period.id,collaboratorId:15,
      sourceEventId:source[0].id,sourceAmount:Number(source[0].importe_aprobado),
      salaryId:salary.id,totalPayable:amount,missingAttendanceRows:missing.length,
      transientPendingEvents:pending.length,checks},null,2));
  } finally {
    await client.query('ROLLBACK').catch(() => {});
    await client.end();
  }
})().catch((error) => { console.error(JSON.stringify({status:'FAILED_ROLLED_BACK',checks,error:error.message})); process.exitCode = 1; });
