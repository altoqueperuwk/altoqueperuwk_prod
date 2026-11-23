// Solo desarrollo. Pruebas transaccionales; instalar funciones solo con --apply-development.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { connection, root, artifactDir } = require('./db-development.cjs');
const c = connection(path.join(root, 'tmp/liderazgo-runtime/node_modules/pg'));
const read = (file) => fs.readFileSync(path.join(root, 'backend/backend_implementacion', file), 'utf8');
const extract = (file, name) => {
    const found = read(file).match(new RegExp(`CREATE OR REPLACE FUNCTION public\\.${name}\\([\\s\\S]*?\\n\\$\\$;`));
    if (!found) throw new Error(`No se encontro ${name}`);
    return found[0];
};
async function install() {
    await c.query(extract('44.compensaciones_atenciones.sql', 'f_private_compensacion_atencion_operacion'));
    await c.query(read('52.compensaciones_atc_conceptos_trazabilidad.sql'));
    await c.query(extract('27.compensaciones_evidencias_funciones.sql', 'f_post_tb_compensacion_evento_resolver'));
}
async function claims(actor) {
    await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [actor.auth_user_id, JSON.stringify({ sub: actor.auth_user_id, role: 'authenticated' })]);
}
async function denied(sql, params, pattern) {
    await c.query('SAVEPOINT negative_check');
    let error;
    try { await c.query(sql, params); } catch (cause) { error = cause; }
    await c.query('ROLLBACK TO SAVEPOINT negative_check');
    assert.ok(error, 'La accion debio denegarse');
    assert.match(error.message, pattern);
}
(async () => {
    await c.connect();
    try {
        await c.query('BEGIN');
        await install();
        const actors = (await c.query("SELECT u.id,u.auth_user_id,c.id colaborador FROM tb_usuario u JOIN tb_compensacion_colaborador c ON c.id_usuario=u.id JOIN tb_estado e ON e.id=u.id_estado WHERE u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false) AND u.auth_user_id IS NOT NULL AND upper(e.nombre)='ACTIVO' ORDER BY u.id LIMIT 2")).rows;
        assert.equal(actors.length, 2, 'Se requieren dos cuentas ATC de desarrollo');
        const codes = ['ATC_ERROR_DATOS','ATC_ABANDONO_CHAT','ATC_MAL_FLUJO','ATC_PROCESO_AIRE','ATC_ERROR_REGISTRO','ATC_UNIFORME','ATC_INDISCIPLINA'];
        for (const actor of actors) {
            await claims(actor);
            for (const code of codes) {
                const result = (await c.query('SELECT f_get_compensacion_atc_descuentos($1,$2,1,20) v', [code, '2026-10-01'])).rows[0].v;
                assert.ok(Array.isArray(result.items));
                for (const row of result.items) {
                    const owner = (await c.query('SELECT id_colaborador_responsable FROM tb_compensacion_evento WHERE id=$1', [row.id])).rows[0];
                    assert.equal(String(owner.id_colaborador_responsable), String(actor.colaborador));
                    assert.deepEqual(Object.keys(row).sort(), ['estado','fecha','id','importe','motivo']);
                }
            }
            await denied('SELECT f_get_compensacion_atc_descuentos($1,$2,1,20)', ['JEFE_UNIFORME','2026-10-01'], /no permitido/);
            await denied('SELECT f_get_compensacion_atc_descuentos($1,$2,1,200)', [codes[0],'2026-10-01'], /invalida/);
            await denied('SELECT f_get_compensacion_evento_operaciones(-1,NULL,$1)', ['00000000'], /no existe/);
        }
        // Evento sintetico sin operaciones: comprobar que no se puede aprobar ni vincular IDs inventados.
        const actor = actors[0]; await claims(actor);
        const event = (await c.query("INSERT INTO tb_compensacion_evento(id_tipo_evento,id_colaborador_beneficiario,fecha_evento,periodo_imputacion,datos,estado_evento,id_usuario_registra) SELECT id,$1,'2095-01-02','2095-01-01','{\"cliente_documento\":\"00000000\"}','PENDIENTE',$2 FROM tb_compensacion_evento_tipo WHERE codigo='CALIFICACION_PRESENCIAL' RETURNING id", [actor.colaborador,actor.id])).rows[0];
        assert.ok(event);
        await denied('SELECT f_private_compensacion_atc_trazabilidad_validar($1)', [event.id], /operacion pagada/);
        await denied('SELECT f_post_compensacion_evento_operacion_vincular($1,-1,$2)', [event.id,'javascript:alert(1)'], /HTTPS/);
        await denied('SELECT f_post_compensacion_evento_operacion_vincular($1,-1,$2)', [event.id,'https://pancake.vn/test'], /no esta pagada/);
        const paid = (await c.query("SELECT d FROM tb_operacion_proceso op CROSS JOIN LATERAL f_private_compensacion_atencion_operacion(op.id) d WHERE op.id_operacion_padre IS NULL AND d->>'pagada'='true' AND d->>'dni' ~ '^[0-9]{8}$' LIMIT 1")).rows[0]?.d;
        assert.ok(paid, 'Falta operacion pagada en desarrollo para comprobar vinculacion');
        await c.query("UPDATE tb_compensacion_evento SET datos=datos||jsonb_build_object('cliente_documento',$2::text) WHERE id=$1", [event.id, paid.dni]);
        const options = (await c.query('SELECT f_get_compensacion_evento_operaciones($1,$2,$3) v', [event.id,paid.codigo,paid.dni])).rows[0].v;
        assert.ok(options.items.some((op) => String(op.id)===String(paid.id)));
        await denied('SELECT f_private_compensacion_atc_trazabilidad_validar($1)', [event.id], /operacion pagada/);
        await c.query('SELECT f_post_compensacion_evento_operacion_vincular($1,$2,$3)', [event.id,paid.id,'https://pancake.vn/test']);
        await c.query('SELECT f_private_compensacion_atc_trazabilidad_validar($1)', [event.id]);
        await c.query('SELECT f_post_compensacion_evento_operacion_vincular($1,$2,$3)', [event.id,paid.id,'https://pancake.vn/test']);
        const references = (await c.query("SELECT count(*)::int total FROM tb_compensacion_evento_referencia WHERE id_evento=$1", [event.id])).rows[0];
        assert.equal(references.total,2,'La vinculacion repetida debe ser idempotente');
        // El contrato de Referido conserva numero_documento, no cliente_documento.
        await c.query("UPDATE tb_compensacion_evento SET datos=(datos-'cliente_documento')||jsonb_build_object('numero_documento',$2::text) WHERE id=$1", [event.id,paid.dni]);
        await c.query('SELECT f_private_compensacion_atc_trazabilidad_validar($1)', [event.id]);
        await c.query('SELECT f_post_compensacion_evento_operacion_vincular($1,$2,$3)', [event.id,paid.id,'https://pancake.vn/test']);
        await denied('SELECT f_post_compensacion_evento_operacion_vincular($1,$2,$3)', [event.id,paid.id,'https://pancake.vn/other'], /Ya existe/);
        await c.query("UPDATE tb_compensacion_evento SET estado_evento='RECHAZADO' WHERE id=$1", [event.id]);
        await denied('SELECT f_post_compensacion_evento_operacion_vincular($1,$2,$3)', [event.id,paid.id,'https://pancake.vn/test'], /Solo se vinculan/);
        await claims(actors[1]);
        await denied('SELECT f_get_compensacion_evento_operaciones($1,NULL,$2)', [event.id,'00000000'], /Solo|solo|acceder|propio|alcance/);
        await denied('SELECT f_post_compensacion_evento_operacion_vincular($1,-1,$2)', [event.id,'https://pancake.vn/test'], /Solo|solo|acceder|propio|alcance/);
        const acl = (await c.query("SELECT has_function_privilege('anon','public.f_get_compensacion_atc_descuentos(text,date,integer,integer)','EXECUTE') anon,has_function_privilege('authenticated','public.f_private_compensacion_atc_trazabilidad_validar(bigint)','EXECUTE') helper")).rows[0];
        assert.equal(acl.anon, false); assert.equal(acl.helper, false);
        await c.query('ROLLBACK');
        console.log('PASS: 14 consultas personales, allowlist, paginacion, aprobacion sin vinculo, URL insegura, operacion inexistente, vinculacion positiva e idempotente, conversacion inmutable, estado rechazado, aislamiento entre dos ATC y ACL. Fixtures revertidos.');
        if (process.argv.includes('--apply-development')) {
            const dir = artifactDir('atc-conceptos-backup');
            const backup = await c.query("SELECT p.oid::regprocedure::text firma,pg_get_functiondef(p.oid) definicion,p.proacl::text acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=ANY($1::text[])", [['f_private_compensacion_atencion_operacion','f_post_tb_compensacion_evento_resolver','f_get_compensacion_atc_descuentos','f_get_compensacion_evento_operaciones','f_post_compensacion_evento_operacion_vincular','f_private_compensacion_atc_trazabilidad_validar','f_post_compensacion_atencion_trazable']]);
            fs.writeFileSync(path.join(dir, 'funciones-anteriores.json'), JSON.stringify(backup.rows,null,2));
            await c.query('BEGIN'); await install(); await c.query('COMMIT');
            await c.query("NOTIFY pgrst, 'reload schema'");
            console.log('Funciones instaladas solo en desarrollo. Sin datos economicos o permisos modificados.');
        }
    } catch (error) { await c.query('ROLLBACK').catch(() => {}); console.error(error.message); process.exitCode = 1; }
    finally { await c.end(); }
})();
