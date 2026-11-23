// Prueba aislada de la selección mensual y del reparto SafetyPay. Todos los
// CREATE FUNCTION y escenarios corren dentro de BEGIN/ROLLBACK por defecto.
const fs = require('node:fs');
const path = require('node:path');
const { Client } = require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const { root, connection, artifactDir, hash } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const client = connection('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const out = artifactDir('atc-bonos');
const doApply = process.argv.includes('--apply-development');
const report = { environment: 'development', rolledBack: false, checks: [], outputDir: out };
const record = (name, passed, details = undefined) => { report.checks.push({ name, passed, ...(details === undefined ? {} : { details }) }); if (!passed) throw new Error(`Fallo: ${name}`); };
function definition(file, name) {
  const text = fs.readFileSync(path.join(root, file), 'utf8');
  const start = text.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);
  if (start < 0) throw new Error(`No está la definición fuente: ${name}`);
  const end = text.indexOf('$$;', text.indexOf('AS $$', start));
  if (end < 0) throw new Error(`No se cerró la definición: ${name}`);
  return text.slice(start, end + 3);
}

(async () => {
  try {
    await client.connect();
    const target = client.connectionParameters;
    if (target.host !== 'aws-0-us-east-2.pooler.supabase.com' || !String(target.user).includes('ouehhtlrcvcixurgonrb')) throw new Error('Guard: destino no es el proyecto de desarrollo confirmado');
    report.target = { host: target.host, database: target.database, projectRefConfirmed: true };
    report.availablePayrollPeriods = (await client.query("SELECT periodo::text,estado_periodo FROM public.tb_compensacion_periodo ORDER BY periodo DESC LIMIT 6")).rows;
    const codePath = path.join(root, 'backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql');
    const sql46 = fs.readFileSync(codePath, 'utf8');
    const retryStart = sql46.indexOf("IF existente.id_colaborador_beneficiario=p_id_colaborador");
    const retryEnd = sql46.indexOf('END IF;', retryStart);
    const retry = sql46.slice(retryStart, retryEnd);
    record('Contrato de reintento devuelve el importe persistido antes de recalcular elegibilidad', retry.indexOf("'importe',existente.importe_aprobado") >= 0 && retryStart < sql46.indexOf('evaluacion:=public.f_get_compensacion_colaborador_mes_admin'), { incluyeImporte: retry.includes("'importe',existente.importe_aprobado"), idempotenciaAntesDeEvaluar: retryStart < sql46.indexOf('evaluacion:=public.f_get_compensacion_colaborador_mes_admin') });

    await client.query('BEGIN');
    await client.query("SELECT set_config('statement_timeout','25000',true),set_config('lock_timeout','1500',true)");
    for (const name of ['f_get_compensacion_colaborador_mes_admin','f_post_compensacion_colaborador_mes_validar']) {
      await client.query(definition('backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql', name));
    }
    await client.query(definition('backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql', 'f_private_compensacion_meta_repartir_bolsa'));
    await client.query(definition('backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql', 'f_private_compensacion_meta_area_calcular'));
    await client.query(fs.readFileSync(path.join(root, 'backend/backend_pruebas/22.validar_bonos_automaticos.sql'), 'utf8'));
    record('SQL 22 ejecutado realmente: reparto exacto 300/3, 300/7, 100.01/3 y población vacía', true);

    const admin = (await client.query("SELECT id,auth_user_id,email FROM public.tb_usuario WHERE id_rol=1 AND auth_user_id IS NOT NULL AND id_estado=(SELECT id FROM tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1) ORDER BY id LIMIT 1")).rows[0];
    if (!admin) throw new Error('No hay administrador activo enlazado a Auth para ejecutar la preselección de solo lectura');
    await client.query("SELECT set_config('request.jwt.claim.role','authenticated',true),set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [admin.auth_user_id, JSON.stringify({ role: 'authenticated', sub: admin.auth_user_id, email: admin.email })]);
    await client.query('SET LOCAL ROLE authenticated');
    const month = '2026-10-01';
    const installedMeta = (await client.query("SELECT pg_get_functiondef(oid) AS body FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname='f_private_compensacion_meta_evaluar'")).rows[0]?.body ?? '';
    report.metaSourceAttribution = { deployed: !!installedMeta, usesOriginalCreator: /c\.id_usuario\s*=\s*op\.id_usuario/i.test(installedMeta), incorrectlyUsesPaymentManager: /COALESCE\(op\.id_usuario_gestor\s*,\s*op\.id_usuario\)/i.test(installedMeta) };
    await client.query('RESET ROLE');
    report.safetypayPaidAttribution = (await client.query(`SELECT count(*)::int operations,
      count(*) FILTER(WHERE creator.id_rol=4)::int createdByAtc,
      count(*) FILTER(WHERE manager.id_rol=2)::int managedByPayments,
      round(coalesce(sum(greatest(op.monto_deposito_cliente,0)),0),2)::numeric totalAmount
      FROM public.tb_operacion_proceso op
      LEFT JOIN public.tb_usuario creator ON creator.id=op.id_usuario
      LEFT JOIN public.tb_usuario manager ON manager.id=op.id_usuario_gestor
      WHERE upper(btrim(coalesce(op.nombre_estado,'')))='PAGADO'
        AND upper(btrim(coalesce(op.tipo_servicio,'')))='EFECTIVIZACION'
        AND lower(btrim(coalesce(nullif(btrim(op.ruta_destino),''),op.ruta_origen,'')))='safetypay'
        AND (coalesce(op.fecha_pagado,op.fecha_deposito_cliente,op.fecha_registro) AT TIME ZONE 'America/Lima')::date
          BETWEEN date '2026-10-01' AND date '2026-10-31'
        AND NOT EXISTS(SELECT 1 FROM public.tb_operacion_proceso_eliminada e WHERE e.id_operacion_proceso=op.id)`)).rows[0];
    await client.query('SET LOCAL ROLE authenticated');
    const summaries = [];
    for (const code of ['COLABORADOR_MES_ATENCIONES', 'COLABORADOR_MES_CALIFICACIONES']) {
      const value = (await client.query('SELECT public.f_get_compensacion_colaborador_mes_admin($1::date,$2::text) AS value', [month, code])).rows[0].value;
      const candidates = value.candidatos || [];
      const summary = { code, state: value.estado, candidateCount: candidates.length,
        eligibleCount: candidates.filter(x => x.elegible).length,
        pendingAttendanceCount: candidates.filter(x => ['SIN_DATOS','REVISAR','SIN_TARIFA'].includes(x.estado_puntualidad)).length,
        requiresTieBreak: candidates.some(x => x.requiere_desempate),
        candidateAmounts: [...new Set(candidates.map(x => x.importe_referencia == null ? null : Number(x.importe_referencia)))],
        configuredAmount: value.importe_referencia == null ? null : Number(value.importe_referencia) };
      summaries.push(summary);
      record(`${code}: consulta administrativa funciona sin escribir eventos`, ['ASISTENCIA_PENDIENTE','SIN_CANDIDATOS','DESEMPATE_ADMINISTRATIVO','PRESELECCION_VALIDABLE'].includes(value.estado), summary);
    }
    report.monthlySelection = summaries;
    const pdfAmountExpected = [100, 100];
    report.pdfAmountComparison = summaries.map((x, i) => ({ code: x.code, expectedFromPdf: pdfAmountExpected[i], candidateTariffs: x.candidateAmounts, hasExpectedTariff: x.candidateAmounts.includes(pdfAmountExpected[i]) }));

    const period = (await client.query("SELECT id FROM public.tb_compensacion_periodo WHERE periodo=$1::date ORDER BY id DESC LIMIT 1", [month])).rows[0];
    if (period) {
      const candidates = (await client.query('SELECT id FROM public.tb_compensacion_colaborador c JOIN public.tb_compensacion_asignacion a ON a.id_colaborador=c.id JOIN tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))=\'ACTIVO\' WHERE a.fecha_inicio<=\'2026-10-31\' AND (a.fecha_fin IS NULL OR a.fecha_fin>=\'2026-10-01\') AND a.modalidad=\'PRESENCIAL\' AND a.id_cargo=(SELECT id FROM tb_compensacion_cargo WHERE codigo=\'ATENCION_CLIENTE\' LIMIT 1) GROUP BY c.id ORDER BY c.id')).rows;
      const totals = [];
      for (const row of candidates) {
        const value = (await client.query('SELECT public.f_private_compensacion_meta_area_calcular($1::bigint,$2::bigint) AS value', [Number(period.id), Number(row.id)])).rows[0].value;
        totals.push(...(value.detalles || []).map(x => Number(x.importe)));
      }
      report.metaArea = { periodFound: true, atcAssignmentsTested: candidates.length, individualAwards: totals.length,
        totalDistributed: Number(totals.reduce((sum, value) => sum + value, 0).toFixed(2)), amounts: totals.sort((a,b)=>a-b) };
      record('Meta área: cálculo económico evaluado con el helper de reparto vigente', true, report.metaArea);
    } else {
      report.metaArea = { periodFound: false, reason: 'No existe período 2026-10; no se crea ni aprueba uno para este test.' };
    }

    await client.query('RESET ROLE');
    const sites = (await client.query(`SELECT DISTINCT a.id_plan,a.id_sucursal FROM public.tb_compensacion_asignacion a
      JOIN public.tb_compensacion_colaborador c ON c.id=a.id_colaborador
      JOIN public.tb_estado e ON e.id=a.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE c.id_usuario IN(24,30) AND a.fecha_inicio<=date '2026-10-31'
        AND (a.fecha_fin IS NULL OR a.fecha_fin>=date '2026-10-01') ORDER BY a.id_plan,a.id_sucursal`)).rows;
    report.metaSede = [];
    for (const site of sites) {
      const value = (await client.query('SELECT public.f_private_compensacion_meta_evaluar($1::bigint,$2::bigint,$3::date) value', [Number(site.id_plan), Number(site.id_sucursal), month])).rows[0].value;
      report.metaSede.push({ siteId: Number(site.id_sucursal), target: value.valor_meta == null ? null : Number(value.valor_meta), accumulated: Number(value.acumulado || 0), operations: Number(value.operaciones || 0), percent: value.porcentaje == null ? null : Number(value.porcentaje) });
    }
    record('SafetyPay: fuente de metas y operaciones por sede consultada sin efectos laterales', true,
      { ...report.metaSourceAttribution, paidOperations: report.safetypayPaidAttribution.operations, createdByAtc: report.safetypayPaidAttribution.createdByAtc, managedByPayments: report.safetypayPaidAttribution.managedByPayments, sites: report.metaSede.length });

    await client.query('ROLLBACK');
    report.rolledBack = true;

    if (doApply) {
      await client.query('BEGIN');
      await client.query("SELECT set_config('statement_timeout','25000',true),set_config('lock_timeout','1500',true)");
      const deploy = [
        ['backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql','f_get_compensacion_colaborador_mes_admin'],
        ['backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql','f_post_compensacion_colaborador_mes_validar'],
        ['backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql','f_private_compensacion_meta_repartir_bolsa'],
        ['backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql','f_private_compensacion_meta_area_calcular'],
        ['backend/backend_implementacion/23.compensaciones_metas_excepciones_penalidades_funciones.sql','f_private_compensacion_meta_evaluar'],
      ];
      for (const [file,name] of deploy) await client.query(definition(file,name));
      await client.query('REVOKE ALL ON FUNCTION public.f_get_compensacion_colaborador_mes_admin(date,text) FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.f_get_compensacion_colaborador_mes_admin(date,text) TO authenticated;');
      await client.query('REVOKE ALL ON FUNCTION public.f_post_compensacion_colaborador_mes_validar(date,text,bigint,text) FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.f_post_compensacion_colaborador_mes_validar(date,text,bigint,text) TO authenticated;');
      await client.query('REVOKE ALL ON FUNCTION public.f_private_compensacion_meta_repartir_bolsa(numeric,integer,integer) FROM PUBLIC,anon,authenticated;');
      await client.query('REVOKE ALL ON FUNCTION public.f_private_compensacion_meta_area_calcular(bigint,bigint) FROM PUBLIC,anon,authenticated;');
      await client.query("NOTIFY pgrst,'reload schema'");
      await client.query('COMMIT');
      report.applied = true;
      await client.query('BEGIN');
      const deployedNames = (await client.query("SELECT proname,has_function_privilege('authenticated',oid,'EXECUTE') auth_execute FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[]) ORDER BY proname", [[
        'f_get_compensacion_colaborador_mes_admin','f_post_compensacion_colaborador_mes_validar',
        'f_private_compensacion_meta_repartir_bolsa','f_private_compensacion_meta_area_calcular'
      ]])).rows;
      record('Funciones ATC y reparto de Meta SafetyPay instalados', deployedNames.length === 4 && deployedNames.find(x => x.proname === 'f_get_compensacion_colaborador_mes_admin')?.auth_execute && deployedNames.find(x => x.proname === 'f_post_compensacion_colaborador_mes_validar')?.auth_execute, deployedNames);
      const activeAdmin = (await client.query("SELECT id,auth_user_id,email FROM public.tb_usuario WHERE id_rol=1 AND auth_user_id IS NOT NULL AND id_estado=(SELECT id FROM public.tb_estado WHERE upper(btrim(nombre))='ACTIVO' ORDER BY id LIMIT 1) ORDER BY id LIMIT 1")).rows[0];
      await client.query("SELECT set_config('request.jwt.claim.role','authenticated',true),set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [activeAdmin.auth_user_id, JSON.stringify({ role: 'authenticated', sub: activeAdmin.auth_user_id, email: activeAdmin.email })]);
      await client.query('SET LOCAL ROLE authenticated');
      const installedSelection = (await client.query("SELECT public.f_get_compensacion_colaborador_mes_admin('2026-10-01'::date,'COLABORADOR_MES_ATENCIONES') value")).rows[0].value;
      record('Consulta administrativa ejecutada contra función ya instalada', ['ASISTENCIA_PENDIENTE','SIN_CANDIDATOS','DESEMPATE_ADMINISTRATIVO','PRESELECCION_VALIDABLE'].includes(installedSelection.estado), { state: installedSelection.estado, candidateCount: (installedSelection.candidatos || []).length });
      await client.query('ROLLBACK');
      report.postApplyRollbackChecks = true;
    }
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    report.error = error.message;
    process.exitCode = 1;
  } finally {
    await client.end().catch(() => {});
    fs.writeFileSync(path.join(out, 'resultados.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify(report, null, 2));
  }
})();
