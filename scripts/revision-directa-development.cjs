// Desarrollo exclusivamente. Fixtures y decisiones se revierten; --apply instala solo el DDL verificado.
const fs = require('node:fs'), path = require('node:path'), os = require('node:os');
const assert = require('node:assert/strict'), crypto = require('node:crypto');
const { connection, artifactDir } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c = connection(process.env.COMPENSACIONES_TEST_PG || path.join(os.tmpdir(), 'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const files = ['103.compensaciones_revision_directa.sql', '104.compensaciones_tarjetas_archivos_privados.sql'];
const patches = files.map(f => { const s = fs.readFileSync(path.join('backend/backend_implementacion', f), 'utf8'); return s.slice(s.indexOf('BEGIN;') + 6, s.indexOf('COMMIT;')); });
const tableSource = fs.readFileSync('backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql','utf8');
patches.unshift(tableSource.slice(tableSource.indexOf('-- REVISION_DIRECTA_103_BEGIN'),tableSource.indexOf('-- REVISION_DIRECTA_103_END')));
const checks = [], coverage = {};
const value = async (q, p = []) => (await c.query(q, p)).rows[0]?.v;
const claim = name => c.query("select set_config('request.jwt.claim.sub',(select auth_user_id::text from tb_usuario where username=$1),true)", [name]);
const rpc = async (q, p = []) => { await c.query('set local role authenticated'); try { return await value(q, p); } finally { await c.query('reset role').catch(() => {}); } };
const denied = async (q, p, match, asRpc = true) => { await c.query('savepoint negative'); let error; try { await (asRpc ? rpc(q, p) : value(q, p)); } catch (e) { error = e; } await c.query('rollback to savepoint negative'); assert.ok(error, 'Debe denegar'); if (match) assert.match(error.message, match); };
const branch = async fn => { await c.query('savepoint branch'); try { await fn(); } finally { await c.query('rollback to savepoint branch'); } };
const get = id => rpc('select f_get_compensacion_administracion_revision($1) v', [id]);
const decide = (id, version, decision) => rpc('select f_post_compensacion_administracion_revision($1,$2,$3,$4,null,null,false) v', [id, version, decision, '']);
const clone = async (table, seed, changes) => {
    assert.ok(['tb_compensacion_evento'].includes(table));
    const columns = await value("select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute where attrelid=$1::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'",['public.'+table]);
    return (await c.query(`insert into public.${table}(${columns}) select ${columns} from jsonb_populate_record(null::public.${table},$1::jsonb) returning id`,[JSON.stringify({...seed,...changes})])).rows[0];
};
async function decisions(id, label, special) {
    await claim('administrador'); const before = await get(id);
    const original = await value('select to_jsonb(e) v from tb_compensacion_evento e where id=$1',[id]);
    for (const decision of ['APROBADO', 'RECHAZADO']) {
        if (decision === 'APROBADO' && !before.puede_aprobar && !special) continue;
        if (decision === 'RECHAZADO' && !before.puede_revisar) continue;
        await branch(async () => {
            const after = special ? await special(decision) : await decide(id, before.version, decision); assert.equal(after.estado_evento, decision);
            const audit = await value('select to_jsonb(r) v from tb_compensacion_evento_revision r where id_evento=$1 order by id desc limit 1', [id]);
            assert.equal(audit.decision, decision); assert.ok(audit.id_usuario_revisor); assert.ok(audit.fecha_revision || audit.fecha_registro);
            assert.ok(!audit.comentario, 'No inventar una nota humana');
            if (decision === 'APROBADO') {
                const current = await value('select to_jsonb(e) v from tb_compensacion_evento e where id=$1',[id]);
                assert.deepEqual(current.criterios_validacion_snapshot.regla_registro,original.criterios_validacion_snapshot.regla_registro);
                const rule = original.criterios_validacion_snapshot.regla_registro;
                if (rule && ['FIJO','POR_UNIDAD'].includes(rule.tipo_calculo) && label!=='PROPUESTA_INNOVACION') {
                    assert.equal(Number(current.importe_aprobado), Math.min(Number(rule.monto),rule.tope_importe===null?Infinity:Number(rule.tope_importe)));
                }
                if (label==='PROPUESTA_INNOVACION') assert.equal(Number(current.importe_aprobado),0,'Propuesta sin implementacion no habilita comision');
            }
            await denied('select f_post_compensacion_administracion_revision($1,$2,$3,$4,null,null,false) v', [id, before.version, decision, ''], /cambiaron|pendiente|estado|aprobada/i);
            coverage[label] ||= []; if (!coverage[label].includes(decision)) coverage[label].push(decision);
        });
    }
    console.log(label,JSON.stringify(coverage[label]||[]));
    return before;
}
(async () => {
    await c.connect();
    try {
        await c.query('begin'); for (const patch of patches) await c.query(patch);
        await claim('atc_ivonne');
        const dni = String(crypto.randomInt(91000000, 91999999));
        const call = await rpc('select f_post_compensacion_llamada_trazable($1,$2,$3,null,null,null) v', [dni, 'QA DIRECTA', crypto.randomUUID()]);
        await denied('select f_post_tb_compensacion_evento_resolver($1,$2,null,null,null) v', [call.id, 'RECHAZADO'], /permiso|revisor|resolver|propio/i);
        await denied('select f_patch_tb_compensacion_evento($1,p_titulo=>$2) v', [call.id, 'No editar'], /EDITAR|permiso/i);
        await denied('select f_post_tb_compensacion_evento_anular($1,$2) v', [call.id, 'QA no autorizado'], /EDITAR|permiso/i);
        await decisions(call.id, 'LLAMADA'); assert.deepEqual(coverage.LLAMADA, ['APROBADO', 'RECHAZADO']);
        checks.push('Llamada: aprobar/rechazar sin nota, auditoria, version obsoleta, auto-resolucion/edicion/anulacion denegadas');
        await claim('atc_ivonne');
        const user = await value("select to_jsonb(u) v from tb_usuario u where username='atc_ivonne'");
        const objectPath = `${user.auth_user_id}/${crypto.randomUUID()}.png`;
        const attachment = { tipo: 'IMAGEN_TARJETA', bucket: 'compensaciones-tarjetas-erroneas', path: objectPath, nombre: 'qa.png', mime_type: 'image/png', size: 100 };
        await c.query('insert into storage.objects(bucket_id,name,owner,owner_id,metadata) values($1,$2,$3::uuid,$3::text,$4)', [attachment.bucket, objectPath, user.auth_user_id, { mimetype: 'image/png', size: 100 }]);
        assert.equal(await rpc("select f_private_compensacion_tarjeta_storage('LEER',$1) v", [objectPath]), true);
        const cardArgs = [dni, 'QA DIRECTA', '2026-11-06', '', crypto.randomUUID(), attachment, null];
        const card = await rpc('select f_post_compensacion_tarjeta_archivo_trazable($1,$2,$3,$4,$5,$6,$7) v', cardArgs);
        assert.equal((await rpc('select f_post_compensacion_tarjeta_archivo_trazable($1,$2,$3,$4,$5,$6,$7) v', cardArgs)).id, card.id);
        assert.equal(await rpc("select f_private_compensacion_tarjeta_storage('ELIMINAR_HUERFANO',$1) v", [objectPath]), false);
        assert.equal(await rpc('select count(*)::int v from storage.objects where bucket_id=$1 and name=$2',[attachment.bucket,objectPath]),1);
        // Storage protege DELETE SQL incluso antes de RLS: el borrado real debe pasar por su API.
        // La politica ELIMINAR_HUERFANO se comprueba arriba sin intentar borrar bytes por SQL.
        const other = await value("select auth_user_id::text v from tb_usuario where id_rol=4 and auth_user_id is not null and id<>$1 order by id limit 1",[user.id]);
        assert.ok(other);
        await c.query("select set_config('request.jwt.claim.sub',$1,true)",[other]);
        assert.equal(await rpc("select f_private_compensacion_tarjeta_storage('LEER',$1) v",[objectPath]),false);
        assert.equal(await rpc('select count(*)::int v from storage.objects where bucket_id=$1 and name=$2',[attachment.bucket,objectPath]),0);
        await claim('atc_ivonne');
        await denied('select f_post_compensacion_tarjeta_archivo_trazable($1,$2,$3,$4,$5,$6,$7) v', [...cardArgs.slice(0, 4), crypto.randomUUID(), attachment, null], /vinculado/);
        await denied('select f_post_compensacion_tarjeta_archivo_trazable($1,$2,$3,$4,$5,$6,$7) v', [...cardArgs.slice(0, 4), crypto.randomUUID(), { ...attachment, size: 101 }, null], /metadatos/);
        await decisions(card.id, 'TARJETA_TERCERO'); assert.deepEqual(coverage.TARJETA_TERCERO, ['APROBADO', 'RECHAZADO']);
        assert.equal(await rpc("select f_private_compensacion_tarjeta_storage('LEER',$1) v",[objectPath]),true,'Administracion puede leer expediente autorizado');
        await branch(async () => {
            await c.query("update tb_compensacion_evento set evidencia='[]' where id=$1", [card.id]);
            await denied('select f_private_compensacion_atc_trazabilidad_validar($1) v', [card.id], /evidencia/, false);
        });
        checks.push('Tarjeta: objeto Storage validado, RLS lectura propia/administrativa y ajena denegada, borrado vinculado bloqueado, idempotencia, no reutilizar, metadata exacta, evidencia obligatoria');
        await claim('administrador');
        const referredSeed = await value("select to_jsonb(o) v from tb_operacion_proceso o where o.id_operacion_padre is null and o.tipo_servicio='EFECTIVIZACION' and o.nombre_estado='Pagado' and o.id_banco_cliente is not null and o.comision_servicio=1 order by o.id desc limit 1");
        assert.ok(referredSeed, 'Operacion elegible de desarrollo');
        await claim('atc_ivonne');
        const referredDni = String(crypto.randomInt(92000000,92999999));
        const referred = await rpc('select f_post_compensacion_referido_declaracion($1,$2,$3,$4,$5,$6) v', [referredDni,'',crypto.randomUUID(),'QA REFERIDO DIRECTO',1000,referredSeed.id_banco_cliente]);
        const clientId = await value('select id v from tb_cliente where numero_documento=$1',[referredDni]);
        const stamp = await value('select clock_timestamp()::text v');
        const cols = await value("select string_agg(quote_ident(attname),',' order by attnum) v from pg_attribute where attrelid='public.tb_operacion_proceso'::regclass and attnum>0 and not attisdropped and attgenerated='' and attname<>'id'");
        const op = (await c.query(`insert into tb_operacion_proceso(${cols}) select ${cols} from jsonb_populate_record(null::tb_operacion_proceso,$1::jsonb) returning id`,[JSON.stringify({...referredSeed,id_cliente:clientId,dni_cliente:referredDni,nombre_cliente:'QA REFERIDO DIRECTO',monto_deposito_cliente:1000,fecha_registro:stamp,fecha_pagado:stamp,fecha_deposito_cliente:stamp,id_operacion_padre:null,flag_derivado:false,comision_servicio:1,comision_monto_extra_servicio:0,codigo_operacion_deposito_cliente:'QA-'+crypto.randomUUID()})])).rows[0];
        await decisions(referred.id_evento,'REFERIDO',decision => rpc('select f_post_tb_compensacion_referido_resolver($1,$2,$3,$4) v',[referred.id,decision,decision==='APROBADO'?op.id:null,'']));
        assert.deepEqual(coverage.REFERIDO,['APROBADO','RECHAZADO']);
        for (const [code,label] of [['TIKTOK_LIVE','TIKTOK_LIVE'],['CALIFICACION_PRESENCIAL','CALIFICACION']]) {
            const seed = await value("select to_jsonb(e) v from tb_compensacion_evento e join tb_compensacion_evento_tipo t on t.id=e.id_tipo_evento where t.codigo=$1 and e.criterios_validacion_snapshot->>'politica_tarifa'='REGISTRO_V1' order by e.id desc limit 1",[code]);
            assert.ok(seed);
            const fixture = await clone('tb_compensacion_evento',seed,{ fuente:'MANUAL',clave_origen:'QA-'+crypto.randomUUID(),estado_evento:'PENDIENTE',importe_aprobado:null,
                datos:{cliente_documento:referredDni,estrellas:5},fecha_evento:stamp,periodo_imputacion:'2026-11-01',fecha_actualizacion:stamp });
            await c.query("insert into tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_cliente,id_usuario) values($1,'CLIENTE',$2,$3)",[fixture.id,clientId,user.id]);
            await c.query("insert into tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion,id_usuario) values($1,'OPERACION',$2,$3)",[fixture.id,op.id,user.id]);
            if(code==='TIKTOK_LIVE') await c.query("insert into tb_compensacion_evento_referencia(id_evento,tipo_referencia,identificador_externo,id_usuario) values($1,'PANCAKE','https://example.test/qa-pancake',$2)",[fixture.id,user.id]);
            await decisions(fixture.id,label); assert.deepEqual(coverage[label],['APROBADO','RECHAZADO']);
            if(label==='CALIFICACION') {
                await branch(async()=>{
                    const version = await value('select fecha_actualizacion::text v from tb_compensacion_evento where id=$1',[fixture.id]);
                    const args=[fixture.id,'RECHAZADO',version,''];
                    const after=await rpc('select f_patch_compensacion_calificacion_administrar($1,$2,$3,$4) v',args);
                    assert.equal(after.estado_evento,'RECHAZADO');
                    await denied('select f_patch_compensacion_calificacion_administrar($1,$2,$3,$4) v',args,/cambió/);
                });
                await branch(async()=>{
                    await c.query("update tb_compensacion_evento set fuente='CLIENTE' where id=$1",[fixture.id]);
                    assert.equal((await get(fixture.id)).automatico,true);
                    await denied('select f_post_compensacion_administracion_revision($1,$2,$3,$4,null,null,false) v',[fixture.id,(await get(fixture.id)).version,'APROBADO',''],/automatico/);
                });
            }
        }
        const candidates = (await c.query("select e.id,t.codigo,t.categoria from tb_compensacion_evento e join tb_compensacion_evento_tipo t on t.id=e.id_tipo_evento where e.estado_evento='PENDIENTE' and (t.categoria in('CALIFICACION','REFERIDO') or t.codigo in('TIKTOK_LIVE','PROPUESTA_INNOVACION')) order by e.id desc limit 300")).rows;
        for (const row of candidates) {
            const label = ['CALIFICACION', 'REFERIDO'].includes(row.categoria) ? row.categoria : row.codigo;
            if (coverage[label]?.length === 2) continue;
            await decisions(row.id, label);
        }
        for(const label of ['LLAMADA','TARJETA_TERCERO','REFERIDO','TIKTOK_LIVE','CALIFICACION','PROPUESTA_INNOVACION']) assert.deepEqual(coverage[label],['APROBADO','RECHAZADO']);
        checks.push('Seis conceptos: aprobar/rechazar sin nota, tarifa snapshot intacta e importe calculado en servidor; Innovacion aprobada sin implementacion conserva cero');
        const capture = await rpc("select f_get_compensacion_clientes_nuevos('2026-11-01',1,100) v");
        const captureRow = capture.items.find(x=>x.puede_resolver);
        assert.ok(captureRow,'Captacion elegible de desarrollo');
        for (const decision of ['APROBADO','RECHAZADO']) await branch(async()=>{
            const before=await rpc('select f_get_compensacion_captacion_revision($1,$2) v',[captureRow.id,captureRow.id_colaborador]);
            const after=await rpc('select f_post_compensacion_captacion_resolver($1,$2,$3,$4,$5) v',[captureRow.id,captureRow.id_colaborador,before.revision_version,decision,'']);
            assert.equal(after.estado_aprobacion,decision); assert.equal(after.notas.length,before.notas.length);
            assert.match(after.historial[0].motivo,/confirmacion administrativa/);
            await denied('select f_post_compensacion_captacion_resolver($1,$2,$3,$4,$5) v',[captureRow.id,captureRow.id_colaborador,before.revision_version,decision,''],/cambiaron/);
        });
        checks.push('Captacion ya admite aprobar/rechazar sin nota: auditoria automatica diferenciada, notas independientes, version obsoleta denegada');
        console.log(JSON.stringify({ coverage }));
        await c.query('rollback');
        if (process.argv.includes('--apply')) {
            await c.query('begin'); for (const patch of patches) await c.query(patch); await c.query('commit');
        }
        const dir = artifactDir('revision-directa');
        const result = { passed: true, applied: process.argv.includes('--apply'), fixturesRolledBack: true, coverage, checks };
        fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(result, null, 2)); console.log(JSON.stringify({ ...result, dir }));
    } catch (error) { await c.query('rollback').catch(() => {}); throw error; }
    finally { await c.end(); }
})().catch(error => { console.error(error.message, error.where || ''); process.exitCode = 1; });
