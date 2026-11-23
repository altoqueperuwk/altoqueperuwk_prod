const fs=require('node:fs'),path=require('node:path'),os=require('node:os');const {connection}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{for(const name of ['f_patch_tb_compensacion_evento','f_post_tb_compensacion_evento_anular','f_post_tb_compensacion_evento_enviar','f_private_compensacion_evento_validar_alcance']){
const rows=(await c.query("select pg_get_functiondef(oid) def from pg_proc where pronamespace='public'::regnamespace and proname=$1",[name])).rows;
fs.writeFileSync('tmp/'+name+'.sql',rows[0].def);
}console.log('Definiciones exportadas para validar el flujo existente');}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1});
