const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { connection, root } = require('./db-development.cjs');
const client = connection(path.join(root, 'tmp/liderazgo-runtime/node_modules/pg'));
(async () => {
    await client.connect();
    try {
        await client.query('BEGIN');
        await client.query(fs.readFileSync(path.join(root, 'backend/backend_implementacion/59.compensaciones_mis_bonos_descuentos.sql'), 'utf8'));
        const actor = (await client.query('SELECT auth_user_id FROM tb_usuario WHERE id=24 AND id_rol=4')).rows[0];
        assert.ok(actor);
        await client.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [actor.auth_user_id, JSON.stringify({ sub: actor.auth_user_id, role: 'authenticated' })]);
        const context = (await client.query("SELECT f_private_compensacion_contexto('MIS_BONOS','CONSULTAR') v")).rows[0].v;
        const period = (await client.query("SELECT id,to_char(periodo,'YYYY-MM-DD') mes FROM tb_compensacion_periodo WHERE periodo='2026-10-01'")).rows[0];
        assert.ok(period);
        const simulation = (await client.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v', [period.id, context.id_colaborador])).rows[0].v;
        const expected = simulation.detalles.filter((line) => line.concepto_codigo === 'COMISION_REGISTRO_EFECTIVIZACION' && line.datos_origen?.fecha_atribucion && line.datos_origen?.codigo_operacion);
        assert.ok(expected.length, 'Requiere al menos una operación real con fecha y código de origen');
        const result = (await client.query("SELECT f_get_compensacion_mis_bonos_descuentos_detalle($1,'SEGUIMIENTO','COMISION_REGISTRO_EFECTIVIZACION',1,100) v", [period.mes])).rows[0].v;
        for (const line of expected) {
            const detail = result.items.find((item) => item.clave === line.clave_origen);
            assert.ok(detail);
            assert.equal(new Date(detail.fecha).getTime(), new Date(line.datos_origen.fecha_atribucion).getTime());
            assert.equal(detail.operacion, String(line.datos_origen.codigo_operacion));
            assert.equal(Number(detail.importe), Number(line.importe));
        }
        await client.query(process.argv.includes('--apply-development') ? 'COMMIT' : 'ROLLBACK');
        console.log(JSON.stringify({ development: true, applied: process.argv.includes('--apply-development'), fechaCodigoImporteVerificados: expected.length, fixturesCreated: false }));
    } catch (error) {
        await client.query('ROLLBACK');
        console.error(error.message);
        process.exitCode = 1;
    } finally { await client.end(); }
})().catch((error) => { console.error(error.message); process.exitCode = 1; });
