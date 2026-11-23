// Solo desarrollo. Por defecto ROLLBACK; --apply confirma despues de todas las verificaciones.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { connection, root, artifactDir, hash } = require('./db-development.cjs');
const affected = {
  '01.core_catalogos_permisos.sql': ['f_private_compensacion_atc_ruta_permitida', 'f_private_permiso_usuario_atc_validar', 'f_post_tb_permiso_usuario', 'f_patch_tb_permiso_usuario', 'f_put_tb_permiso_usuario_lote'],
  '20.compensaciones_seguridad_personal_funciones.sql': ['f_private_compensacion_contexto'],
  '27.compensaciones_evidencias_funciones.sql': ['f_get_compensacion_tarjeta_contexto'],
};
const migrationFile = '42.compensaciones_atc_perfil_permisos.sql';
const read = file => fs.readFileSync(path.join(root, 'backend/backend_implementacion', file), 'utf8');
async function run() {
  const c = connection(process.argv[2]);
  const apply = process.argv.includes('--apply');
  const dir = artifactDir('atc-perfil');
  const report = { environment: 'development', applied: false, checks: [], hashes: {} };
  await c.connect();
  try {
    await c.query('BEGIN');
    await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
    const users = (await c.query('SELECT id,id_rol,flag_super_admin,auth_user_id FROM tb_usuario WHERE id=ANY($1::bigint[]) ORDER BY id', [[15,20,24,30]])).rows;
    assert.equal(users.find(u => u.id == 20)?.id_rol, '1');
    for (const id of [24,30]) assert.equal(Number(users.find(u => u.id == id)?.id_rol), 4, `Usuario QA ${id} debe ser ATC`);
    const before = (await c.query('SELECT pu.* FROM tb_permiso_usuario pu ORDER BY pu.id')).rows;
    const signatures = Object.values(affected).flat();
    const functions = (await c.query("SELECT p.proname,pg_get_functiondef(p.oid) definition,p.proacl::text privileges FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=ANY($1::text[])", [signatures])).rows;
    fs.writeFileSync(path.join(dir, 'respaldo.private.json'), JSON.stringify({ permissions: before, functions }, null, 2));
    const statements = [];
    for (const [file, names] of Object.entries(affected)) {
      const source = read(file);
      report.hashes[file] = hash(source);
      for (const name of names) {
        const definition = source.match(new RegExp(`CREATE OR REPLACE FUNCTION public\\.${name}\\([\\s\\S]*?\\n\\$\\$;`))?.[0];
        assert.ok(definition, `Definicion ausente: ${name}`);
        statements.push(definition);
      }
    }
    statements.push('REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_ruta_permitida(text) FROM PUBLIC,anon,authenticated;');
    statements.push('REVOKE ALL ON FUNCTION public.f_private_permiso_usuario_atc_validar(bigint,bigint[]) FROM PUBLIC,anon,authenticated;');
    statements.push('REVOKE ALL ON FUNCTION public.f_get_compensacion_tarjeta_contexto() FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tarjeta_contexto() TO authenticated;');
    const migration = read(migrationFile);
    report.hashes[migrationFile] = hash(migration);
    fs.writeFileSync(path.join(dir, 'despliegue.sql'), '-- Requiere respaldo y contexto auth.uid() de administrador autorizado. No aplicar automaticamente en produccion.\nBEGIN;\n' + statements.join('\n\n') + '\n\n' + migration + "\nNOTIFY pgrst,'reload schema';\nCOMMIT;\n");
    for (const sql of statements) await c.query(sql);
    const actor = async (id, authenticated = true) => {
      await c.query('RESET ROLE');
      const u = users.find(row => row.id == id);
      assert.ok(u?.auth_user_id, `Usuario QA ${id} sin Auth`);
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [u.auth_user_id, JSON.stringify({ sub: u.auth_user_id, role: 'authenticated' })]);
      if (authenticated) await c.query('SET LOCAL ROLE authenticated');
    };
    const denied = async (sql, args = [], match = /permiso|perfil|alcance|administrador|permission denied|corresponde/i) => {
      await c.query('SAVEPOINT denied');
      let error;
      try { await c.query(sql, args); } catch (e) { error = e; }
      await c.query('ROLLBACK TO SAVEPOINT denied');
      assert.match(error?.message ?? '', match, `Debia denegar: ${sql}; resultado: ${error?.message ?? 'permitido'}`);
    };
    // Las restricciones deben funcionar aun antes de limpiar permisos antiguos.
    const blocked = ['INCIDENCIAS','CIERRES','CONFIGURACION','REPORTES','BONO:LIDERAZGO_SUBORDINADO','BONO:RECUPERACION_CLIENTE','BONO:REPORTE_ABANDONO','BONO:VIDEO_VIRAL','BONO:ALERTA_TEMPRANA'];
    for (const id of [24,30]) {
      await actor(id, false);
      for (const resource of blocked) await denied("SELECT f_private_compensacion_contexto($1,'CONSULTAR')", [resource]);
      for (const resource of ['EVIDENCIAS','BONO:COLABORADOR_MES_ATENCIONES','BONO:META_SEDE_SAFETYPAY','BONO:BONO_PUNTUALIDAD','CALIFICACIONES']) {
        await denied("SELECT f_private_compensacion_contexto($1,'REGISTRAR')", [resource]);
      }
      for (const resource of ['REFERIDOS','LLAMADAS','TARJETAS','ASISTENCIA']) {
        const ctx = (await c.query("SELECT f_private_compensacion_contexto($1,'REGISTRAR') v", [resource])).rows[0].v;
        assert.equal(ctx.alcance, 'PROPIO');
        assert.equal(ctx.puede_aprobar, false);
      }
      await actor(id);
      await denied('SELECT f_get_tb_compensacion_plan()');
      await denied("SELECT f_post_tb_asistencia_carga('QA no importar','qa://no-importar',repeat('0',64))");
      await denied('SELECT f_get_tb_asistencia_carga()');
      await c.query('SELECT f_get_compensacion_puntualidad(CURRENT_DATE)');
      await c.query('SELECT f_get_compensacion_referido_contexto()');
      const cards = (await c.query('SELECT f_get_compensacion_tarjeta_contexto() v')).rows[0].v;
      assert.equal(cards.puede_registrar,true);
      assert.equal(cards.puede_aprobar,false);
      report.checks.push(`ATC ${id}: rutas excluidas y altas automaticas denegadas; alcance propio y solicitudes permitidos; importacion/configuracion denegadas`);
    }
    await actor(20, false);
    const allBefore = JSON.stringify(before.filter(row => !users.some(u => u.id == row.id_usuario && Number(u.id_rol) === 4)));
    await c.query(migration);
    const firstCount = (await c.query('SELECT count(*)::int n FROM tb_permiso_usuario_his')).rows[0].n;
    await c.query(migration);
    assert.equal((await c.query('SELECT count(*)::int n FROM tb_permiso_usuario_his')).rows[0].n, firstCount, 'Repetir migracion no agrega cambios');
    const after = (await c.query('SELECT pu.* FROM tb_permiso_usuario pu ORDER BY pu.id')).rows;
    assert.equal(after.length, before.length, 'No borrar ni agregar asignaciones');
    assert.deepEqual(after.map(row => row.id), before.map(row => row.id));
    // Todos los usuarios no ATC se comparan, no solo las cuentas QA.
    const advisorIds = new Set((await c.query('SELECT id FROM tb_usuario WHERE id_rol=4 AND NOT coalesce(flag_super_admin,false)')).rows.map(u=>u.id));
    assert.deepEqual(after.filter(row=>!advisorIds.has(row.id_usuario)),before.filter(row=>!advisorIds.has(row.id_usuario)));
    for (const row of after) {
      const original = before.find(p => p.id === row.id);
      if (JSON.stringify(original) !== JSON.stringify(row)) {
        assert.ok(advisorIds.has(row.id_usuario));
        const meta = (await c.query('SELECT pm.ruta,e.nombre estado FROM tb_permiso_menu pm,tb_estado e WHERE pm.id=$1 AND e.id=$2', [row.id_permiso_menu,row.id_estado])).rows[0];
        assert.equal(meta.estado.toUpperCase(),'INACTIVO');
        assert.equal((await c.query('SELECT f_private_compensacion_atc_ruta_permitida($1) v',[meta.ruta])).rows[0].v,false);
      }
    }
    report.permissionsDeactivated = after.filter(row=>JSON.stringify(row)!==JSON.stringify(before.find(p=>p.id===row.id))).length;
    report.checks.push('Migracion idempotente; IDs e historial conservados; otros perfiles intactos; no concede rutas');
    const forbiddenMenu = (await c.query("SELECT id FROM tb_permiso_menu WHERE ruta='/compensaciones/configuracion'" )).rows[0].id;
    const forbiddenPermission = after.find(row=>row.id_usuario==24 && row.id_permiso_menu==forbiddenMenu)?.id;
    await actor(20);
    await denied('SELECT f_put_tb_permiso_usuario_lote(24,ARRAY[$1]::bigint[],20)',[forbiddenMenu],/perfil/);
    await denied('SELECT f_post_tb_permiso_usuario(24,$1,1,20)',[forbiddenMenu],/perfil/);
    assert.ok(forbiddenPermission,'Cuenta QA debe conservar la asignacion inactiva para probar reactivacion');
    await denied('SELECT f_patch_tb_permiso_usuario($1,p_id_estado=>1,p_id_usuario_registra=>20)',[forbiddenPermission],/perfil/);
    report.checks.push('Alta, lote y reactivacion no permiten asignar rutas excluidas a ATC');
    await actor(20, false);
    assert.equal((await c.query("SELECT f_private_compensacion_contexto('CONFIGURACION','CONFIGURAR') v")).rows[0].v.alcance,'GLOBAL');
    await actor(15, false);
    assert.equal((await c.query("SELECT f_private_compensacion_contexto('REFERIDOS','REGISTRAR') v")).rows[0].v.alcance,'SEDE');
    report.checks.push('Administrador y jefe mantienen capacidades y alcance previos');
    await c.query('RESET ROLE');
    await c.query("NOTIFY pgrst,'reload schema'");
    await c.query(apply ? 'COMMIT' : 'ROLLBACK');
    report.applied = apply;
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify({...report,artifacts:path.relative(root,dir)},null,2));
  } catch (error) {
    await c.query('ROLLBACK');
    fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,error:error.message},null,2));
    throw error;
  } finally { await c.end(); }
}
run().catch(error=>{console.error(error.message);process.exitCode=1;});
