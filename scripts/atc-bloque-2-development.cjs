'use strict';
// Desarrollo exclusivamente. Por defecto prueba la migración y hace ROLLBACK.
// --apply instala solo SQL80 después del preflight, sin cambiar datos económicos.
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const assert = require('node:assert/strict');
const { connection, artifactDir, root } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const apply = process.argv.includes('--apply');
const c = connection(path.join(os.tmpdir(), 'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const sql = fs.readFileSync(path.join(root, 'backend/backend_implementacion/80.compensaciones_atc_tiktok_opcion.sql'), 'utf8');
const route = '/compensaciones/otros-bonos/tiktok_live';
const contextRoute = '/compensaciones/atenciones';
const names = ['f_private_compensacion_contexto', 'f_private_compensacion_atc_ruta_permitida'];
const scalar = async (s, args = []) => (await c.query(s, args)).rows[0]?.v;
const claims = async user => c.query("select set_config('request.jwt.claim.sub',$1,true), set_config('request.jwt.claims',$2,true)", [user, JSON.stringify({ sub: user, role: 'authenticated' })]);
const otherRoles = () => scalar(`select md5(coalesce(jsonb_agg(to_jsonb(pu) order by pu.id),'[]'::jsonb)::text) v
 from tb_permiso_usuario pu join tb_usuario u on u.id=pu.id_usuario where u.id_rol<>4 or coalesce(u.flag_super_admin,false)`);
(async () => {
    let started = false;
    await c.connect();
    try {
        assert.ok((c.connectionParameters.host + ' ' + c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'), 'solo proyecto desarrollo autorizado');
        const dir = artifactDir('atc-bloque-2-sql80');
        await c.query("begin; set local lock_timeout='3s'; set local statement_timeout='45s'"); started = true;
        const backup = (await c.query("select oid::regprocedure::text firma, pg_get_functiondef(oid) definicion, proacl::text acl from pg_proc where pronamespace='public'::regnamespace and proname=any($1::text[]) order by proname", [names])).rows;
        assert.equal(backup.length, 2, 'contrato único previo');
        fs.writeFileSync(path.join(dir, 'funciones-antes.json'), JSON.stringify(backup, null, 2));
        const admin = await scalar("select auth_user_id v from tb_usuario u join tb_estado e on e.id=u.id_estado where (u.id_rol=1 or coalesce(u.flag_super_admin,false)) and upper(btrim(e.nombre))='ACTIVO' and auth_user_id is not null order by u.id limit 1");
        assert.ok(admin, 'actor administrativo de desarrollo'); await claims(admin);
        const nonAtc = await otherRoles();
        const policyBefore = await scalar('select f_private_compensacion_atc_ruta_permitida($1) v', [route]);
        await c.query(sql.replace(/^BEGIN;\s*$/m, '').replace(/^COMMIT;\s*$/m, ''));
        assert.equal(await scalar('select f_private_compensacion_atc_ruta_permitida($1) v', [route]), true);
        assert.equal(await otherRoles(), nonAtc, 'permisos de otros roles intactos');
        const contextAcl = await scalar("select proacl::text v from pg_proc where oid='public.f_private_compensacion_contexto(varchar,varchar)'::regprocedure");
        assert.equal(contextAcl, backup.find(f => f.firma.startsWith('f_private_compensacion_contexto(')).acl, 'ACL de contexto conservada');
        const actors = (await c.query(`select u.auth_user_id from tb_usuario u join tb_estado e on e.id=u.id_estado
          where u.id_rol=4 and not coalesce(u.flag_super_admin,false) and u.auth_user_id is not null and upper(btrim(e.nombre))='ACTIVO'
          and exists(select 1 from tb_permiso_usuario pu join tb_permiso_menu pm on pm.id=pu.id_permiso_menu
             where pu.id_usuario=u.id and pu.id_estado=u.id_estado and pm.id_estado=u.id_estado and pm.ruta=$1)`, [contextRoute])).rows;
        assert.ok(actors.length, 'ATC de prueba disponible');
        let checked = 0;
        for (const user of actors) {
            await claims(user.auth_user_id);
            // Navegación pública: identidad propia, sin nombres/documentos en el artefacto.
            const id = await scalar('select id v from tb_usuario where auth_user_id=$1', [user.auth_user_id]);
            const nav = await scalar('select f_get_tb_navegacion_x_usuario($1) v', [id]);
            assert.ok(nav.rutas_permitidas.includes(route), 'TikTok visible sin alias');
            assert.ok(!nav.rutas_permitidas.includes('/compensaciones/liquidaciones'));
            checked++;
        }
        await claims(admin);
        // Reintento no duplica permisos ni historia.
        const count = await scalar('select count(*)::int v from tb_permiso_usuario');
        await c.query(sql.replace(/^BEGIN;\s*$/m, '').replace(/^COMMIT;\s*$/m, ''));
        assert.equal(await scalar('select count(*)::int v from tb_permiso_usuario'), count);
        await c.query(apply ? 'commit' : 'rollback'); started = false;
        if (!apply) assert.equal(await scalar('select f_private_compensacion_atc_ruta_permitida($1) v', [route]), policyBefore, 'rollback restaurado');
        const result = { development: true, applied: apply, rollback: !apply, checked, otherRolesUnchanged: true, idempotent: true };
        fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(result, null, 2));
        console.log(JSON.stringify(result)); console.log(path.relative(root, dir));
    } finally {
        if (started) await c.query('rollback').catch(() => {});
        await c.end();
    }
})().catch(error => { console.error(error.code || error.message); process.exitCode = 1; });
