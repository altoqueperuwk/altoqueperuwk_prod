// Destino: desarrollo exclusivamente. Sin --apply, todo termina en ROLLBACK.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { connection, root, artifactDir, hash } = require('./db-development.cjs');

const affected = {
  '01.core_catalogos_permisos.sql': ['f_private_compensacion_atc_ruta_permitida', 'f_private_permiso_usuario_atc_validar', 'f_post_tb_permiso_usuario', 'f_patch_tb_permiso_usuario', 'f_put_tb_permiso_usuario_lote'],
  '20.compensaciones_seguridad_personal_funciones.sql': ['f_private_compensacion_contexto', 'f_private_compensacion_evento_contexto'],
  '27.compensaciones_evidencias_funciones.sql': [
    'f_private_compensacion_evento_validar_alcance', 'f_get_tb_compensacion_evento_tipo',
    'f_get_compensacion_evidencia_colaboradores',
    'f_get_tb_compensacion_evento', 'f_post_tb_compensacion_evento',
    'f_get_compensacion_llamada_contexto', 'f_post_compensacion_llamada',
    'f_get_compensacion_tarjeta_contexto',
    'f_post_compensacion_tarjeta_tercero', 'f_get_compensacion_calificaciones',
  ],
  '28.compensaciones_referidos_funciones.sql': ['f_private_compensacion_referido_confirmar', 'f_get_tb_compensacion_referido', 'f_post_tb_compensacion_referido', 'f_post_compensacion_referido'],
  '37.compensaciones_llamadas_roles.sql': ['f_private_compensacion_llamada_contexto'],
  '35.compensaciones_calificaciones_publicas.sql': ['f_get_compensacion_calificacion_asesores', 'f_post_compensacion_calificacion_enlace'],
  '38.compensaciones_referidos_operaciones_consulta.sql': ['f_get_compensacion_referido_contexto', 'f_get_compensacion_referido_operaciones', 'f_post_compensacion_referido_declaracion'],
  '39.compensaciones_referidos_reversion.sql': ['f_post_compensacion_referido_revertir'],
  '40.compensaciones_puntualidad_automatica.sql': ['f_get_compensacion_puntualidad'],
};
const readSql = file => fs.readFileSync(path.join(root, 'backend/backend_implementacion', file), 'utf8');
const migration = readSql('41.compensaciones_menu_permisos_alineacion.sql').replace(/^BEGIN;\s*$/m, '').replace(/^COMMIT;\s*$/m, '');
const validation = fs.readFileSync(path.join(root, 'backend/backend_pruebas/21.validar_compensaciones_menu_permisos.sql'), 'utf8');

async function run() {
  const c = connection(process.argv[2]);
  const apply = process.argv.includes('--apply');
  const dir = artifactDir('menu-permisos');
  const report = { environment: 'development', applied: false, checks: [], hashes: {} };
  await c.connect();
  try {
    await c.query('BEGIN');
    const before = {};
    for (const table of ['tb_permiso_menu', 'tb_permiso_usuario', 'tb_permiso_menu_his', 'tb_permiso_usuario_his']) {
      before[table] = (await c.query(`SELECT * FROM public.${table} ORDER BY id`)).rows;
    }
    before.functions = (await c.query(`SELECT p.proname, pg_get_functiondef(p.oid) AS definition,
      p.proacl::text AS privileges FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
      WHERE n.nspname='public' AND p.proname=ANY($1::text[])`, [[...Object.values(affected).flat(), 'f_get_tb_navegacion_x_usuario']])).rows;
    fs.writeFileSync(path.join(dir, 'respaldo.json'), JSON.stringify(before, null, 2));

    // Artefacto autocontenido para revisión y despliegue posterior en producción.
    const statements = [];
    for (const [file, names] of Object.entries(affected)) {
      const source = readSql(file);
      report.hashes[file] = hash(source);
      for (const name of names) {
        const definition = source.match(new RegExp(`CREATE OR REPLACE FUNCTION public\\.${name}\\([\\s\\S]*?\\n\\$\\$;`))?.[0];
        assert.ok(definition, `Falta la definición ${name} en ${file}`);
        statements.push(definition);
      }
    }
    statements.push('REVOKE ALL ON FUNCTION public.f_private_compensacion_evento_contexto(bigint,character varying) FROM PUBLIC,anon,authenticated;');
    statements.push('REVOKE ALL ON FUNCTION public.f_private_compensacion_atc_ruta_permitida(text) FROM PUBLIC,anon,authenticated;');
    statements.push('REVOKE ALL ON FUNCTION public.f_private_permiso_usuario_atc_validar(bigint,bigint[]) FROM PUBLIC,anon,authenticated;');
    statements.push('REVOKE ALL ON FUNCTION public.f_get_compensacion_tarjeta_contexto() FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.f_get_compensacion_tarjeta_contexto() TO authenticated;');
    statements.push('REVOKE ALL ON FUNCTION public.f_get_compensacion_evidencia_colaboradores() FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.f_get_compensacion_evidencia_colaboradores() TO authenticated;');
    statements.push(migration);
    statements.push(validation);
    statements.push("NOTIFY pgrst, 'reload schema';");
    const deployment = `-- Generado desde fuentes revisadas. Aplicar con ON_ERROR_STOP; requiere respaldos del destino.\nBEGIN;\n${statements.join('\n\n')}\nCOMMIT;\n`;
    fs.writeFileSync(path.join(dir, 'despliegue.sql'), deployment);
    for (const statement of statements) await c.query(statement);
    const keptIds = new Set((await c.query('SELECT id FROM tb_permiso_usuario')).rows.map(row => row.id));
    assert.ok(before.tb_permiso_usuario.every(row => keptIds.has(row.id)), 'La migración debe conservar todas las asignaciones originales');
    report.checks.push('Catálogo activo, categorías y rutas validados por SQL');
    report.checks.push('Todas las asignaciones originales conservan sus IDs');

    await c.query('SAVEPOINT permission_checks');
    const actor = async id => {
      await c.query('RESET ROLE');
      const user = (await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1', [id])).rows[0];
      assert.ok(user?.auth_user_id, `Falta usuario QA ${id}`);
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true), set_config('request.jwt.claims',$2,true)",
        [user.auth_user_id, JSON.stringify({ sub: user.auth_user_id, role: 'authenticated' })]);
      await c.query('SET LOCAL ROLE authenticated');
    };
    const denied = async (sql, params = []) => {
      await c.query('SAVEPOINT expected_denial');
      let error;
      try { await c.query(sql, params); } catch (cause) { error = cause; }
      await c.query('ROLLBACK TO SAVEPOINT expected_denial');
      assert.match(error?.message ?? '', /acceso|permiso|administrador|rutas delegadas|permission denied/i, `Debe denegar ${sql}: ${error?.message ?? 'sin error'}`);
    };
    const referredId = (await c.query("SELECT id FROM tb_permiso_menu WHERE ruta='/compensaciones/referidos'")).rows[0].id;
    const callId = (await c.query("SELECT id FROM tb_permiso_menu WHERE ruta='/compensaciones/llamadas'")).rows[0].id;
    await actor(20);
    await c.query('SELECT f_put_tb_permiso_usuario_lote(24,$1,20)', [[referredId]]);
    await actor(24);
    const nav = (await c.query('SELECT f_get_tb_navegacion_x_usuario(24) v')).rows[0].v;
    assert.deepEqual(nav.rutas_permitidas, ['/compensaciones/referidos']);
    assert.equal(nav.menus[0].nombre, 'Gestión comercial');
    await c.query('SELECT f_get_tb_compensacion_referido()');
    await c.query('SELECT f_get_compensacion_referido_contexto()');
    await c.query('SELECT f_get_tb_compensacion_evento_tipo()');
    const collaborators = (await c.query('SELECT f_get_compensacion_evidencia_colaboradores() v')).rows[0].v;
    assert.ok(collaborators.every(row => Object.keys(row).every(key => ['id','nombre_completo','numero_documento'].includes(key))));
    for (const sql of [
      'SELECT f_get_compensacion_llamadas_contexto()',
      'SELECT f_get_compensacion_calificaciones()',
      "SELECT f_get_tb_compensacion_evento(p_categoria=>'TARJETA_TERCERO')",
      'SELECT f_get_tb_compensacion_evento()',
      "SELECT f_get_compensacion_puntualidad('2026-10-01')",
      "SELECT f_post_compensacion_tarjeta_tercero('99990001','QA',CURRENT_DATE,'QA',gen_random_uuid())",
      "SELECT f_post_tb_compensacion_evento(p_id_tipo_evento=>(SELECT (v->>'id')::bigint FROM f_get_tb_compensacion_evento_tipo(p_categoria=>'TARJETA_TERCERO') v LIMIT 1),p_fecha_evento=>now())",
      'SELECT f_put_tb_permiso_usuario_lote(24,ARRAY[]::bigint[],24)',
      'SELECT f_post_tb_permiso_usuario(24,$1,1,24)',
    ]) await denied(sql, sql.includes('$1') ? [callId] : []);
    const permissionId = (await c.query('SELECT (v->>\'id\')::bigint id FROM f_get_tb_permiso_usuario(p_id_usuario=>24) v LIMIT 1')).rows[0].id;
    await denied('SELECT f_patch_tb_permiso_usuario($1,p_id_permiso_menu=>$2)', [permissionId,callId]);
    report.checks.push('Asesor: una ruta autorizada; otras pantallas y RPC denegadas; sin autoasignación');

    await actor(20);
    await c.query('SELECT f_put_tb_permiso_usuario_lote(24,$1,20)', [[callId]]);
    await actor(24);
    await c.query('SELECT f_get_compensacion_llamadas_contexto()');
    await c.query("SELECT f_get_tb_compensacion_evento(p_categoria=>'LLAMADA')");
    await denied('SELECT f_get_tb_compensacion_referido()');
    await denied('SELECT f_get_compensacion_referido_contexto()');
    report.checks.push('Asesor: Llamadas funciona sin Evidencias y revocar Referidos deniega sus RPC');

    await actor(20);
    await c.query('RESET ROLE');
    const registryId = (await c.query("SELECT id FROM tb_permiso_menu WHERE ruta='/compensaciones/evidencias'")).rows[0].id;
    await actor(20);
    await c.query('SELECT f_put_tb_permiso_usuario_lote(24,$1,20)', [[registryId]]);
    await actor(24);
    const registry = (await c.query('SELECT f_get_tb_compensacion_evento() v')).rows[0].v;
    if (registry.items[0]) await c.query('SELECT f_get_tb_compensacion_evento(p_id=>$1)', [registry.items[0].id]);
    await denied("SELECT f_post_compensacion_tarjeta_tercero('99990001','QA',CURRENT_DATE,'QA',gen_random_uuid())");
    report.checks.push('Todos los registros: bandeja y detalle disponibles sin habilitar registro por tipo');

    await c.query('RESET ROLE');
    await c.query(migration);
    assert.equal((await c.query('SELECT count(*)::int n FROM tb_permiso_usuario WHERE id_usuario=24 AND id_permiso_menu=$1', [referredId])).rows[0].n, 0);
    report.checks.push('Reejecutar la migración no restaura accesos revocados');
    await actor(15);
    await denied('SELECT f_put_tb_permiso_usuario_lote(20,ARRAY[]::bigint[],15)');
    await denied('SELECT f_put_tb_permiso_usuario_lote(24,$1,15)', [[referredId]]);
    report.checks.push('Jefe: no puede asignar permisos fuera de sus usuarios delegados');
    await actor(20);
    await c.query('RESET ROLE');
    await c.query("SELECT f_private_compensacion_contexto('REFERIDOS','APROBAR')");
    report.checks.push('Administrador: mantiene aprobación y gestión de accesos');
    await c.query('ROLLBACK TO SAVEPOINT permission_checks');
    await c.query(validation);
    await c.query(apply ? 'COMMIT' : 'ROLLBACK');
    report.applied = apply;
    report.hashes['41.compensaciones_menu_permisos_alineacion.sql'] = hash(readSql('41.compensaciones_menu_permisos_alineacion.sql'));
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ ...report, artifacts: path.relative(root, dir) }, null, 2));
  } catch (error) {
    await c.query('ROLLBACK');
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify({ ...report, error: error.message }, null, 2));
    throw error;
  } finally { await c.end(); }
}
run().catch(error => { console.error(error.stack); process.exitCode = 1; });
