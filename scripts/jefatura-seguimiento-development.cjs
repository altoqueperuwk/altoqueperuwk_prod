// Prueba SQL115 con RPC authenticated. Los casos de prueba siempre terminan en ROLLBACK.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { connection, artifactDir } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c = connection(process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const file = 'backend/backend_implementacion/115.compensaciones_jefatura_seguimiento_expediente.sql';
const sql = fs.readFileSync(file, 'utf8');
const checks = [];
const claim = sub => c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [sub, JSON.stringify({ sub, role: 'authenticated' })]);
async function rpc(query, args = []) {
    await c.query('SET LOCAL ROLE authenticated');
    try { return (await c.query(query, args)).rows[0]?.v; }
    finally { await c.query('RESET ROLE').catch(() => {}); }
}
async function denied(query, args = [], pattern) {
    await c.query('SAVEPOINT denied'); let error;
    try { await rpc(query, args); } catch (cause) { error = cause; }
    await c.query('ROLLBACK TO SAVEPOINT denied'); await c.query('RESET ROLE');
    assert.ok(error, 'Debia denegarse la solicitud'); if (pattern) assert.match(error.message, pattern);
}
async function check(name, fn) {
    await c.query('SAVEPOINT caso');
    try { await fn(); checks.push({ name, passed: true }); }
    catch (cause) { checks.push({ name, passed: false, error: cause.message }); }
    finally { await c.query('ROLLBACK TO SAVEPOINT caso'); await c.query('RESET ROLE'); }
}
async function run() {
    await c.connect();
    const artifact = artifactDir('jefatura-seguimiento');
    try {
        assert.equal((await c.query('SELECT system_identifier::text id FROM pg_control_system()')).rows[0].id, '7666007964130682852');
        const names = [...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(m => m[1]);
        const previous = (await c.query("SELECT proname,prosrc body,pg_get_functiondef(p.oid) definition,proacl::text acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND proname=ANY($1::text[])", [names])).rows;
        const bodies = source => [...source.replaceAll('\r\n','\n').matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)\([\s\S]*?AS (\$[a-zA-Z_]*\$)([\s\S]*?)\2\s*;/g)].map(m => ({ name: m[1], body: m[3].trim() }));
        const known = [sql, ...['112.compensaciones_caza_errores_sin_evidencia.sql','97.compensaciones_administracion_incidencias_auditoria.sql','85.compensaciones_jefatura_bonos_propios.sql'].map(name => fs.readFileSync('backend/backend_implementacion/'+name,'utf8'))].flatMap(bodies);
        const executions='refactorizacion_compensaciones/ejecuciones';
        for(const folder of fs.readdirSync(executions).filter(name=>name.startsWith('jefatura-seguimiento-'))) {
            const resultFile=path.join(executions,folder,'resultado.json'), snapshot=path.join(executions,folder,'sql-instalado.sql');
            if(!fs.existsSync(resultFile)||!fs.existsSync(snapshot))continue;
            const result=JSON.parse(fs.readFileSync(resultFile,'utf8')), body=fs.readFileSync(snapshot);
            if(result.installed&&result.failed===0&&result.sqlSha256===crypto.createHash('sha256').update(body).digest('hex'))known.push(...bodies(body.toString('utf8')));
        }
        for (const fn of previous) assert.ok(known.some(item => item.name === fn.proname && item.body === fn.body.replaceAll('\r\n','\n').trim()), 'Version instalada desconocida: '+fn.proname);
        fs.writeFileSync(path.join(artifact, 'definiciones-previas.json'), JSON.stringify(previous, null, 2));
        await c.query('BEGIN');
        await c.query(sql);
        const manager = (await c.query("SELECT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false) AND u.auth_user_id IS NOT NULL ORDER BY u.id LIMIT 1")).rows[0];
        const admin = (await c.query('SELECT auth_user_id FROM tb_usuario WHERE id_rol=1 AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1')).rows[0];
        assert.ok(manager && admin);
        await claim(manager.auth_user_id);
        const today = (await c.query("SELECT (now() AT TIME ZONE 'America/Lima')::date::text d,now()::text t")).rows[0];
        const daily = await rpc('SELECT f_get_compensacion_calidad_diaria($1::date) v', [today.d]);
        assert.ok(daily.miembros.length, 'Sin equipo disponible');
        const member = daily.miembros[0];
        const atc = (await c.query('SELECT u.auth_user_id FROM tb_usuario u JOIN tb_compensacion_colaborador c ON c.id_usuario=u.id WHERE c.id=$1', [member.id])).rows[0];
        const outsider = (await c.query('SELECT c.id,u.auth_user_id FROM tb_compensacion_colaborador c JOIN tb_usuario u ON u.id=c.id_usuario WHERE u.id_rol=4 AND u.auth_user_id IS NOT NULL AND c.id<>ALL($1::bigint[]) ORDER BY c.id LIMIT 1', [daily.miembros.map(m => m.id)])).rows[0];
        const saveQuality = 'SELECT f_put_compensacion_calidad_diaria($1::bigint,$2::date,$3::integer,$4::integer,$5::boolean,$6::text,$7::integer) v';
        await check('Cuota, calidad, auditoria y version optimista', async () => {
            const version = daily.items.find(row => row.id_colaborador === member.id)?.version ?? 0;
            const row = await rpc(saveQuality, [member.id, today.d, 300, 150, true, 'Prueba automatizada con rollback', version]);
            assert.equal(row.version, version + 1);
            const result = await rpc('SELECT f_get_compensacion_calidad_diaria($1::date) v', [today.d]);
            assert.equal(result.items.find(row => row.id_colaborador === member.id).cumple, member.meta_mensajes <= 300 && member.meta_respuestas <= 150);
            await denied(saveQuality, [member.id, today.d, 300, 150, true, 'Version antigua', version], /cambio/i);
            const history = (await c.query('SELECT jsonb_array_length(historial) n FROM tb_compensacion_calidad_diaria WHERE id_colaborador=$1 AND fecha=$2', [member.id, today.d])).rows[0];
            assert.ok(history.n > 0);
        });
        await check('ATC y otra sede no pueden registrar controles del equipo', async () => {
            if (outsider) await denied(saveQuality, [outsider.id, today.d, 300, 150, true, 'Fuera de sede', 0], /equipo/i);
            await claim(atc.auth_user_id);
            await denied('SELECT f_get_compensacion_calidad_diaria($1::date) v', [today.d]);
            await denied(saveQuality, [member.id, today.d, 300, 150, true, 'No autorizado', 0]);
        });
        await check('Periodo cerrado bloquea captura diaria', async () => {
            await c.query("UPDATE tb_compensacion_periodo SET estado_periodo='CERRADO',fecha_aprobacion=now(),fecha_cierre=now() WHERE periodo=date_trunc('month',$1::date)::date", [today.d]);
            await denied(saveQuality, [member.id, today.d, 300, 150, true, 'Periodo cerrado', 0], /periodo|cerrado|consolidado/i);
        });
        await check('Cantidades negativas y fecha futura se rechazan', async () => {
            await denied(saveQuality, [member.id, today.d, -1, 150, true, 'Contador negativo', 0]);
            await denied(saveQuality, [member.id, '2099-01-01', 300, 150, true, 'Fecha futura', 0]);
        });
        await check('Liderazgo diario lista solo ATC de la sede sin modificar calculo confirmado', async () => {
            const result = await rpc('SELECT f_get_compensacion_liderazgo($1::date,NULL::bigint) v', [today.d.slice(0, 7) + '-01']);
            assert.ok(result.seguimiento);
            assert.deepEqual(result.seguimiento.miembros.map(m => Number(m.id)).sort(), daily.miembros.map(m => Number(m.id)).sort());
            assert.ok(result.seguimiento.miembros.every(m => ['PENDIENTE','ELEGIBLE','NO_ELEGIBLE'].includes(m.estado)));
        });
        const route = '/compensaciones/mal-flujo-safetypay';
        await check('Hallazgo: correccion estructurada, privacidad y comision independiente', async () => {
            const catalog = await rpc('SELECT f_get_tb_compensacion_incidencia_catalogo($1::bigint,$2::date) v', [member.id, today.d]);
            const client = (await c.query("SELECT c.id,c.numero_documento FROM tb_cliente c JOIN tb_estado e ON e.id=c.id_estado WHERE upper(btrim(e.nombre))='ACTIVO' AND c.numero_documento ~ '^[0-9]{8}$' LIMIT 1")).rows[0];
            const created = await rpc('SELECT f_post_compensacion_caza_errores($1::text,$2::bigint,$3::bigint,$4::bigint,$5::timestamptz,$6::text,$7::text,$8::jsonb,$9::jsonb,$10::text) v', [route, catalog.tipos.find(t => t.codigo === 'AUDITORIA_ACTIVA').id, catalog.penalidades.find(t => t.codigo === 'ATC_MAL_FLUJO').id, member.id, today.t, 'Observaciones: Monto vacio. PRUEBA CON ROLLBACK', 'PRUEBA SQL115', '[]', JSON.stringify([{ tipo_referencia: 'CLIENTE', id_cliente: client.id, identificador_externo: client.numero_documento }]), 'QA_SQL115:' + crypto.randomUUID()]);
            await rpc('SELECT f_post_compensacion_caza_errores_enviar($1::text,$2::bigint) v', [route, created.id]);
            const link = (await c.query('SELECT id_evento_consecuencia id FROM tb_compensacion_caza_errores_vinculo WHERE id_evento_origen=$1', [created.id])).rows[0];
            let record = await rpc('SELECT f_get_compensacion_expediente($1::bigint) v', [created.id]);
            assert.equal(record.puede_corregir, true); assert.equal(record.correccion, null); assert.equal(record.consecuencias.length, 1); assert.equal(record.consecuencias[0].tipo, 'Comision');
            const commissionRecord = await rpc('SELECT f_get_compensacion_expediente($1::bigint) v',[link.id]);
            assert.equal(commissionRecord.puede_descargo,false);
            await denied("SELECT f_post_tb_compensacion_incidencia_descargo($1::bigint,$2::text,'[]'::jsonb) v",[link.id,'Una comision no es penalidad'],/comision/i);
            await claim(admin.auth_user_id);
            const review = await rpc('SELECT f_get_compensacion_incidencia_revision_admin($1::bigint) v', [link.id]);
            assert.equal(review.puede_aprobar, false);
            await denied('SELECT f_post_tb_compensacion_incidencia_resolver($1::bigint,$2::varchar,$3::text) v', [link.id, 'APROBADO', 'Prueba sin correccion previa'], /correccion/i);
            await claim(manager.auth_user_id);
            const correctionSql = 'SELECT f_put_compensacion_hallazgo_correccion($1::bigint,$2::text,$3::timestamptz,$4::boolean,$5::bigint,$6::text,$7::integer) v';
            await rpc(correctionSql, [created.id, 'CORREGIDO', today.t, true, member.id, 'El asesor corrigio monto antes de escalar', 0]);
            await denied(correctionSql, [created.id, 'CORREGIDO', today.t, true, member.id, 'Version anterior de correccion', 0], /cambio/i);
            await claim(admin.auth_user_id);
            const after = await rpc('SELECT f_get_compensacion_incidencia_revision_admin($1::bigint) v', [link.id]);
            assert.notEqual(after.version, review.version); assert.equal(after.puede_aprobar, true);
            await denied('SELECT f_post_compensacion_incidencia_revision_admin($1::bigint,$2::text,$3::text,$4::text) v', [link.id, review.version, 'APROBADO', 'Revision con version anterior'], /cambio|actualiza/i);
            await rpc('SELECT f_post_tb_compensacion_incidencia_resolver($1::bigint,$2::varchar,$3::text) v', [link.id, 'APROBADO', 'Correccion previa verificada en prueba con rollback']);
            const jefePenalty = await rpc('SELECT f_post_compensacion_caza_errores_penalidad_jefe($1::bigint,$2::text,$3::text) v', [created.id, 'JEFE_ERROR_SUPERVISION', 'Prueba de consecuencia propia independiente, con rollback']);
            assert.ok(jefePenalty.id);
            await claim(manager.auth_user_id);
            const ownCases = await rpc('SELECT f_get_compensacion_mis_expedientes($1::date,NULL::text,1,20) v', [today.d.slice(0,7)+'-01']);
            assert.ok(ownCases.items.some(e => e.id === jefePenalty.id));
            const ownCase = await rpc('SELECT f_get_compensacion_expediente($1::bigint) v', [jefePenalty.id]);
            if (ownCase.puede_descargo) {
                await rpc("SELECT f_post_tb_compensacion_incidencia_descargo($1::bigint,$2::text,'[]'::jsonb) v", [jefePenalty.id,'Descargo propio del jefe en prueba con rollback']);
                assert.equal((await rpc('SELECT f_get_compensacion_expediente($1::bigint) v',[jefePenalty.id])).puede_descargo,false);
            }
            await claim(admin.auth_user_id);
            await rpc('SELECT f_post_tb_compensacion_incidencia_resolver($1::bigint,$2::varchar,$3::text) v',[jefePenalty.id,'RECHAZADO','Rechazo independiente de consecuencia en prueba']);
            await claim(manager.auth_user_id);
            const rejected = await rpc("SELECT f_get_compensacion_mis_expedientes($1::date,'RECHAZADO',1,20) v",[today.d.slice(0,7)+'-01']);
            assert.ok(rejected.items.some(e => e.id === jefePenalty.id),'El caso rechazado debe permanecer consultable');
            const original = (await c.query('SELECT estado_evento FROM tb_compensacion_evento WHERE id=$1', [created.id])).rows[0];
            assert.equal(original.estado_evento, 'PENDIENTE');
            await claim(atc.auth_user_id);
            record = await rpc('SELECT f_get_compensacion_expediente($1::bigint) v', [created.id]);
            assert.equal(record.puede_corregir, false); assert.equal(record.consecuencias.length, 1); assert.equal(record.consecuencias[0].tipo, 'Penalidad');
            await denied('SELECT f_get_compensacion_expediente($1::bigint) v', [link.id], /alcance/i);
            await denied(correctionSql, [created.id, 'CORREGIDO', today.t, true, member.id, 'Intento de ATC no autorizado', 1]);
            if (record.puede_descargo) {
                await rpc("SELECT f_post_tb_compensacion_incidencia_descargo($1::bigint,$2::text,'[]'::jsonb) v", [created.id, 'Descargo de prueba con rollback']);
                const updated = await rpc('SELECT f_get_compensacion_expediente($1::bigint) v', [created.id]);
                assert.equal(updated.puede_descargo, false); assert.ok(updated.historial.some(r => r.etapa === 'DESCARGO'));
            }
            if (outsider) { await claim(outsider.auth_user_id); await denied('SELECT f_get_compensacion_expediente($1::bigint) v', [created.id], /alcance/i); }
        });
        await check('Ningun usuario autenticado tiene acceso directo a las tablas nuevas', async () => {
            await denied('SELECT * FROM tb_compensacion_calidad_diaria');
            await denied('SELECT * FROM tb_compensacion_hallazgo_correccion');
        });
        await c.query('ROLLBACK');
        const passed = checks.every(t => t.passed);
        let installed = false;
        if (passed && process.argv.includes('--apply')) {
            await c.query('BEGIN'); await c.query(sql); await c.query("NOTIFY pgrst, 'reload schema'"); await c.query('COMMIT'); installed = true;
        }
        const result = { environment: 'development', rollbackFixtures: true, installed, file, tests: checks, passed: checks.filter(t => t.passed).length, failed: checks.filter(t => !t.passed).length, artifact };
        if(installed){ fs.writeFileSync(path.join(artifact,'sql-instalado.sql'),sql); result.sqlSha256=crypto.createHash('sha256').update(sql).digest('hex'); }
        fs.writeFileSync(path.join(artifact, 'resultado.json'), JSON.stringify(result, null, 2)); console.log(JSON.stringify(result, null, 2));
        if (!passed) process.exitCode = 1;
    } finally { await c.query('ROLLBACK').catch(() => {}); await c.end(); }
}
run().catch(cause => { console.error(JSON.stringify({ message: cause.message, position: cause.position, internalPosition: cause.internalPosition, internalQuery: cause.internalQuery, where: cause.where }, null, 2)); process.exitCode = 1; });
