const fs=require('node:fs'),path=require('node:path'),os=require('node:os'),assert=require('node:assert/strict');
const {connection,artifactDir}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const source=fs.readFileSync('backend/backend_implementacion/99.compensaciones_captacion_revision.sql','utf8');
const patch=source.slice(source.indexOf('CREATE OR REPLACE FUNCTION public.f_post_compensacion_captacion_resolver'),source.indexOf('CREATE OR REPLACE FUNCTION public.f_private_compensacion_captacion_linea_aprobada'));
const value=async(q,p=[])=>(await c.query(q,p)).rows[0]?.v;
const rpc=async(q,p=[])=>{await c.query('set local role authenticated');try{return await value(q,p);}finally{await c.query('reset role').catch(()=>{});}};
(async()=>{await c.connect();try{
 await c.query('begin');await c.query(patch);
 const admin=await value("select auth_user_id v from tb_usuario where username='administrador'");await c.query("select set_config('request.jwt.claim.sub',$1,true)",[admin]);
 const data=await rpc("select f_get_compensacion_clientes_nuevos('2026-11-01',1,100) v");const row=data.items.find(x=>x.puede_resolver);assert.ok(row);
 const get=()=>rpc('select f_get_compensacion_captacion_revision($1,$2) v',[row.id,row.id_colaborador]);const before=await get();
 for(const decision of ['APROBADO','RECHAZADO']){
  await c.query('savepoint decision');
  const after=await rpc('select f_post_compensacion_captacion_resolver($1,$2,$3,$4) v',[row.id,row.id_colaborador,before.revision_version,decision]);
  assert.equal(after.estado_aprobacion,decision);assert.match(after.historial[0].motivo,/confirmacion administrativa/);assert.equal(after.notas.length,before.notas.length);
  await c.query('rollback to savepoint decision');
 }
 await c.query('rollback');
 if(process.argv.includes('--apply')){await c.query('begin');await c.query(patch);await c.query("NOTIFY pgrst,'reload schema'");await c.query('commit');}
 const dir=artifactDir('captacion-confirmacion');fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({passed:true,decisionsRolledBack:true,checks:['aprobar sin nota','rechazar sin nota','auditoria automatica','notas independientes'],applied:process.argv.includes('--apply')},null,2));console.log(JSON.stringify({passed:true,applied:process.argv.includes('--apply'),dir}));
}catch(e){await c.query('rollback').catch(()=>{});throw e;}finally{await c.end();}})().catch(e=>{console.error(e.message,e.where||'');process.exitCode=1;});
