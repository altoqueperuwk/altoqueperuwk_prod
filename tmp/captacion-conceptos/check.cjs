const fs=require('fs'),path=require('path'),os=require('os');const {connection}=require('../../refactorizacion_compensaciones/scripts/db-development.cjs');const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const between=(file,start,end)=>{const s=fs.readFileSync(file,'utf8');return s.slice(s.indexOf(start),s.indexOf(end)+end.length)};
const schema=between('backend/backend_implementacion/99.compensaciones_captacion_revision.sql','-- CAPTACION_CONCEPTOS_100_BEGIN','-- CAPTACION_CONCEPTOS_100_END')+'\n'+between('backend/backend_implementacion/18.compensaciones_asistencia_evidencias.sql','-- REFERIDO_RECURRENTES_100_BEGIN','-- REFERIDO_RECURRENTES_100_END');
const patch=fs.readFileSync('backend/backend_implementacion/100.compensaciones_captaciones_conceptos_referidos.sql','utf8').split('COMMIT;')[0].replace('BEGIN;','');
(async()=>{await c.connect();try{await c.query('begin');await c.query(schema);await c.query(patch);console.log('SQL installed transactionally');
const admin=(await c.query("select auth_user_id from tb_usuario where username='administrador'")).rows[0];await c.query("select set_config('request.jwt.claim.sub',$1,true)",[admin.auth_user_id]);
for(const q of ["select f_get_compensacion_clientes_nuevos('2026-11-01',1,20)","select f_get_compensacion_tiktok_clientes('2026-11-01',1,20)","select f_get_tb_compensacion_referido()"]){const r=await c.query(q);console.log(q,JSON.stringify(r.rows[0]).slice(0,450));}
await c.query('rollback');}finally{await c.query('rollback').catch(()=>{});await c.end();}})().catch(e=>{console.error(e.message,e.where||'',e.position,patch.slice(Number(e.position)-100,Number(e.position)+100));process.exitCode=1});
module.exports={schema,patch};

