const path=require('node:path');const fs=require('node:fs');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
(async()=>{await c.connect();try{await c.query('BEGIN');
const a=(await c.query('select auth_user_id from tb_usuario where id=24')).rows[0];await c.query("select set_config('request.jwt.claim.sub',$1,true)",[a.auth_user_id]);
const col=(await c.query("select f_private_compensacion_contexto('LIQUIDACIONES','CONSULTAR') v")).rows[0].v.id_colaborador;
const pid=(await c.query("select id from tb_compensacion_periodo where periodo='2026-10-01'")).rows[0].id;
for(const [name,sql,args] of [ ['simular','select f_private_compensacion_liquidacion_simular($1,$2)',[pid,col]], ['puntualidad',"select f_private_compensacion_puntualidad_mes('2026-10-01',$1)",[col]],['liderazgo',"select f_private_compensacion_liderazgo_mes('2026-10-01',$1)",[col]],['meta','select f_private_compensacion_meta_area_calcular($1,$2)',[pid,col]] ]){const t=performance.now();await c.query(sql,args);console.log(JSON.stringify({name,ms:Math.round(performance.now()-t)}));}
const sql=(await c.query("select prosrc from pg_proc where oid='public.f_private_compensacion_liquidacion_simular(bigint,bigint)'::regprocedure")).rows[0].prosrc.replaceAll('p_id_periodo','$1').replaceAll('p_id_colaborador','$2');
const p=(await c.query('EXPLAIN (ANALYZE,BUFFERS,FORMAT JSON) '+sql,[pid,col])).rows[0]['QUERY PLAN'][0];
fs.writeFileSync(path.join(root,'tmp/bonos-plan.json'),JSON.stringify(p,null,2));
let all=[];function visit(n){all.push({node:n['Node Type'],relation:n['Relation Name'],cte:n['CTE Name'],time:n['Actual Total Time'],rows:n['Actual Rows'],loops:n['Actual Loops']});for(const x of n.Plans??[])visit(x);}visit(p.Plan);console.log(JSON.stringify({planning:p['Planning Time'],execution:p['Execution Time'],top:all.sort((a,b)=>b.time*b.loops-a.time*a.loops).slice(0,12)}));await c.query('ROLLBACK');}catch(e){await c.query('ROLLBACK');console.error(e.message);process.exitCode=1;}finally{await c.end();}})();
