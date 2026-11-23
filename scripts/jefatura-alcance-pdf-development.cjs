// Pruebas de permisos con contratos reales, siempre en ROLLBACK.
// --apply instala solamente SQL110 en desarrollo después de verificar las bases.
const fs = require('node:fs');
const assert = require('node:assert/strict');
const { connection, artifactDir } = require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c = connection(process.env.COMPENSACION_PG_MODULE || 'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const base = 'backend/backend_implementacion/';
const file = '110.compensaciones_jefatura_alcance_pdf.sql';
const sql = fs.readFileSync(base + file, 'utf8');
const names = [...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)\(/g)].map(m => m[1]);
function definition(source, name) {
  const s = source.slice(source.indexOf('CREATE OR REPLACE FUNCTION public.' + name + '('));
  const m = s.match(/\bAS\s+(\$\w*\$)/i);
  return s.slice(m.index + m[0].length, s.indexOf(m[1], m.index + m[0].length)).replace(/\r\n/g, '\n').trim();
}
const sources = ['93.compensaciones_marketing_economia_revision.sql', '98.compensaciones_administracion_sueldos_cierre.sql',
  '86.compensaciones_facturacion_auditoria_operativa.sql', '97.compensaciones_administracion_incidencias_auditoria.sql',
  '97.compensaciones_administracion_incidencias_auditoria.sql', '82.compensaciones_jefatura_equipo.sql'];
async function run() {
  await c.connect();
  try {
    assert.equal((await c.query('SELECT system_identifier::text FROM pg_control_system()')).rows[0].system_identifier, '7666007964130682852');
    const backups = [];
    for (const [i, name] of names.entries()) {
      const rows = (await c.query('SELECT prosrc,pg_get_functiondef(oid) definition FROM pg_proc WHERE pronamespace=\'public\'::regnamespace AND proname=$1', [name])).rows;
      assert.equal(rows.length, 1, 'firma única de ' + name);
      const body = rows[0].prosrc.replace(/\r\n/g, '\n').trim();
      assert.ok([definition(sql, name), definition(fs.readFileSync(base + sources[i], 'utf8'), name)].includes(body), 'versión base conocida: ' + name);
      backups.push(rows[0].definition);
    }
    const checks = [];
    await c.query('BEGIN');
    try {
      await c.query(sql);
      const actor = (await c.query(`SELECT u.auth_user_id,c.id FROM public.tb_usuario u
        JOIN public.tb_compensacion_colaborador c ON c.id_usuario=u.id
        WHERE u.id_rol=3 AND NOT coalesce(u.flag_super_admin,false) AND u.auth_user_id IS NOT NULL ORDER BY c.id LIMIT 1`)).rows[0];
      assert.ok(actor);
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)", [actor.auth_user_id, JSON.stringify({ sub: actor.auth_user_id, role: 'authenticated' })]);
      const ctx = (await c.query("SELECT public.f_private_compensacion_contexto('INCIDENCIAS','CONSULTAR') r")).rows[0].r;
      assert.equal(ctx.alcance, 'SEDE');
      assert.equal(ctx.puede_aprobar, false); assert.equal(ctx.puede_revisar, false);
      checks.push('Jefatura consulta/captura Auditoría Activa sin aprobar incidencias');
      const denied = async (query, params, pattern) => {
        await c.query('SAVEPOINT rechazo');
        await assert.rejects(() => c.query(query, params), pattern);
        await c.query('ROLLBACK TO SAVEPOINT rechazo');
      };
      for (const resource of ['TARJETAS', 'EVIDENCIAS', 'BONO:ALERTA_TEMPRANA']) {
        await denied('SELECT public.f_private_compensacion_contexto($1,\'REGISTRAR\')', [resource], /no corresponde/);
      }
      checks.push('RPC bloquea Tarjetas, Evidencias genéricas y Alerta Temprana aun con permisos antiguos');
      for (const resource of ['MIS_BONOS', 'BONO:BONO_PUNTUALIDAD', 'BONO:LIDERAZGO_SUBORDINADO']) {
        assert.equal((await c.query('SELECT public.f_private_compensacion_contexto($1,\'CONSULTAR\') r', [resource])).rows[0].r.puede_consultar, true);
        await denied('SELECT public.f_private_compensacion_contexto($1,\'REGISTRAR\')', [resource], /solo se consulta/);
      }
      checks.push('resultados y bonos automáticos conservan lectura desde Resumen, sin captura');
      await c.query('SET LOCAL ROLE authenticated');
      const cat = (await c.query('SELECT public.f_get_tb_compensacion_incidencia_catalogo(NULL,NULL) r')).rows[0].r;
      assert.deepEqual(cat.tipos.map(t => t.codigo), ['AUDITORIA_ACTIVA']);
      assert.ok(cat.responsables.length);
      assert.ok(cat.responsables.every(p => Number(p.id) !== Number(actor.id)));
      checks.push('catálogo público solo ofrece Auditoría Activa y responsables ajenos al reportante');
      let responsible, selected;
      for (const person of cat.responsables) {
        const candidate = (await c.query('SELECT public.f_get_tb_compensacion_incidencia_catalogo($1,NULL) r', [person.id])).rows[0].r;
        if (candidate.penalidades.length) { responsible = person.id; selected = candidate; break; }
      }
      assert.ok(selected, 'existe un responsable con errores elegibles');
      assert.ok(selected.penalidades.length);
      assert.ok(selected.penalidades.every(p => p.monto_bono_reportante !== null && !/^JEFE_|UNIFORME|INDISCIPLINA/.test(p.codigo)));
      checks.push('catálogo excluye penalidades de jefatura, uniforme e indisciplina');
      await c.query('RESET ROLE');
      const normal = (await c.query("SELECT id FROM public.tb_compensacion_evento_tipo WHERE codigo='REPORTE_PENALIDAD'")).rows[0].id;
      const params = [normal, selected.penalidades[0].id, responsible, 'Prueba transaccional SQL110'];
      await c.query('SET LOCAL ROLE authenticated');
      await denied('SELECT public.f_post_tb_compensacion_incidencia($1,$2,$3,now(),$4)', params, /tipo de incidencia no corresponde/);
      checks.push('registro directo de penalidad se rechaza aunque el cliente omita la UI');
      params[0] = cat.tipos[0].id;
      const draft = (await c.query('SELECT public.f_post_tb_compensacion_incidencia($1,$2,$3,now(),$4) r', params)).rows[0].r;
      assert.equal(draft.estado_evento, 'BORRADOR');
      const list = (await c.query('SELECT public.f_get_tb_compensacion_incidencia() r')).rows[0].r;
      assert.ok(JSON.stringify(list).includes(String(draft.id)));
      checks.push('Jefatura sigue creando y consultando su hallazgo de auditoría');
      await c.query('RESET ROLE');
      await denied("SELECT public.f_private_compensacion_incidencia_validar_alcance($1,'APROBAR',false)", [draft.id], /permiso|Administracion/);
      checks.push('el jefe no aprueba su reporte');
      const admin = (await c.query('SELECT auth_user_id FROM public.tb_usuario WHERE id_rol=1 AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1')).rows[0];
      assert.ok(admin);
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [admin.auth_user_id]);
      const adminCatalog = (await c.query('SELECT public.f_get_tb_compensacion_incidencia_catalogo(NULL,NULL) r')).rows[0].r;
      assert.ok(adminCatalog.tipos.some(t => t.codigo === 'REPORTE_PENALIDAD'));
      checks.push('Administración conserva registro de penalidades');
    } finally { await c.query('ROLLBACK'); }
    const dir = artifactDir('jefatura-alcance-pdf');
    fs.writeFileSync(dir + '/rollback.sql', backups.join('\n\n'));
    if (process.argv.includes('--apply')) {
      await c.query('BEGIN');
      try { await c.query(sql); await c.query('COMMIT'); }
      catch (e) { await c.query('ROLLBACK'); throw e; }
    }
    const report = { checks: checks.length, results: checks, appliedDevelopment: process.argv.includes('--apply'), functions: names };
    fs.writeFileSync(dir + '/resultado.json', JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ ...report, artifact: dir }));
  } finally { await c.end(); }
}
run().catch(e => { console.error(e.message, e.where || '', e.position ? sql.slice(Math.max(0, Number(e.position)-160), Number(e.position)+80) : ''); process.exitCode = 1; });
