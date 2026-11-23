const fs=require('node:fs'),path=require('node:path');
const {connection,artifactDir}=require('./db-development.cjs');
const c=connection(process.env.ATC_PG_MODULE||'C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
(async()=>{await c.connect();try{
 await c.query('BEGIN READ ONLY');
 const job=(await c.query("SELECT jobid,schedule,command,active,username FROM cron.job WHERE jobname='compensaciones-atc-seguimiento'")).rows;
 const runs=(await c.query("SELECT status,start_time,end_time,return_message FROM cron.job_run_details WHERE jobid=$1 ORDER BY runid DESC LIMIT 3",[job[0]?.jobid])).rows;
 const queue=(await c.query("SELECT count(*)::int tareas,count(*) FILTER(WHERE error_codigo IS NOT NULL)::int errores FROM public.tb_compensacion_seguimiento_cola")).rows[0];
 const snapshots=(await c.query('SELECT count(*)::int total FROM public.tb_compensacion_seguimiento_resultado')).rows[0];
 const periods=(await c.query('SELECT periodo,estado_periodo FROM public.tb_compensacion_periodo ORDER BY periodo DESC LIMIT 2')).rows;
 const source=(await c.query('SELECT count(*)::int meses_configurados FROM public.tb_compensacion_pancake_mes')).rows[0];
 const functions=(await c.query("SELECT p.proname,pg_get_function_identity_arguments(p.oid) firma,md5(pg_get_functiondef(p.oid)) huella FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND (p.proname LIKE '%pancake%' OR p.proname LIKE '%compensacion_mes_%' OR p.proname LIKE '%compensacion_seguimiento_%' OR p.proname LIKE '%compensacion%trazable' OR p.proname='f_post_compensacion_atc_sustento') ORDER BY p.proname")).rows;
 await c.query('COMMIT');
 const result={environment:'development',readOnly:true,job,runs,queue,snapshots,periods,source,functions};
 const dir=artifactDir('ATC-CIERRE');fs.writeFileSync(path.join(dir,'estado-servidor.json'),JSON.stringify(result,null,2));
 console.log(JSON.stringify({dir,...result},null,2));
}finally{await c.query('ROLLBACK').catch(()=>{});await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});
