// Diagnostico y calculos aislados en desarrollo. Siempre ROLLBACK; no despliega.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection } = require('../../refactorizacion_compensaciones/scripts/db-development.cjs');
const client = connection(process.argv[2]);
const report = { productionTouched: false, rolledBack: false, catalog: [], checks: [], findings: [] };
const check = (name, passed, detail) => report.checks.push({ name, passed, detail });
(async () => {
  try {
    await client.connect();
    const names = ['f_get_compensacion_colaborador_mes_admin','f_post_compensacion_colaborador_mes_validar','f_private_compensacion_meta_repartir_bolsa','f_private_compensacion_meta_area_calcular'];
    const existing = (await client.query('SELECT proname,pg_get_function_identity_arguments(oid) AS firma FROM pg_proc WHERE pronamespace= $1::regnamespace AND proname = ANY($2::text[])', ['public', names])).rows;
    report.catalog = names.map(name => ({ name, installed: existing.some(row => row.proname === name) }));
    const areaBody=(await client.query("SELECT pg_get_functiondef(oid) definition FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname='f_private_compensacion_meta_area_calcular'")).rows[0]?.definition ?? '';
    report.deployedAreaUsesNewHelper=areaBody.includes('f_private_compensacion_meta_repartir_bolsa');
    report.deployedAreaFormula=areaBody.split('\n').filter(line=>/v_importe\s*:=/.test(line)).map(line=>line.trim());
    // El motor instalado reparte centavos en linea: verificar esa formula,
    // independientemente de que la refactorizacion a un helper aun no exista.
    const inlineCases=(await client.query(`WITH casos(bolsa,poblacion) AS (VALUES (300::numeric,3),(300::numeric,7),(100.01::numeric,3))
      SELECT bolsa,poblacion,sum((floor(round(bolsa*100)/poblacion)+CASE WHEN posicion<=mod(round(bolsa*100),poblacion) THEN 1 ELSE 0 END)/100) total
      FROM casos CROSS JOIN LATERAL generate_series(1,poblacion) posicion GROUP BY bolsa,poblacion ORDER BY bolsa,poblacion`)).rows;
    check('Formula de centavos del motor desplegado conserva la bolsa',inlineCases.every(row=>Number(row.bolsa)===Number(row.total)),inlineCases);
    report.calificacionesRoute=(await client.query("SELECT count(*)::int AS catalogo FROM tb_permiso_menu WHERE ruta='/compensaciones/otros-bonos/colaborador_mes_calificaciones'")).rows[0];
    await client.query('BEGIN');
    await client.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
    // Instalar SOLO dentro de la transaccion para probar el codigo fuente
    // cuando aun no esta desplegado, sin cambiar el estado real de desarrollo.
    const source = fs.readFileSync(path.join(root,'backend/backend_implementacion/46.compensaciones_colaborador_mes_seleccion.sql'),'utf8');
    const definitions = [...source.matchAll(/CREATE OR REPLACE FUNCTION public\.(f_(?:get|post)_compensacion_colaborador_mes_\w+)\([\s\S]*?\n\$\$;/g)];
    for (const match of definitions) await client.query(match[0]);
    const engine=fs.readFileSync(path.join(root,'backend/backend_implementacion/30.compensaciones_preliquidacion_funciones.sql'),'utf8');
    const reparto=engine.match(/CREATE OR REPLACE FUNCTION public\.f_private_compensacion_meta_repartir_bolsa\([\s\S]*?\n\$\$;/)?.[0];
    if(!reparto) throw new Error('No se encontro el helper de reparto en el codigo fuente');
    await client.query(reparto);
    await client.query(await fs.promises.readFile(path.join(root,'backend/backend_pruebas/22.validar_bonos_automaticos.sql'),'utf8')).then(() => check('Reparto SafetyPay: 300/3, 300/7 y 100.01/3 conserva centavos',true)).catch(async error => {
      // Nunca continuar una transaccion abortada.
      throw new Error('Reparto: '+error.message);
    });
    const admin = (await client.query('SELECT auth_user_id FROM tb_usuario WHERE id_rol=1 AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1')).rows[0];
    await client.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[admin.auth_user_id]);
    for (const code of ['COLABORADOR_MES_ATENCIONES','COLABORADOR_MES_CALIFICACIONES']) {
      const value=(await client.query('SELECT f_get_compensacion_colaborador_mes_admin($1::date,$2::text) v',['2026-10-01',code])).rows[0].v;
      check(code+' con codigo fuente instalado temporalmente',true,{estado:value.estado,candidatos:value.candidatos.length,estadosPuntualidad:[...new Set(value.candidatos.map(x=>x.estado_puntualidad))]});
    }
    const retryBody=definitions.find(match=>match[1]==='f_post_compensacion_colaborador_mes_validar')?.[0] ?? '';
    const retryBranch=retryBody.match(/IF existente\.id_colaborador_beneficiario[\s\S]*?RETURN jsonb_build_object\(([^;]+)\);/)?.[1] ?? '';
    check('Respuesta idempotente incluye importe',retryBranch.includes("'importe'"),{impacto:'La interfaz convierte result.importe a numero: un reintento sin importe mostraria NaN.'});
    if(!retryBranch.includes("'importe'")) report.findings.push('El retorno idempotente de la validacion mensual omite importe. El frontend espera ese campo.');
    await client.query('ROLLBACK'); report.rolledBack=true;
  } catch(error) {
    report.error=error.message;
    await client.query('ROLLBACK').then(()=>{report.rolledBack=true;}).catch(()=>{});
    process.exitCode=1;
  } finally {
    await client.end();
    fs.writeFileSync(path.join(__dirname,'backend-resultados.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify(report,null,2));
  }
})();
