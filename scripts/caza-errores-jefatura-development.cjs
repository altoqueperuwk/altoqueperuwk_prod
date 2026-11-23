// Instala únicamente SQL111 en desarrollo y verifica los menús/permisos creados.
const fs = require('node:fs');
const path = require('node:path');
const { connection, artifactDir } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');

const pgModule = process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg';
const client = connection(pgModule);
const sql = fs.readFileSync('backend/backend_implementacion/111.compensaciones_jefatura_caza_errores.sql', 'utf8');
const expectedSystemId = '7666007964130682852';
const routes = [
  '/compensaciones/auditoria-activa/mal-flujo-safetypay',
  '/compensaciones/auditoria-activa/conversacion-proceso',
  '/compensaciones/auditoria-activa/error-registro',
];

async function run() {
  await client.connect();
  let committed = false;
  try {
    const systemId = (await client.query('SELECT system_identifier::text FROM pg_control_system()')).rows[0]?.system_identifier;
    if (systemId !== expectedSystemId) throw new Error('El servidor no coincide con la base de desarrollo autorizada. No se aplicó SQL111.');

    const admin = (await client.query(`
      SELECT u.auth_user_id
      FROM public.tb_usuario u
      JOIN public.tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO'
      WHERE u.auth_user_id IS NOT NULL AND (u.id_rol=1 OR coalesce(u.flag_super_admin,false))
      ORDER BY (u.id_rol=1) DESC,u.id LIMIT 1
    `)).rows[0];
    if (!admin?.auth_user_id) throw new Error('No hay una cuenta administrativa activa para aplicar SQL111.');

    await client.query('BEGIN');
    await client.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [
      admin.auth_user_id,
      JSON.stringify({ sub: admin.auth_user_id, role: 'authenticated' }),
    ]);
    await client.query(sql);

    const installed = (await client.query(`
      SELECT pm.ruta,pm.nombre,count(DISTINCT pu.id_usuario) FILTER (WHERE ep.id IS NOT NULL)::int AS usuarios_con_permiso
      FROM public.tb_permiso_menu pm
      LEFT JOIN public.tb_permiso_usuario pu ON pu.id_permiso_menu=pm.id
      LEFT JOIN public.tb_estado ep ON ep.id=pu.id_estado AND upper(btrim(ep.nombre))='ACTIVO'
      WHERE pm.ruta=ANY($1::text[])
      GROUP BY pm.id,pm.ruta,pm.nombre
      ORDER BY pm.ruta
    `, [routes])).rows;
    if (installed.length !== routes.length || installed.some(row => row.usuarios_con_permiso < 1))
      throw new Error('Faltan menús o permisos activos de Jefatura; se revierte SQL111.');

    await client.query('COMMIT');
    committed = true;
    const artifact = artifactDir('caza-errores-jefatura');
    fs.writeFileSync(path.join(artifact, 'resultado.json'), JSON.stringify({
      installed: true,
      environment: 'development',
      systemIdentifier: systemId,
      menus: installed,
      routes,
    }, null, 2));
    console.log(JSON.stringify({ installed: true, environment: 'development', menus: installed, artifact }, null, 2));
  } catch (error) {
    if (!committed) await client.query('ROLLBACK').catch(() => {});
    throw error;
  } finally {
    await client.end();
  }
}

run().catch(error => {
  console.error(error instanceof Error ? error.message : String(error));
  process.exitCode = 1;
});
