// Fixture persistente solicitado por el usuario. Solo desarrollo, --create confirma la creación.
// Seis hallazgos de PRUEBA pendientes; no aprueba, sanciona ni liquida.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { connection, artifactDir } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c = connection(process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const prefix = 'QA_IVONNE_HALLAZGOS_20261112:';
const cases = [
    ['SAFETY', 'mal-flujo-safetypay', 'ATC_MAL_FLUJO', 'Mal Flujo SafetyPay', 'Monto vacío/erróneo; Código vacío'],
    ['CHAT', 'conversacion-al-aire', 'ATC_ABANDONO_CHAT', 'Abandono de chat', 'Demora (+20 min); Chat desatendido'],
    ['PROCESO', 'conversacion-al-aire', 'ATC_PROCESO_AIRE', 'Proceso al aire', 'Cuenta incompleta'],
    ['DATOS', 'error-registro-codigo', 'ATC_ERROR_DATOS', 'Error de datos', 'DNI incorrecto'],
    ['MANUAL', 'error-registro-codigo', 'ATC_ERROR_REGISTRO', 'Error Registro Manual', 'Nombre incorrecto'],
    ['CODIGO', 'error-registro-codigo', 'ATC_ERROR_REGISTRO', 'Error de Códigos', 'Código de comunidad incorrecto'],
];
const claim = sub => c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [sub, JSON.stringify({ sub, role: 'authenticated' })]);
async function rpc(sql, args = []) {
    await c.query('SET LOCAL ROLE authenticated');
    try { return (await c.query(sql, args)).rows[0]?.v; }
    finally { await c.query('RESET ROLE').catch(() => {}); }
}
async function run() {
    await c.connect();
    let committed = false;
    try {
        assert.equal((await c.query('SELECT system_identifier::text id FROM pg_control_system()')).rows[0].id, '7666007964130682852');
        await c.query('BEGIN');
        const target = (await c.query("SELECT co.id,co.id_usuario,u.auth_user_id FROM tb_compensacion_colaborador co JOIN tb_usuario u ON u.id=co.id_usuario JOIN tb_estado e ON e.id=co.id_estado AND upper(e.nombre)='ACTIVO' WHERE u.username='atc_ivonne' AND u.id_rol=4")).rows;
        assert.equal(target.length, 1, 'Ivonne no identificada de forma única');
        const ivonne = target[0];
        const managers = (await c.query("SELECT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado AND upper(e.nombre)='ACTIVO' WHERE u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false) AND u.auth_user_id IS NOT NULL ORDER BY u.id")).rows;
        let manager, catalog;
        for (const candidate of managers) {
            await claim(candidate.auth_user_id);
            try {
                await c.query('SAVEPOINT candidate');
                const cat = await rpc('SELECT f_get_tb_compensacion_incidencia_catalogo(NULL::bigint,NULL::date) v');
                if (cat.responsables.some(r => String(r.id) === String(ivonne.id))) { manager = candidate; catalog = cat; }
            } catch { await c.query('ROLLBACK TO SAVEPOINT candidate'); await c.query('RESET ROLE'); }
            await c.query('RELEASE SAVEPOINT candidate');
            if (manager) break;
        }
        assert.ok(manager, 'Sin jefe autorizado para Ivonne');
        const type = catalog.tipos.find(t => t.codigo === 'AUDITORIA_ACTIVA'); assert.ok(type);
        const penalties = (await rpc('SELECT f_get_tb_compensacion_incidencia_catalogo($1::bigint,NULL::date) v', [ivonne.id])).penalidades;
        let client = (await c.query("SELECT id,numero_documento FROM tb_cliente WHERE nombre='CLIENTE PRUEBA HALLAZGOS IVONNE' AND id_usuario IS NULL ORDER BY id LIMIT 1")).rows[0];
        if (!client) {
            // Cliente sintético sin usuario registrador: no crea atribución de Registro Nuevo.
            const document = (await c.query("SELECT n::text AS doc FROM generate_series(99001122,99001222) n WHERE NOT EXISTS(SELECT 1 FROM tb_cliente WHERE numero_documento=n::text) ORDER BY n LIMIT 1")).rows[0];
            assert.ok(document);
            client = (await c.query("INSERT INTO tb_cliente(tipo_documento,numero_documento,nombre,id_estado,id_usuario) VALUES(1,$1,'CLIENTE PRUEBA HALLAZGOS IVONNE',(SELECT id FROM tb_estado WHERE upper(nombre)='ACTIVO' ORDER BY id LIMIT 1),NULL) RETURNING id,numero_documento", [document.doc])).rows[0];
        }
        const refs = JSON.stringify([{ tipo_referencia: 'CLIENTE', id_cliente: client.id, identificador_externo: client.numero_documento, datos_snapshot: { documento: client.numero_documento, nombre: 'CLIENTE PRUEBA HALLAZGOS IVONNE' } }]);
        const time = (await c.query("SELECT now()::text t,date_trunc('month',now() AT TIME ZONE 'America/Lima')::date::text mes")).rows[0];
        const rows = [];
        for (const [key, suffix, code, label, observation] of cases) {
            const route = '/compensaciones/' + suffix;
            const penalty = penalties.find(p => p.codigo === code); assert.ok(penalty, code + ' no disponible');
            const existing = (await c.query('SELECT id,id_colaborador_responsable,id_usuario_registra,estado_evento FROM tb_compensacion_evento WHERE clave_origen=$1', [prefix + key])).rows[0];
            let id;
            if (existing) {
                assert.equal(String(existing.id_colaborador_responsable), String(ivonne.id));
                assert.equal(String(existing.id_usuario_registra), String(manager.id));
                assert.ok(['BORRADOR', 'PENDIENTE'].includes(existing.estado_evento), 'No se reescriben decisiones de prueba ya revisadas');
                id = existing.id;
            } else {
                const motive = `PRUEBA DE VISUALIZACIÓN — No corresponde a una falta real.\nHallazgo: ${label}\nObservaciones: ${observation}\nNotas: Validar que Ivonne visualice lo reportado por su Jefe de Sede. Pendiente de revisión, sin descuento aprobado.`;
                id = (await rpc('SELECT f_post_compensacion_caza_errores($1::text,$2::bigint,$3::bigint,$4::bigint,$5::timestamptz,$6::text,$7::text,$8::jsonb,$9::jsonb,$10::text) v', [route, type.id, penalty.id, ivonne.id, time.t, motive, 'PRUEBA UI · ' + label, '[]', refs, prefix + key])).id;
            }
            const sent = await rpc('SELECT f_post_compensacion_caza_errores_enviar($1::text,$2::bigint) v', [route, id]);
            assert.equal(sent.estado_evento, 'PENDIENTE');
            const event = (await c.query('SELECT estado_evento,importe_aprobado FROM tb_compensacion_evento WHERE id=$1', [id])).rows[0];
            assert.equal(event.estado_evento, 'PENDIENTE'); assert.ok(event.importe_aprobado === null || Number(event.importe_aprobado) === 0);
            rows.push({ id, label, code, route, status: 'PENDIENTE' });
        }
        assert.equal((await c.query('SELECT count(*)::int n FROM tb_compensacion_evento WHERE clave_origen LIKE $1', [prefix + '%'])).rows[0].n, 6);
        // Verificación de lectura con el contexto real de Ivonne, sin crear sesión de navegador.
        await claim(ivonne.auth_user_id);
        const summaries = await rpc("SELECT f_get_compensacion_mis_bonos_descuentos(p_mes=>$1::date,p_vista=>'SEGUIMIENTO',p_pagina=>1,p_tamano=>100) v", [time.mes]);
        const personal = [];
        for (const code of [...new Set(rows.map(r => r.code))]) {
            const detail = await rpc("SELECT f_get_compensacion_mis_bonos_descuentos_detalle(p_mes=>$1::date,p_vista=>'SEGUIMIENTO',p_concepto=>$2::text,p_pagina=>1,p_tamano=>100) v", [time.mes, code]);
            const testRowsVisible = detail.items.filter(r => String(r.descripcion || '').includes('PRUEBA UI ·')).length;
            assert.equal(testRowsVisible, rows.filter(r => r.code === code).length, 'No se ven todas las pruebas de ' + code);
            personal.push({ code, total: detail.total, testRowsVisible });
        }
        assert.equal(personal.reduce((sum, item) => sum + item.testRowsVisible, 0), 6);
        const commissions = (await c.query("SELECT e.estado_evento,e.importe_aprobado FROM tb_compensacion_caza_errores_vinculo v JOIN tb_compensacion_evento o ON o.id=v.id_evento_origen JOIN tb_compensacion_evento e ON e.id=v.id_evento_consecuencia WHERE o.clave_origen LIKE $1 AND v.tipo_consecuencia='COMISION_JEFE'", [prefix + '%'])).rows;
        assert.equal(commissions.length, 6);
        assert.ok(commissions.every(e => e.estado_evento === 'PENDIENTE' && (e.importe_aprobado === null || Number(e.importe_aprobado) === 0)));
        const persist = process.argv.includes('--create');
        await c.query(persist ? 'COMMIT' : 'ROLLBACK'); committed = persist;
        const artifact = artifactDir('hallazgos-ivonne-visibles');
        const result = { environment: 'development', persisted: persist, target: 'atc_ivonne', fixturePrefix: prefix, clientFixtureId: client.id, month: time.mes, reports: rows, personalReadCheck: personal, summaryAvailable: summaries.disponible, summaryConcepts: summaries.items.map(r => ({ code: r.codigo, pending: r.pendientes })), noApprovedDiscounts: true, artifact };
        fs.writeFileSync(path.join(artifact, 'resultado.json'), JSON.stringify(result, null, 2));
        console.log(JSON.stringify(result, null, 2));
    } finally { if (!committed) await c.query('ROLLBACK').catch(() => {}); await c.end(); }
}
run().catch(e => { console.error(e.message); process.exitCode = 1; });
