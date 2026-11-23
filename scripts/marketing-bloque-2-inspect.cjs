const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
 if(!(c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'))throw Error('Solo desarrollo');
 const dir=path.join(root,'tmp/marketing-bloque-2');fs.mkdirSync(dir,{recursive:true});
 if(fs.existsSync(path.join(dir,'f_private_compensacion_contexto-2.sql')))throw Error('Baseline existente: no sobrescribir definiciones previas a SQL92');
 const funcs=(await c.query("select proname,pg_get_function_identity_arguments(oid) args,pg_get_functiondef(oid) def from pg_proc where pronamespace='public'::regnamespace and (proname like '%compensacion%' or proname='f_get_tb_navegacion_x_usuario')")).rows;
 for(const f of funcs)fs.writeFileSync(path.join(dir,f.proname+'-'+(f.args.trim()?f.args.split(',').length:0)+'.sql'),f.def);
 console.log('Definiciones guardadas: '+funcs.length);
 console.log(JSON.stringify((await c.query("select codigo,categoria,requiere_responsable,requiere_cliente,requiere_operacion from tb_compensacion_evento_tipo where codigo in('VIDEO_VIRAL','RECUPERACION_CLIENTE','ALERTA_TEMPRANA','TIKTOK_LIVE')")).rows));
}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});
