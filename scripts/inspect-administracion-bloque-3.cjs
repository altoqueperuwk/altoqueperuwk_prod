const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{const dir=path.join(root,'tmp/administracion-bloque-3');fs.mkdirSync(dir,{recursive:true});
const names=['f_private_compensacion_contexto','f_private_compensacion_evento_validar_alcance','f_post_tb_compensacion_evento_resolver'];
for(const r of(await c.query("select proname,pg_get_functiondef(oid) definition from pg_proc where pronamespace='public'::regnamespace and proname=any($1)",[names])).rows){const f=path.join(dir,r.proname+'.sql');if(!fs.existsSync(f))fs.writeFileSync(f,r.definition)}
console.log('Definiciones vigentes guardadas sin credenciales');}finally{await c.end()}})().catch(e=>{console.error(e.message);process.exitCode=1});
