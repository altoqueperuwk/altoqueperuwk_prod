// Solo desarrollo. Verifica con fixtures revertidos; --apply requiere informe previo.
const fs = require('node:fs'), path = require('node:path'), assert = require('node:assert/strict');
const { root, connection, artifactDir, hash } = require('./db-development.cjs');
const plan = [
  ['70.compensaciones_meta_sede_chats.sql', ['f_private_compensacion_meta_sede_chats']],
  ['27.compensaciones_evidencias_funciones.sql', ['f_post_tb_compensacion_evento_resolver','f_post_compensacion_meta_jefatura_resolver']],
  ['30.compensaciones_preliquidacion_funciones.sql', ['f_private_compensacion_liquidacion_simular']],
  ['53.compensaciones_safetypay_panel_sede.sql', ['f_get_compensacion_atc_safetypay_panel']],
];
const sources = plan.map(([file, names]) => {
  const source = fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');
  const defs = names.map(name => {
    const match = source.match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\r?\\n\\$\\$;'));
    assert.ok(match, name); return match[0];
  });
  return { file, names, defs, hash: hash(source) };
});
const sourceHashes = Object.fromEntries(sources.map(s => [s.file,s.hash]));
const args = process.argv.slice(2), apply = args.includes('--apply');
const reportArg = args.indexOf('--verified-report');
if (apply) {
  assert.ok(reportArg>=0,'Falta --verified-report');
  const previous = JSON.parse(fs.readFileSync(path.resolve(args[reportArg+1]),'utf8'));
  assert.equal(previous.status,'passed'); assert.equal(previous.applied,false);
  assert.equal(previous.fixturesReverted,true); assert.deepEqual(previous.sourceHashes,sourceHashes);
}
const c = connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
const report = { development:true, applied:false, status:'running', fixturesReverted:false, checks:[], sourceHashes };
const dir = artifactDir('meta-sede-chats');
const ok = name => { report.checks.push(name); console.log('OK '+name); };
const deny = async (call,pattern) => {
  await c.query('SAVEPOINT chat_denied');
  await assert.rejects(call,pattern);
  await c.query('ROLLBACK TO SAVEPOINT chat_denied');
};
const chats = async sede => (await c.query("SELECT f_private_compensacion_meta_sede_chats($1,'2028-02-01') v",[sede])).rows[0].v;
async function insertIncident(ctx) {
  await c.query(`INSERT INTO tb_compensacion_evento(id,id_tipo_evento,id_colaborador_responsable,
    id_sucursal_responsable,id_penalidad_tipo,fecha_evento,periodo_imputacion,estado_evento,id_usuario_registra)
    OVERRIDING SYSTEM VALUE SELECT -707001,t.id,-204005,$1,p.id,'2028-02-10 12:00-05','2028-02-01','PENDIENTE',
      (SELECT id_usuario_registra FROM tb_compensacion_colaborador WHERE id=-204005)
    FROM tb_compensacion_evento_tipo t CROSS JOIN tb_compensacion_penalidad_tipo p
    WHERE t.codigo='REPORTE_PENALIDAD' AND p.codigo='ATC_ABANDONO_CHAT' ORDER BY p.id DESC LIMIT 1`,[ctx.sede]);
}
(async()=>{
  let tx=false;
  try {
    await c.connect(); await c.query('BEGIN');tx=true;
    await c.query("SET LOCAL lock_timeout='5s'");
    const names=sources.flatMap(s=>s.names);
    const before=(await c.query(`SELECT p.proname,p.oid::regprocedure::text signature,
      pg_get_functiondef(p.oid) definition,p.proacl::text acl
      FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname=ANY($1::text[])`,[names])).rows;
    fs.writeFileSync(path.join(dir,'functions-before.json'),JSON.stringify(before,null,2),{mode:0o600});
    fs.writeFileSync(path.join(dir,'restore-definitions.sql'),'BEGIN;\n'+before.map(r=>r.definition).join('\n')+'\nCOMMIT;',{mode:0o600});
    for(const source of sources) for(const ddl of source.defs) await c.query(ddl);
    await c.query('REVOKE ALL ON FUNCTION public.f_private_compensacion_meta_sede_chats(bigint,date) FROM PUBLIC,anon,authenticated');
    ok('compiled_targeted_functions');
    await c.query('SAVEPOINT fixtures');
    const checks=await require('./pruebas-configuracion-simple-08.cjs')(c,{
      beforeApproval:async(db,{ctx,id,approve})=>{
        await insertIncident(ctx);
        await deny(()=>approve(id),/sigue en revision/);
        assert.equal((await chats(ctx.sede)).pendientes,1);
        assert.equal((await chats(ctx.sede)).confirmados,0);
        await db.query("UPDATE tb_compensacion_evento SET estado_evento='APROBADO',importe_aprobado=0 WHERE id=-707001");
        await deny(()=>approve(id),/no aplica/);
        assert.equal((await chats(ctx.sede)).confirmados,1);
        await db.query("UPDATE tb_compensacion_evento SET estado_evento='RECHAZADO' WHERE id=-707001");
        await db.query('UPDATE tb_compensacion_evento SET id_sucursal_responsable=NULL WHERE id=-707001');
        assert.equal((await chats(ctx.sede)).confirmados,0);
        await db.query("UPDATE tb_compensacion_evento SET estado_evento='PENDIENTE',id_sucursal_responsable=$1,periodo_imputacion='2028-03-01' WHERE id=-707001",[ctx.sede]);
        assert.equal((await chats(ctx.sede)).pendientes,0);
        await db.query("UPDATE tb_compensacion_evento SET estado_evento='RECHAZADO',periodo_imputacion='2028-02-01' WHERE id=-707001");
        return ['pending_chat_holds_without_annulling','confirmed_chat_blocks_bonus','rejected_chat_does_not_block','other_month_does_not_block'];
      },
      afterMetaChecks:async(db,{ctx,id})=>{
        await db.query(`INSERT INTO tb_compensacion_periodo(id,periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre)
          OVERRIDING SYSTEM VALUE SELECT -204009,'2028-02-01','Meta chats ficticia','2028-02-01','2028-02-29',id_usuario_registra
          FROM tb_compensacion_colaborador WHERE id=-204005`);
        const simulate=async()=>(await db.query('SELECT f_private_compensacion_liquidacion_simular(-204009,-204005) v')).rows[0].v;
        await db.query("UPDATE tb_compensacion_evento SET estado_evento='PENDIENTE' WHERE id=-707001");
        assert.equal(Number((await simulate()).total_bonos),0);
        assert.equal((await db.query('SELECT estado_evento FROM tb_compensacion_evento WHERE id=$1',[id])).rows[0].estado_evento,'APROBADO');
        await db.query("UPDATE tb_compensacion_evento SET estado_evento='APROBADO',importe_aprobado=0 WHERE id=-707001");
        assert.equal(Number((await simulate()).total_bonos),0);
        await db.query("UPDATE tb_compensacion_evento SET estado_evento='RECHAZADO' WHERE id=-707001");
        assert.equal(Number((await simulate()).total_bonos),200);
        return ['late_pending_holds_unliquidated_bonus','late_confirmed_excludes_bonus','rejected_restores_eligibility'];
      },
    });
    checks.forEach(ok);
    await c.query('ROLLBACK TO SAVEPOINT fixtures'); report.fixturesReverted=true;
    // La firma antigua sigue siendo unica; PostgREST puede omitir las dos condiciones retiradas.
    assert.equal(Number((await c.query("SELECT count(*) n FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname='f_post_compensacion_meta_jefatura_resolver'")).rows[0].n),1);
    const acl=(await c.query("SELECT has_function_privilege('authenticated','public.f_private_compensacion_meta_sede_chats(bigint,date)','EXECUTE') permitido")).rows[0];
    assert.equal(acl.permitido,false);ok('private_helper_not_exposed');
    await c.query("NOTIFY pgrst,'reload schema'");
    await c.query(apply?'COMMIT':'ROLLBACK');tx=false;
    report.status='passed';report.applied=apply;
  } catch(e) {
    if(tx) await c.query('ROLLBACK').catch(()=>{});
    report.status='failed';report.error={message:e.message,code:e.code};
    process.exitCode=1;
  } finally {
    fs.writeFileSync(path.join(dir,'report.json'),JSON.stringify(report,null,2));
    console.log(JSON.stringify({status:report.status,applied:report.applied,checks:report.checks.length,report:path.relative(root,path.join(dir,'report.json')),error:report.error}));
    await c.end();
  }
})();
