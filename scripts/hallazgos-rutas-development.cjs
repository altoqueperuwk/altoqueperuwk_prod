// Desarrollo exclusivamente. Sin --apply, todas las modificaciones se revierten.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { connection, artifactDir, hash } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const client = connection(process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const dir = 'backend/backend_implementacion/';
const sourceNames = ['97.compensaciones_administracion_incidencias_auditoria.sql', '110.compensaciones_jefatura_alcance_pdf.sql', '111.compensaciones_jefatura_caza_errores.sql', '112.compensaciones_caza_errores_sin_evidencia.sql', '113.compensaciones_hallazgos_rutas_directas.sql'];
const sources = sourceNames.map(name => fs.readFileSync(dir + name, 'utf8').replaceAll('\r\n', '\n'));
const definitions = text => [...text.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)\([\s\S]*?AS (\$[a-zA-Z_]*\$)([\s\S]*?)\2\s*;/g)].map(m => ({ name: m[1], body: m[3].trim() }));
const affected = [...new Set(sources.slice(-2).flatMap(s => definitions(s).map(f => f.name)))];
const routes = ['/compensaciones/mal-flujo-safetypay', '/compensaciones/conversacion-al-aire', '/compensaciones/error-registro-codigo'];
const oldRoutes = ['/compensaciones/auditoria-activa/mal-flujo-safetypay', '/compensaciones/auditoria-activa/conversacion-proceso', '/compensaciones/auditoria-activa/error-registro'];
const claim = sub => client.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [sub, JSON.stringify({ sub, role: 'authenticated' })]);
async function run() {
    await client.connect();
    const artifact = artifactDir('hallazgos-rutas-directas');
    try {
        assert.equal((await client.query('SELECT system_identifier::text AS id FROM pg_control_system()')).rows[0].id, '7666007964130682852', 'Servidor distinto de desarrollo autorizado');
        const previous = (await client.query("SELECT p.proname AS name,p.prosrc AS body,pg_get_functiondef(p.oid) AS definition,p.proacl::text AS acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=ANY($1::text[])", [affected])).rows;
        for (const f of previous) assert.ok(sources.some(s => definitions(s).some(d => d.name === f.name && d.body === f.body.trim().replaceAll('\r\n', '\n'))), `Definicion instalada inesperada: ${f.name}`);
        fs.writeFileSync(path.join(artifact, 'definiciones-previas.json'), JSON.stringify(previous, null, 2));
        const admin = (await client.query("SELECT u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE u.auth_user_id IS NOT NULL AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false)) AND upper(btrim(e.nombre))='ACTIVO' ORDER BY (u.id_rol=1) DESC,u.id LIMIT 1")).rows[0];
        assert.ok(admin?.auth_user_id, 'Falta administrador activo');
        await client.query('BEGIN');
        await claim(admin.auth_user_id);
        const permissionsBefore = (await client.query('SELECT pu.id,pu.id_usuario,pu.id_permiso_menu,pu.id_estado FROM tb_permiso_usuario pu JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu WHERE pm.ruta=ANY($1::text[]) ORDER BY pu.id', [[...routes, ...oldRoutes]])).rows;
        const othersBefore = (await client.query("SELECT pu.id,pu.id_estado FROM tb_permiso_usuario pu JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu JOIN tb_usuario u ON u.id=pu.id_usuario WHERE pm.ruta='/compensaciones/auditoria-activa' AND (u.id_rol<>3 OR coalesce(u.flag_super_admin,false)) ORDER BY pu.id")).rows;
        for (const sql of sources.slice(-2)) await client.query(sql.replace(/^BEGIN;\s*$/gm, '').replace(/^COMMIT;\s*$/gm, ''));
        const menus = (await client.query('SELECT id,ruta,nombre FROM tb_permiso_menu WHERE ruta=ANY($1::text[]) ORDER BY ruta', [routes])).rows;
        assert.equal(menus.length, 3);
        assert.equal((await client.query('SELECT count(*)::int AS n FROM tb_permiso_menu WHERE ruta=ANY($1::text[])', [oldRoutes])).rows[0].n, 0);
        const permissionsAfter = (await client.query('SELECT pu.id,pu.id_usuario,pu.id_permiso_menu,pu.id_estado FROM tb_permiso_usuario pu JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu WHERE pm.ruta=ANY($1::text[]) ORDER BY pu.id', [routes])).rows;
        assert.deepEqual(permissionsAfter, permissionsBefore, 'Cambió la asignación de permisos de las tres capturas');
        const othersAfter = (await client.query("SELECT pu.id,pu.id_estado FROM tb_permiso_usuario pu JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu JOIN tb_usuario u ON u.id=pu.id_usuario WHERE pm.ruta='/compensaciones/auditoria-activa' AND (u.id_rol<>3 OR coalesce(u.flag_super_admin,false)) ORDER BY pu.id")).rows;
        assert.deepEqual(othersAfter, othersBefore, 'Se alteraron permisos de otros perfiles');
        assert.equal((await client.query("SELECT count(*)::int n FROM tb_permiso_usuario pu JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu JOIN tb_usuario u ON u.id=pu.id_usuario JOIN tb_estado e ON e.id=pu.id_estado WHERE pm.ruta='/compensaciones/auditoria-activa' AND u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false) AND upper(btrim(e.nombre))='ACTIVO'")).rows[0].n, 0);
        const policy = (await client.query("SELECT public.f_private_compensacion_jefatura_ruta_permitida('/compensaciones/auditoria-activa') AS old, bool_and(public.f_private_compensacion_jefatura_ruta_permitida(r)) AS current FROM unnest($1::text[]) r", [routes])).rows[0];
        assert.equal(policy.old, false); assert.equal(policy.current, true);
        const managers = (await client.query("SELECT DISTINCT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_permiso_usuario pu ON pu.id_usuario=u.id JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu JOIN tb_estado e ON e.id=pu.id_estado WHERE u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false) AND u.auth_user_id IS NOT NULL AND pm.ruta=ANY($1::text[]) AND upper(btrim(e.nombre))='ACTIVO'", [routes])).rows;
        assert.ok(managers.length > 0, 'Sin jefe para verificar catálogo');
        for (const u of managers) {
            await claim(u.auth_user_id);
            await client.query('SET LOCAL ROLE authenticated');
            try {
                const nav = (await client.query('SELECT f_get_tb_navegacion_x_usuario($1) AS v', [u.id])).rows[0].v;
                assert.ok(!nav.rutas_permitidas.includes('/compensaciones/auditoria-activa'));
                assert.ok(routes.some(r => nav.rutas_permitidas.includes(r)));
                await client.query('SELECT f_get_tb_compensacion_incidencia_catalogo(NULL::bigint,NULL::date)');
            } finally { await client.query('RESET ROLE'); }
        }
        // Reaplicar SQL113 debe conservar los IDs y asignaciones.
        await claim(admin.auth_user_id);
        await client.query(sources.at(-1).replace(/^BEGIN;\s*$/gm, '').replace(/^COMMIT;\s*$/gm, ''));
        assert.deepEqual((await client.query('SELECT id,ruta,nombre FROM tb_permiso_menu WHERE ruta=ANY($1::text[]) ORDER BY ruta', [routes])).rows, menus);
        const applied = process.argv.includes('--apply');
        await client.query(applied ? 'COMMIT' : 'ROLLBACK');
        const result = { environment: 'development', applied, rollback: !applied, patches: sourceNames.slice(-2).map((file, i) => ({ file, sha256: hash(sources.slice(-2)[i]) })), checks: ['Versiones base conocidas', 'Tres rutas directas', 'IDs/permisos conservados', 'Acceso antiguo retirado solo de Jefatura', 'Otros perfiles conservados', 'Política exacta', 'Navegación y catálogo autenticado sin dependencia antigua', 'Reaplicación idempotente'], managersChecked: managers.length, menus, artifact };
        fs.writeFileSync(path.join(artifact, 'resultado.json'), JSON.stringify(result, null, 2));
        console.log(JSON.stringify(result, null, 2));
    } catch (e) { await client.query('ROLLBACK').catch(() => {}); throw e; }
    finally { await client.end(); }
}
run().catch(e => { console.error(e.message); process.exitCode = 1; });
