const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const rep=(s,a,b)=>{if(!s.includes(a))throw Error('Ancla ausente '+a);return s.replace(a,()=>b);};
(async()=>{let nav;const base=path.join(root,'tmp/administracion-bloque-1/navegacion-antes.sql');
 if(fs.existsSync(base))nav=fs.readFileSync(base,'utf8');else{await c.connect();try{
  if(!(c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'))throw Error('Solo desarrollo');
  nav=(await c.query("select pg_get_functiondef('public.f_get_tb_navegacion_x_usuario(bigint)'::regprocedure) def")).rows[0].def;
  fs.mkdirSync(path.dirname(base),{recursive:true});fs.writeFileSync(base,nav);
 }finally{await c.end();}}
 nav=rep(nav,'id_rol IN(2,4,6)','id_rol IN(1,2,4,6)');
 nav=rep(nav,'CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)',"CASE WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=1) THEN true WHEN EXISTS(SELECT 1 FROM public.tb_usuario WHERE id=p_id_usuario AND id_rol=6)");
 const source=fs.readFileSync(path.join(root,'scripts/administracion-bloque-1-dashboard.sql.txt'),'utf8').split("NOTIFY pgrst")[0];
 fs.writeFileSync(path.join(root,'backend/backend_implementacion/94.compensaciones_administracion_accesos_dashboard.sql'),source+'\n'+nav+`;\nNOTIFY pgrst,'reload schema';
SELECT 'DROP FUNCTION IF EXISTS '||n.nspname||'.'||p.proname||'('||pg_get_function_identity_arguments(p.oid)||');' AS drop_statement
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE p.proname IN('f_get_compensacion_administracion_panel','f_get_tb_navegacion_x_usuario') ORDER BY n.nspname,p.proname;\n`);console.log('2 funciones preparadas');
})().catch(e=>{console.error(e.message);process.exitCode=1;});
