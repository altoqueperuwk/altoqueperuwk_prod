// Verifica solicitud/resultado en desarrollo. Datos de prueba siempre revertidos.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {root,connection,artifactDir,hash}=require('./db-development.cjs');
const file='71.compensaciones_meta_sede_revision.sql';
const source=fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8'),sourceHash=hash(source);
const names=['f_post_compensacion_meta_sede_revision','f_get_compensacion_meta_sede_revisiones'];
const args=process.argv.slice(2),apply=args.includes('--apply');
if(apply){
  const i=args.indexOf('--verified-report');assert.ok(i>=0);
  const r=JSON.parse(fs.readFileSync(path.resolve(args[i+1]),'utf8'));
  assert.equal(r.status,'passed');assert.equal(r.applied,false);assert.equal(r.fixturesReverted,true);assert.equal(r.sourceHash,sourceHash);
}
const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg')),dir=artifactDir('meta-sede-revision');
const report={development:true,status:'running',applied:false,fixturesReverted:false,sourceHash,checks:[]};
const ok=name=>{report.checks.push(name);console.log('OK '+name);};
const actor=async u=>{
  await c.query('RESET ROLE');
  await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[u.auth_user_id,JSON.stringify({sub:u.auth_user_id,role:'authenticated'})]);
};
const deny=async(call,pattern)=>{
  await c.query('SAVEPOINT denied');
  await assert.rejects(call,pattern);await c.query('ROLLBACK TO SAVEPOINT denied');
};
(async()=>{
  let tx=false;
  try{
    await c.connect();await c.query('BEGIN');tx=true;await c.query("SET LOCAL lock_timeout='5s'");
    const before=(await c.query("SELECT proname,pg_get_functiondef(oid) definition,proacl::text acl FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[names])).rows;
    fs.writeFileSync(path.join(dir,'functions-before.json'),JSON.stringify(before,null,2),{mode:0o600});
    await c.query(source);ok('compiled_functions');
    await c.query('SAVEPOINT fixtures');
    const users=(await c.query("SELECT id,auth_user_id,id_rol FROM tb_usuario WHERE auth_user_id IS NOT NULL AND id_rol IN(1,3,4) ORDER BY id")).rows;
    const head=users.find(u=>Number(u.id_rol)===3),admin=users.find(u=>Number(u.id_rol)===1),atc=users.find(u=>Number(u.id_rol)===4);assert.ok(head&&admin&&atc);
    const month=(await c.query("SELECT date_trunc('month',now() AT TIME ZONE 'America/Lima')::date::text mes")).rows[0].mes;
    await actor(head);await c.query('SET LOCAL ROLE authenticated');
    await deny(()=>c.query('SELECT f_post_compensacion_meta_sede_revision($1,$2)',[month,'  ']),/motivo/);ok('requires_reason');
    await deny(()=>c.query('SELECT f_post_compensacion_meta_sede_revision($1,$2,$3)',[month,'Prueba ficticia','http://invalid.example']),/HTTPS/);ok('validates_optional_link');
    const result=(await c.query("SELECT f_post_compensacion_meta_sede_revision($1,'[PRUEBA REVERTIDA] Revisar aplicación del bono') v",[month])).rows[0].v;
    assert.equal(result.estado,'PENDIENTE');ok('request_created_and_sent_atomically');
    await deny(()=>c.query("SELECT f_post_compensacion_meta_sede_revision($1,'Duplicado')",[month]),/Ya tienes/);ok('prevents_duplicate_pending_request');
    let rows=(await c.query('SELECT f_get_compensacion_meta_sede_revisiones($1) v',[month])).rows[0].v.items;
    assert.ok(rows.some(r=>String(r.id)===String(result.id)&&r.estado==='PENDIENTE'&&r.respuesta===null));ok('own_pending_result');
    await actor(admin);
    await c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'RECHAZADO','[PRUEBA] Meta aún pendiente')",[result.id]);
    await actor(head);await c.query('SET LOCAL ROLE authenticated');
    rows=(await c.query('SELECT f_get_compensacion_meta_sede_revisiones($1) v',[month])).rows[0].v.items;
    const reviewed=rows.find(r=>String(r.id)===String(result.id));
    assert.equal(reviewed.estado,'RECHAZADO');assert.equal(reviewed.respuesta,'[PRUEBA] Meta aún pendiente');assert.ok(reviewed.fecha_respuesta);ok('returns_actual_reviewer_response');
    await deny(()=>c.query('SELECT f_get_compensacion_meta_sede_revisiones($1,0,20)',[month]),/paginacion/);ok('validates_pagination');
    await actor(atc);await c.query('SET LOCAL ROLE authenticated');
    await deny(()=>c.query('SELECT f_get_compensacion_meta_sede_revisiones($1)',[month]),/Jefatura/);
    await deny(()=>c.query("SELECT f_post_compensacion_meta_sede_revision($1,'Ajeno')",[month]),/Jefatura/);ok('atc_cannot_request_or_read');
    await c.query('RESET ROLE');await c.query('ROLLBACK TO SAVEPOINT fixtures');report.fixturesReverted=true;
    await c.query("NOTIFY pgrst,'reload schema'");await c.query(apply?'COMMIT':'ROLLBACK');tx=false;
    report.status='passed';report.applied=apply;
  }catch(e){if(tx)await c.query('ROLLBACK').catch(()=>{});report.status='failed';report.error={message:e.message,code:e.code};process.exitCode=1;}
  finally{fs.writeFileSync(path.join(dir,'report.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({status:report.status,applied:report.applied,checks:report.checks.length,report:path.relative(root,path.join(dir,'report.json')),error:report.error}));await c.end();}
})();
