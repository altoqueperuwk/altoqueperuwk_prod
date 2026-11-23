// Selectivo y exclusivo de desarrollo. Pruebas siempre revertidas.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const client = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const file = '27.compensaciones_evidencias_funciones.sql';
const names = ['f_private_compensacion_evento_tarifa_registro', 'f_post_tb_compensacion_evento', 'f_post_tb_compensacion_evento_resolver'];
const source = fs.readFileSync(path.join(root, 'backend/backend_implementacion', file), 'utf8').replace(/\r\n/g, '\n');
const extract = name => { const i = source.indexOf(`CREATE OR REPLACE FUNCTION public.${name}(`); const b = source.indexOf('AS $$', i); const e = source.indexOf('$$;', b + 5); if (i < 0 || b < i || e < b) throw Error('Definicion faltante'); return source.slice(i, e + 3); };
const normalize = text => text.match(/AS\s+(\$[A-Za-z_]*\$)([\s\S]*?)\1/)[2].replace(/--[^\n]*/g, '').replace(/\s+/g, ' ').trim();
function previous(sql, name) {
    if (name === names[1]) return sql.replace('  v_tarifa_registro jsonb;\n', '')
        .replace(/  -- Sin tarifa[^\n]*\n  IF p_id_colaborador_beneficiario[\s\S]*?\n  END IF;\n\n/, '')
        .replace(', criterios_validacion_snapshot\n', '\n')
        .replace(", COALESCE(v_tarifa_registro, '{}'::jsonb)", '');
    if (name === names[2]) {
        const i = sql.indexOf("    IF v_evento.criterios_validacion_snapshot ->> 'politica_tarifa' = 'REGISTRO_V1' THEN");
        const legacy = sql.indexOf('      -- Compatibilidad explicita:', i);
        const start = sql.indexOf('\n', legacy) + 1;
        const end = sql.indexOf('    END IF;\n\n    IF v_regla.id IS NULL THEN', start);
        if (i < 0 || legacy < i || end < start) throw Error('No se pudo reconstruir baseline');
        return (sql.slice(0, i) + sql.slice(start, end) + sql.slice(end + '    END IF;'.length))
            .replace('v_snapshot := v_evento.criterios_validacion_snapshot || jsonb_build_object(', 'v_snapshot := jsonb_build_object(');
    }
    return sql;
}
async function run() {
    const dir = artifactDir('CONFIG-SIMPLE-02');
    const report = { applied: false, environment: 'development', checks: [], changes: [], artifacts: path.relative(root, dir) };
    let tx = false;
    const check = (name, value) => { if (!value) throw Error('Caso fallido: ' + name); report.checks.push(name); };
    try {
        await client.connect(); await client.query('BEGIN'); tx = true;
        await client.query("SET LOCAL lock_timeout='5s'");
        const baseline = (await client.query("SELECT proname,pg_get_function_identity_arguments(oid) AS signature,pg_get_functiondef(oid) AS definition,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])", [names])).rows;
        fs.writeFileSync(path.join(dir, 'baseline.json'), JSON.stringify(baseline, null, 2));
        fs.writeFileSync(path.join(dir, 'rollback.sql'), 'BEGIN;\n' + baseline.map(x => x.definition).join('\n') + (!baseline.some(x => x.proname === names[0]) ? '\nDROP FUNCTION IF EXISTS public.' + names[0] + '(bigint,bigint,timestamptz);' : '') + '\nCOMMIT;');
        for (const name of names) {
            const ddl = extract(name), current = baseline.filter(x => x.proname === name);
            if (current.length > 1 || (name !== names[0] && !current.length)) throw Error('Contrato ausente o ambiguo: ' + name);
            if (current.length && normalize(current[0].definition) !== normalize(ddl) && normalize(current[0].definition) !== normalize(previous(ddl, name))) throw Error('Diferencia ajena al bloque: ' + name);
            await client.query(ddl); report.changes.push({ file, name, sha256: hash(ddl) });
        }
        await client.query(`REVOKE ALL ON FUNCTION public.${names[0]}(bigint,bigint,timestamptz) FROM PUBLIC,anon,authenticated`);
        for (const role of ['anon', 'authenticated']) {
            const permission = (await client.query("SELECT has_function_privilege($1,$2,'EXECUTE') AS v", [role, `public.${names[0]}(bigint,bigint,timestamptz)`])).rows[0].v;
            check('helper_privado_' + role, !permission);
        }
        for (const row of baseline.filter(x => x.proname !== names[0])) {
            const after = (await client.query("SELECT pg_get_function_identity_arguments(oid) AS signature,proacl::text AS acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1", [row.proname])).rows[0];
            check('contrato_' + row.proname, after.signature === row.signature && after.acl === row.acl);
        }
        report.checks.push(...await require('./pruebas-configuracion-simple-02.cjs')(client));
        await client.query("NOTIFY pgrst,'reload schema'");
        await client.query(apply ? 'COMMIT' : 'ROLLBACK'); tx = false;
        report.applied = apply; report.status = apply ? 'committed' : 'validated_rolled_back';
        fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
        console.log(JSON.stringify({ status: report.status, checks: report.checks.length, artifacts: report.artifacts }));
    } catch (e) {
        if (tx) await client.query('ROLLBACK').catch(() => {});
        report.status = 'failed_rolled_back'; report.error = { code: e.code, message: e.message };
        fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
        console.error(JSON.stringify({ status: report.status, message: e.message })); process.exitCode = 1;
    } finally { await client.end(); }
}
run();
