// Desarrollo exclusivamente. Por defecto revierte todo; --apply-development instala la RPC.
const fs = require('node:fs');
const path = require('node:path');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const c = connection(process.argv[2]);
const apply = process.argv.includes('--apply-development');
const evidenceSource = fs.readFileSync(path.join(root, 'backend/backend_implementacion/27.compensaciones_evidencias_funciones.sql'), 'utf8');
const registerDefinition = evidenceSource.match(/CREATE OR REPLACE FUNCTION public\.f_post_tb_compensacion_evento\([\s\S]*?\n\$\$;/)?.[0];
if (!registerDefinition) throw Error('No se encontro el contrato de registro de evidencias');
const source = registerDefinition + '\n' + fs.readFileSync(path.join(root, 'backend/backend_implementacion/43.compensaciones_atc_bonos_seguimiento.sql'), 'utf8');
const report = { environment: 'development', applied: false, checks: [], sha256: hash(source) };
const check = (name, passed) => { if (!passed) throw Error(name); report.checks.push(name); };
(async () => {
  const dir = artifactDir('atc-perfil-bonos');
  try {
    await c.connect(); await c.query('BEGIN');
    await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
    const before = (await c.query("SELECT pg_get_functiondef(oid) AS definition,proacl::text FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname IN('f_get_compensacion_atc_bono_seguimiento','f_post_tb_compensacion_evento')")).rows;
    fs.writeFileSync(path.join(dir, 'respaldo.private.json'), JSON.stringify(before, null, 2));
    fs.writeFileSync(path.join(dir, 'despliegue.sql'), source);
    await c.query(source);
    const actor = async (id) => {
      await c.query('RESET ROLE');
      const user = (await c.query('SELECT auth_user_id FROM tb_usuario WHERE id=$1', [id])).rows[0];
      await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [user.auth_user_id]);
      await c.query('SET LOCAL ROLE authenticated');
    };
    const denied = async (sql, args, pattern) => {
      await c.query('SAVEPOINT negative');
      let rejected = false;
      try { await c.query(sql, args); } catch (e) { rejected = pattern.test(e.message); }
      await c.query('ROLLBACK TO SAVEPOINT negative');
      check('denegacion_' + report.checks.length, rejected);
    };
    for (const id of [24, 30]) {
      await actor(id);
      const own = (await c.query('SELECT f_get_compensacion_llamada_contexto() v')).rows[0].v.id_colaborador;
      await c.query('RESET ROLE');
      const foreign = (await c.query('SELECT id FROM tb_compensacion_colaborador WHERE id_usuario=$1', [id === 24 ? 30 : 24])).rows[0].id;
      const innovation = (await c.query("SELECT id FROM tb_compensacion_evento_tipo WHERE codigo='PROPUESTA_INNOVACION'")).rows[0].id;
      await actor(id);
      await denied('SELECT f_post_tb_compensacion_evento($1,now(),$2,$3)', [innovation,foreign,own], /beneficiario propio/);
      for (const code of ['META_SEDE_SAFETYPAY', 'COLABORADOR_MES_ATENCIONES']) {
        const data = (await c.query("SELECT f_get_compensacion_atc_bono_seguimiento($1,date_trunc('month',CURRENT_DATE)::date) v", [code])).rows[0].v;
        check(`estado_${id}_${code}`, Boolean(data.estado));
        check(`sin_terceros_${id}_${code}`, !/poblacion|meta_snapshot|beneficiario_nombre|numero_documento/.test(JSON.stringify(data)));
        if (code === 'COLABORADOR_MES_ATENCIONES') check(`sin_ganador_inferido_${id}`, data.estado === 'SEGUIMIENTO' && typeof data.atenciones_validas === 'number');
      }
      await denied("SELECT f_get_compensacion_atc_bono_seguimiento('BONO_PUNTUALIDAD',CURRENT_DATE)", [], /no permitido/);
    }
    await c.query('RESET ROLE');
    await c.query('SAVEPOINT revoke_route');
    await c.query("DELETE FROM tb_permiso_usuario WHERE id_usuario=24 AND id_permiso_menu IN(SELECT id FROM tb_permiso_menu WHERE ruta='/compensaciones/otros-bonos/meta_sede_safetypay')");
    await actor(24);
    await denied("SELECT f_get_compensacion_atc_bono_seguimiento('META_SEDE_SAFETYPAY',CURRENT_DATE)", [], /Sistema/);
    await c.query('ROLLBACK TO SAVEPOINT revoke_route');
    await c.query('SET LOCAL ROLE anon');
    await denied("SELECT f_get_compensacion_atc_bono_seguimiento('META_SEDE_SAFETYPAY',CURRENT_DATE)", [], /permission denied/);
    await c.query(apply ? 'COMMIT' : 'ROLLBACK');
    report.applied = apply;
    report.status = apply ? 'applied_development' : 'validated_rolled_back';
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify(report, null, 2));
    console.log(JSON.stringify({ ...report, artifact: dir }));
  } catch (e) {
    await c.query('ROLLBACK').catch(() => {});
    fs.writeFileSync(path.join(dir, 'resultado.json'), JSON.stringify({ ...report, status: 'failed_rolled_back', error: e.message }, null, 2));
    console.error(e.message); process.exitCode = 1;
  } finally { await c.end(); }
})();
