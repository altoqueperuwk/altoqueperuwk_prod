// Registro real por RPC/rol authenticated en desarrollo. Datos siempre con ROLLBACK.
// --with-fix prueba SQL114 temporalmente; --apply-fix instala solo sus dos funciones tras las pruebas.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { connection, artifactDir } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c = connection(process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const routes = ['/compensaciones/mal-flujo-safetypay', '/compensaciones/conversacion-al-aire', '/compensaciones/error-registro-codigo'];
const cases = [
    { name: 'SafetyPay: monto/código', route: routes[0], code: 'ATC_MAL_FLUJO', motive: 'Observaciones: Monto vacío/erróneo; Código vacío' },
    { name: 'Conversación: abandono', route: routes[1], code: 'ATC_ABANDONO_CHAT', motive: 'Hallazgo: Abandono de chat\nObservaciones: Demora (+20 min); Chat desatendido' },
    { name: 'Conversación: proceso', route: routes[1], code: 'ATC_PROCESO_AIRE', motive: 'Hallazgo: Proceso al aire\nObservaciones: Cuenta incompleta' },
    { name: 'Registro: datos', route: routes[2], code: 'ATC_ERROR_DATOS', motive: 'Hallazgo: Error de datos\nTipo de error: DNI incorrecto' },
    { name: 'Registro: manual', route: routes[2], code: 'ATC_ERROR_REGISTRO', motive: 'Hallazgo: Error Registro Manual\nTipo de error: Nombre incorrecto' },
    { name: 'Registro: códigos', route: routes[2], code: 'ATC_ERROR_REGISTRO', motive: 'Hallazgo: Error de Códigos\nTipo de error: Código de comunidad incorrecto' },
];
const prefix = `QA_HALLAZGOS_${crypto.randomUUID()}:`;
const checks = [];
const ids = [];
const fixFile = 'backend/backend_implementacion/114.compensaciones_hallazgos_registro_reintento.sql';
const fixSource = fs.readFileSync(fixFile, 'utf8').replaceAll('\r\n', '\n');
const fixSql = fixSource.replace(/^BEGIN;\s*$/gm, '').replace(/^COMMIT;\s*$/gm, '');
const patchMode = process.argv.includes('--with-fix') || process.argv.includes('--apply-fix');
const extract = s => [...s.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)\([\s\S]*?AS (\$[a-zA-Z_]*\$)([\s\S]*?)\2\s*;/g)].map(m => ({ name: m[1], body: m[3].trim() }));
const claim = sub => c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [sub, JSON.stringify({ sub, role: 'authenticated' })]);
async function rpc(sql, args = []) {
    await c.query('SET LOCAL ROLE authenticated');
    try { return (await c.query(sql, args)).rows[0]?.v; }
    finally { await c.query('RESET ROLE').catch(() => {}); }
}
async function check(name, fn) {
    await c.query('SAVEPOINT test_case');
    try { await fn(); checks.push({ name, passed: true }); }
    catch (e) { checks.push({ name, passed: false, error: e.message }); }
    finally { await c.query('ROLLBACK TO SAVEPOINT test_case'); await c.query('RESET ROLE'); }
}
async function denied(sql, args, pattern) {
    await c.query('SAVEPOINT denied');
    let error;
    try { await rpc(sql, args); } catch (e) { error = e; }
    finally { await c.query('ROLLBACK TO SAVEPOINT denied'); await c.query('RESET ROLE'); }
    assert.ok(error, 'Debe denegar la solicitud');
    if (pattern) assert.match(error.message, pattern);
}
const createSql = 'SELECT f_post_compensacion_caza_errores($1::text,$2::bigint,$3::bigint,$4::bigint,$5::timestamptz,$6::text,$7::text,$8::jsonb,$9::jsonb,$10::text) v';
const sendSql = 'SELECT f_post_compensacion_caza_errores_enviar($1::text,$2::bigint) v';
async function run() {
    await c.connect();
    const artifact = artifactDir('hallazgos-registro');
    let rolledBack = false;
    try {
        assert.equal((await c.query('SELECT system_identifier::text id FROM pg_control_system()')).rows[0].id, '7666007964130682852');
        const expected = extract(fixSource);
        const previous = (await c.query("SELECT proname AS name,prosrc AS body,pg_get_functiondef(p.oid) AS definition,proacl::text AS acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND proname=ANY($1::text[])", [expected.map(f => f.name)])).rows;
        assert.equal(previous.length, 2);
        const known = [fs.readFileSync('backend/backend_implementacion/113.compensaciones_hallazgos_rutas_directas.sql', 'utf8'), fixSource].flatMap(s => extract(s.replaceAll('\r\n', '\n')));
        for (const f of previous) assert.ok(known.some(k => k.name === f.name && k.body === f.body.trim().replaceAll('\r\n', '\n')), 'Versión instalada inesperada: ' + f.name);
        fs.writeFileSync(path.join(artifact, 'definiciones-previas.json'), JSON.stringify(previous, null, 2));
        await c.query('BEGIN');
        if (patchMode) await c.query(fixSql);
        const manager = (await c.query("SELECT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false) AND u.auth_user_id IS NOT NULL AND (SELECT count(DISTINCT pm.ruta) FROM tb_permiso_usuario pu JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu JOIN tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO' WHERE pu.id_usuario=u.id AND pm.ruta=ANY($1::text[]))=3 ORDER BY u.id LIMIT 1", [routes])).rows[0];
        assert.ok(manager, 'Falta jefe activo con los tres permisos');
        await claim(manager.auth_user_id);
        const today = (await c.query("SELECT (now() AT TIME ZONE 'America/Lima')::date::text d,now()::text t")).rows[0];
        const initial = await rpc('SELECT f_get_tb_compensacion_incidencia_catalogo(NULL::bigint,$1::date) v', [today.d]);
        const atcIds = (await c.query('SELECT c.id FROM tb_compensacion_colaborador c JOIN tb_usuario u ON u.id=c.id_usuario WHERE u.id_rol=4 AND c.id=ANY($1::bigint[])', [initial.responsables.map(p => p.id)])).rows.map(p => String(p.id));
        const responsible = initial.responsables?.find(p => atcIds.includes(String(p.id)));
        assert.ok(responsible, 'Sin ATC elegible en equipo vigente');
        const catalog = await rpc('SELECT f_get_tb_compensacion_incidencia_catalogo($1::bigint,$2::date) v', [responsible.id, today.d]);
        const type = catalog.tipos.find(t => t.codigo === 'AUDITORIA_ACTIVA');
        assert.ok(type, 'Auditoría no habilitada');
        const client = (await c.query("SELECT c.id,c.numero_documento FROM tb_cliente c JOIN tb_estado e ON e.id=c.id_estado WHERE upper(btrim(e.nombre))='ACTIVO' AND c.numero_documento ~ '^[0-9]{8}$' ORDER BY c.id LIMIT 1")).rows[0];
        assert.ok(client, 'Sin cliente activo para referencia de prueba');
        const refs = JSON.stringify([{ tipo_referencia: 'CLIENTE', id_cliente: client.id, identificador_externo: client.numero_documento, datos_snapshot: { documento: client.numero_documento } }]);
        function params(test, changes = {}) {
            const p = { route: test.route, type: type.id, penalty: catalog.penalidades.find(p => p.codigo === test.code)?.id, responsible: responsible.id, date: today.t, motive: test.motive + '\nNotas: PRUEBA AUTOMATIZADA CON ROLLBACK', title: 'PRUEBA QA ' + test.name, evidence: '[]', refs, key: prefix + test.name, ...changes };
            assert.ok(p.penalty, `Concepto ${test.code} no habilitado`);
            return [p.route, p.type, p.penalty, p.responsible, p.date, p.motive, p.title, p.evidence, p.refs, p.key];
        }
        for (const test of cases) {
            await check(test.name + ': guardar, consultar y enviar sin evidencia', async () => {
                const args = params(test);
                const created = await rpc(createSql, args);
                assert.ok(created?.id, 'Sin ID de alta'); ids.push(created.id);
                const event = (await c.query('SELECT * FROM tb_compensacion_evento WHERE id=$1', [created.id])).rows[0];
                assert.equal(event.estado_evento, 'BORRADOR');
                assert.equal(String(event.id_usuario_registra), String(manager.id));
                assert.equal(String(event.id_colaborador_responsable), String(responsible.id));
                assert.equal(event.datos.codigo_concepto, test.code);
                assert.equal(event.datos.ruta_captura, test.route);
                assert.equal(String(event.id_colaborador_beneficiario), String(initial.reportantes[0].id));
                assert.equal(event.descripcion, args[5]); assert.deepEqual(event.evidencia, []);
                assert.equal(Number(event.datos.penalidad_tipo_snapshot.monto_bono_reportante), 0);
                const duplicate = await rpc(createSql, args);
                assert.equal(String(duplicate.id), String(created.id));
                const linked = (await c.query("SELECT e.* FROM tb_compensacion_caza_errores_vinculo v JOIN tb_compensacion_evento e ON e.id=v.id_evento_consecuencia WHERE v.id_evento_origen=$1 AND v.tipo_consecuencia='COMISION_JEFE'", [created.id])).rows;
                assert.equal(linked.length, 1, 'Debe existir una única comisión Jefe'); ids.push(linked[0].id);
                assert.equal(linked[0].estado_evento, 'BORRADOR');
                assert.notEqual(String(linked[0].id_colaborador_beneficiario), String(responsible.id));
                assert.equal(String(linked[0].id_colaborador_beneficiario), String(initial.reportantes[0].id));
                assert.equal(Number(linked[0].datos.penalidad_tipo_snapshot.monto_bono_reportante), Number(catalog.penalidades.find(p => p.codigo === test.code).monto_bono_reportante));
                const sent = await rpc(sendSql, [test.route, created.id]);
                assert.equal(sent.estado_evento, 'PENDIENTE');
                const states = (await c.query('SELECT estado_evento,importe_aprobado FROM tb_compensacion_evento WHERE id=ANY($1::bigint[])', [[created.id, linked[0].id]])).rows;
                assert.ok(states.every(s => s.estado_evento === 'PENDIENTE' && (s.importe_aprobado === null || Number(s.importe_aprobado) === 0)));
                const list = await rpc("SELECT f_get_tb_compensacion_incidencia(p_id=>$1::bigint,p_bandeja=>'ENVIADOS') v", [created.id]);
                assert.ok(list.items.some(e => String(e.id) === String(created.id)), 'El registro enviado no aparece en bandeja propia');
                await denied(sendSql, [routes[(routes.indexOf(test.route) + 1) % 3], created.id], /concepto|opcion|hallazgo|borrador/i);
            });
        }
        await check('Concepto de otra ruta, cliente inválido y responsable propio bloqueados', async () => {
            await denied(createSql, params(cases[0], { route: routes[2] }), /concepto/i);
            await denied(createSql, params(cases[0], { refs: '[]' }), /DNI|cliente/i);
            const own = initial.reportantes?.[0]; assert.ok(own);
            await denied(createSql, params(cases[0], { responsible: own.id }), /colaborador|sede/i);
        });
        await check('Sin permiso específico de SafetyPay no se puede registrar aunque existan otros accesos', async () => {
            await c.query("UPDATE tb_permiso_usuario SET id_estado=(SELECT id FROM tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1) WHERE id_usuario=$1 AND id_permiso_menu IN(SELECT id FROM tb_permiso_menu WHERE ruta=$2)", [manager.id, routes[0]]);
            await denied(createSql, params(cases[0]), /permiso/i);
        });
        await check('Un usuario ATC no puede usar la captura exclusiva de Jefatura', async () => {
            const user = (await c.query('SELECT u.auth_user_id FROM tb_compensacion_colaborador co JOIN tb_usuario u ON u.id=co.id_usuario WHERE co.id=$1', [responsible.id])).rows[0];
            assert.ok(user?.auth_user_id);
            await claim(user.auth_user_id);
            await denied(createSql, params(cases[0]));
        });
        await check('Reintentar envío no duplica ni rechaza un registro ya enviado', async () => {
            const created = await rpc(createSql, params(cases[0], { key: prefix + 'retry' })); ids.push(created.id);
            await rpc(sendSql, [routes[0], created.id]);
            const again = await rpc(sendSql, [routes[0], created.id]);
            assert.equal(again.estado_evento, 'PENDIENTE');
            const count = (await c.query("SELECT count(*)::int n FROM tb_compensacion_evento_revision r JOIN tb_compensacion_caza_errores_vinculo v ON v.id_evento_consecuencia=r.id_evento WHERE v.id_evento_origen=$1 AND r.decision='ENVIADO'", [created.id])).rows[0].n;
            assert.equal(count, 1);
        });
        await c.query('ROLLBACK'); rolledBack = true;
        const remaining = (await c.query('SELECT count(*)::int n FROM tb_compensacion_evento WHERE clave_origen LIKE $1 OR id=ANY($2::bigint[])', [prefix + '%', ids])).rows[0].n;
        assert.equal(remaining, 0, 'Quedaron registros de prueba');
        let fixApplied = false;
        if (process.argv.includes('--apply-fix') && checks.every(t => t.passed)) {
            await c.query('BEGIN'); await c.query(fixSql); await c.query('COMMIT'); fixApplied = true;
            const installed = (await c.query("SELECT proname AS name,prosrc AS body,proacl::text AS acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND proname=ANY($1::text[])", [expected.map(f => f.name)])).rows;
            for (const f of installed) {
                assert.equal(f.body.trim().replaceAll('\r\n', '\n'), expected.find(k => k.name === f.name).body);
                assert.equal(f.acl, previous.find(k => k.name === f.name).acl);
            }
        }
        const result = { environment: 'development', rollback: true, temporaryPatchTested: patchMode, fixApplied, remainingTestEvents: remaining, tests: checks, passed: checks.filter(t => t.passed).length, failed: checks.filter(t => !t.passed).length, artifact };
        fs.writeFileSync(path.join(artifact, 'resultado.json'), JSON.stringify(result, null, 2));
        console.log(JSON.stringify(result, null, 2));
        if (result.failed) process.exitCode = 1;
    } finally { if (!rolledBack) await c.query('ROLLBACK').catch(() => {}); await c.end(); }
}
run().catch(e => { console.error(e.message); process.exitCode = 1; });
