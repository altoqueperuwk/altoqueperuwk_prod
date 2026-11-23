// Despliegue selectivo en desarrollo. Nunca ejecuta semillas o scripts completos.
// node aplicar-configuracion-simple-01.cjs <ruta_pg> [--apply-development]
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const client = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const name = 'f_post_compensacion_parametros_guardar';
const signature = 'bigint,jsonb';
const file = '22.compensaciones_matriz_funciones.sql';
const source = fs.readFileSync(path.join(root, 'backend/backend_implementacion', file), 'utf8');
const start = source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`);
const body = source.indexOf('AS $$', start);
const end = source.indexOf('$$;', body + 5);
if (start < 0 || body < start || end < body) throw new Error('Definicion incompleta');
const ddl = source.slice(start, end + 3);
const normalize = s => s.match(/AS\s+\$\$([\s\S]*?)\$\$/)[1].replace(/\s+/g, ' ').trim();
async function run() {
    let tx = false;
    const dir = artifactDir('CONFIG-SIMPLE-01');
    const report = { environment: 'development', applied: false, checks: [], sha256: hash(ddl), artifacts: path.relative(root, dir) };
    const check = (label, condition) => { if (!condition) throw new Error('Caso fallido: ' + label); report.checks.push(label); };
    try {
        await client.connect();
        await client.query('BEGIN'); tx = true;
        await client.query("SET LOCAL lock_timeout = '5s'");
        const baseline = (await client.query("SELECT pg_get_functiondef(oid) AS definition, proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1", [name])).rows;
        if (baseline.length > 1 || baseline.length && normalize(baseline[0].definition) !== normalize(ddl)) throw new Error('Funcion existente diferente; revisar antes de reemplazar');
        fs.writeFileSync(path.join(dir, 'baseline.json'), JSON.stringify(baseline, null, 2));
        fs.writeFileSync(path.join(dir, 'rollback.sql'), 'BEGIN;\n' + (baseline.length ? baseline[0].definition : `DROP FUNCTION IF EXISTS public.${name}(${signature});`) + '\nCOMMIT;\n');
        await client.query(ddl);
        await client.query(`REVOKE ALL ON FUNCTION public.${name}(${signature}) FROM PUBLIC, anon`);
        await client.query(`GRANT EXECUTE ON FUNCTION public.${name}(${signature}) TO authenticated`);
        for (const [role, expected] of [['anon', false], ['authenticated', true]]) {
            const allowed = (await client.query('SELECT has_function_privilege($1,$2,\'EXECUTE\') AS v', [role, `public.${name}(${signature})`])).rows[0].v;
            check('acl_' + role, allowed === expected);
        }
        const actor = (await client.query("SELECT auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND auth_user_id IS NOT NULL AND (id_rol=1 OR flag_super_admin) ORDER BY u.id LIMIT 1")).rows[0];
        if (!actor) throw new Error('Falta administrador autenticable');
        await client.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [actor.auth_user_id]);
        const version = (await client.query("SELECT v.id FROM tb_compensacion_plan_version v JOIN tb_compensacion_plan p ON p.id=v.id_plan WHERE p.codigo='PLAN_COMPENSACIONES_GENERAL' AND v.estado_version='BORRADOR' ORDER BY v.id")).rows;
        if (version.length !== 1) throw new Error('Se requiere un borrador de negocio no ambiguo para pruebas');
        const id = version[0].id;
        const rule = (await client.query("SELECT id,CASE WHEN tipo_calculo='PORCENTAJE' THEN porcentaje ELSE monto END AS value FROM tb_compensacion_regla WHERE id_plan_version=$1 AND tipo_calculo<>'FORMULA' AND COALESCE(configuracion->>'metodo_extra','')<>'RECARGO_TRAMOS' AND COALESCE(monto,porcentaje) IS NOT NULL ORDER BY id LIMIT 1", [id])).rows[0];
        const goal = (await client.query('SELECT id,valor_meta AS value FROM tb_compensacion_meta_sede WHERE id_plan_version=$1 ORDER BY id LIMIT 1', [id])).rows[0];
        if (!rule || !goal) throw new Error('Faltan parametros para comprobar atomicidad');
        const save = changes => client.query(`SELECT public.${name}($1,$2::jsonb) AS v`, [id, JSON.stringify(changes)]);
        const item = (row, type, value) => ({ tipo: type, id: row.id, anterior: String(row.value), valor: String(value) });
        const fail = async (label, changes) => {
            await client.query('SAVEPOINT invalid_case');
            let failed = false;
            try { await save(changes); } catch { failed = true; }
            await client.query('ROLLBACK TO SAVEPOINT invalid_case');
            await client.query('RELEASE SAVEPOINT invalid_case');
            check(label, failed);
        };
        check('sin_cambios', (await save([])).rows[0].v.parametros_guardados === 0);
        check('mismo_valor', (await save([item(rule, 'REGLA', rule.value)])).rows[0].v.parametros_guardados === 0);
        await fail('duplicados', [item(rule, 'REGLA', 1), item(rule, 'REGLA', 2)]);
        await fail('importe_negativo', [item(rule, 'REGLA', '-1')]);
        await fail('conflicto_anterior', [{ ...item(rule, 'REGLA', 1), anterior: String(Number(rule.value) + 1000) }]);
        await fail('campo_no_permitido', [{ ...item(rule, 'JSON', 1) }]);
        await fail('reversion_total', [item(goal, 'META', Number(goal.value) + 1), { tipo: 'REGLA', id: 9223372036854775807n.toString(), anterior: '1', valor: '2' }]);
        check('meta_conservada_tras_error', String((await client.query('SELECT valor_meta AS v FROM tb_compensacion_meta_sede WHERE id=$1', [goal.id])).rows[0].v) === String(goal.value));
        await client.query('SAVEPOINT successful_case');
        check('guardado_multiple', (await save([item(goal, 'META', Number(goal.value) + 1), item(rule, 'REGLA', Number(rule.value) + 1)])).rows[0].v.parametros_guardados === 2);
        await client.query('ROLLBACK TO SAVEPOINT successful_case');
        await client.query('RELEASE SAVEPOINT successful_case');
        await client.query("SELECT set_config('request.jwt.claim.sub','',true)");
        await fail('sin_autenticacion', []);
        // Las pruebas de datos siempre se revierten antes del commit del DDL.
        await client.query("NOTIFY pgrst, 'reload schema'");
        await client.query(apply ? 'COMMIT' : 'ROLLBACK'); tx = false;
        report.applied = apply; report.status = apply ? 'committed' : 'validated_rolled_back';
        fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
        console.log(JSON.stringify({ status: report.status, checks: report.checks.length, artifacts: report.artifacts }));
    } catch (error) {
        if (tx) await client.query('ROLLBACK').catch(() => {});
        report.status = 'failed_rolled_back'; report.error = { code: error.code, message: error.message };
        fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
        console.error(JSON.stringify({ status: report.status, message: error.message })); process.exitCode = 1;
    } finally { await client.end(); }
}
run();
