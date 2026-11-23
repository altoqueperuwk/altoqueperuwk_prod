const path=require('path'),os=require('os');const {connection}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{await c.query('begin');await c.query("select set_config('request.jwt.claim.sub',(select auth_user_id::text from tb_usuario where username='atc_ivonne'),true)");await c.query('set local role authenticated');
const r=(await c.query("select f_get_compensacion_mis_bonos_descuentos('2026-11-01','SEGUIMIENTO',null,null,1,100) v")).rows[0].v;
console.log(JSON.stringify({kpis:r.kpis,advertencias:r.advertencias,disponible:r.disponible,items:r.items.map(x=>({codigo:x.codigo,importe:x.importe}))}));await c.query('rollback');}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1});
