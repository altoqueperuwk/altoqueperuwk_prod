'use strict';
// RPC reales de DESARROLLO; todos los fixtures y referencias terminan en ROLLBACK.
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const { connection, artifactDir } = require('../../refactorizacion_compensaciones/scripts/db-development.cjs');
const c = connection(path.join(os.tmpdir(), 'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const val = async (s, p = []) => (await c.query(s, p)).rows[0]?.v;
const claims = async actor => c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [actor.auth_user_id, JSON.stringify({ sub: actor.auth_user_id, role: 'authenticated' })]);
const rpc = async (s, p = []) => { await c.query('set local role authenticated'); try { return await val(s, p); } finally { await c.query('reset role'); } };
const denied = async (s, p = []) => {
    await c.query('savepoint denied');
    let error;
    try { await rpc(s, p); } catch (e) { error = e; }
    finally { await c.query('rollback to savepoint denied'); await c.query('release savepoint denied'); }
    assert.ok(error, 'la RPC debe denegar el caso');
};
const tests = [];
let next = -8800000000000 - crypto.randomInt(10000000);
const id = () => String(--next);
(async () => {
    let begun = false;
    await c.connect();
    try {
        assert.ok((c.connectionParameters.host + ' ' + c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'));
        await c.query("begin; set local lock_timeout='3s'; set local statement_timeout='45s'"); begun = true;
        const actors = (await c.query(`select u.id,u.auth_user_id,c.id colaborador,u.id_sucursal from tb_usuario u
            join tb_compensacion_colaborador c on c.id_usuario=u.id join tb_estado e on e.id=u.id_estado
            where u.id_rol=4 and u.auth_user_id is not null and upper(btrim(e.nombre))='ACTIVO' order by u.id`)).rows;
        assert.ok(actors.length >= 2);
        const [actor, other] = actors;
        await claims(actor);
        const month = await val("select date_trunc('month',now() at time zone 'America/Lima')::date::text v");
        const context = await rpc('select f_get_compensacion_safetypay_registro_contexto() v');
        const community = context.comunidades[0].id;
        const doc = String(80000000 + crypto.randomInt(9999999));
        const code = String(crypto.randomInt(10000000,99999999)) + String(crypto.randomInt(10000000,99999999));
        const args = [code, doc, 1, 1000, community, month, '481558', '4521', 'CMR'];
        const register = 'select f_post_compensacion_atc_safetypay_codigo($1,$2,$3,$4,$5,$6,$7,$8,$9) v';
        const first = await rpc(register, args);
        assert.ok(first.id);
        await denied(register, args); // misma operación, no duplicar
        const update = 'select f_patch_compensacion_atc_safetypay_codigo($1,$2,$3,$4,$5,$6,$7,$8,$9,$10) v';
        const editArgs = [first.id, ...args]; editArgs[4] = 1250;
        await rpc(update, editArgs);
        assert.equal(Number(await val('select monto_deposito_cliente v from tb_operacion_proceso where id=$1', [first.id])),1250);
        tests.push('SafetyPay: registro y edición de la misma operación pendiente, duplicado rechazado');
        await claims(other);
        await denied(update, editArgs);
        await denied('select f_delete_compensacion_atc_safetypay_codigo($1) v', [first.id]);
        await claims(actor);
        await c.query("update tb_operacion_proceso set nombre_estado='PAGADO',fecha_pagado=now() where id=$1", [first.id]);
        await denied(update, editArgs);
        await denied('select f_delete_compensacion_atc_safetypay_codigo($1) v', [first.id]);
        tests.push('SafetyPay: otro ATC y estado Pagado no permiten edición/eliminación');
        const second = await rpc(register, [code.slice(0,15) + (code.endsWith('9') ? '8' : '9'), ...args.slice(1)]);
        await rpc('select f_delete_compensacion_atc_safetypay_codigo($1) v', [second.id]);
        assert.ok(await val('select exists(select 1 from tb_operacion_proceso_eliminada where id_operacion_proceso=$1) v', [second.id]));
        tests.push('SafetyPay: eliminación pendiente conserva recuperación en Eliminados');

        const event = id(); const ratingDoc = String(70000000 + crypto.randomInt(9999999));
        const type = await val("select id v from tb_compensacion_evento_tipo where codigo='CALIFICACION_PRESENCIAL' limit 1");
        assert.ok(type);
        await c.query(`insert into tb_compensacion_evento(id,id_tipo_evento,id_colaborador_beneficiario,id_sucursal_origen,
            fecha_evento,periodo_imputacion,fuente,estado_evento,id_usuario_registra,datos)
            overriding system value values($1,$2,$3,$4,now(),$5,'MANUAL','PENDIENTE',$6,$7::jsonb)`,
            [event,type,actor.colaborador,actor.id_sucursal,month,actor.id,JSON.stringify({ cliente_documento:ratingDoc, estrellas:5 })]);
        const operations = [];
        for (const service of ['EFECTIVIZACION','EFECTIVIZACION','POS']) {
            const operation = id(); operations.push(operation);
            await c.query(`insert into tb_operacion_proceso(id,dni_cliente,nombre_cliente,tipo_servicio,nombre_estado,
                fecha_registro,fecha_pagado,monto_deposito_cliente,codigo_operacion_deposito_cliente,id_usuario)
                overriding system value values($1,$2,'SYNTHETIC ROLLBACK',$3,'PAGADO',now(),now(),1000,$4,$5)`,
                [operation,ratingDoc,service,`ROLLBACK-${operation}`,actor.id]);
        }
        const list = await rpc('select f_get_compensacion_calificacion_operaciones($1) v', [event]);
        assert.equal(list.items.length,2);
        assert.ok(list.items.every(op => op.servicio === 'Efectivización' && op.dni === ratingDoc));
        const save = 'select f_post_compensacion_calificacion_operaciones($1,$2::bigint[],null) v';
        await denied(save, [event,[operations[2]]]);
        const linked = await rpc(save, [event, operations.slice(0,2)]);
        assert.equal(linked.guardadas,true); assert.equal(linked.cantidad,2);
        await rpc(save, [event,operations.slice(0,2)]);
        assert.equal(Number(await val("select count(*) v from tb_compensacion_evento_referencia where id_evento=$1 and tipo_referencia='OPERACION'", [event])),2);
        const stored = await rpc('select f_get_compensacion_calificacion_operaciones($1) v', [event]);
        assert.equal(stored.guardadas,true);
        await denied(save,[event,[operations[0]]]);
        const state = await val('select estado_evento v from tb_compensacion_evento where id=$1', [event]); assert.equal(state,'PENDIENTE');
        tests.push('Calificaciones: solo servicios elegibles, selección múltiple idempotente y Visualizar sin autoaprobación');
        await claims(other);
        await denied('select f_get_compensacion_calificacion_operaciones($1) v', [event]);
        tests.push('Calificaciones: otro ATC no consulta operaciones de la calificación ajena');
        await c.query('rollback'); begun = false;
        assert.equal(await val('select exists(select 1 from tb_compensacion_evento where id=$1) v', [event]),false);
        const dir = artifactDir('atc-bloque-2-integracion');
        fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({development:true,rollback:true,tests},null,2));
        tests.forEach(test => console.log('PASS '+test)); console.log('Rollback verificado. '+dir);
    } finally { if (begun) await c.query('rollback').catch(() => {}); await c.end(); }
})().catch(error => { console.error(error.code || 'ASSERT', error.message); process.exitCode=1; });
