const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
 if(!(c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'))throw Error('Solo desarrollo');
 const dir=path.join(root,'tmp/marketing-bloque-3');fs.mkdirSync(dir,{recursive:true});
 if(fs.existsSync(path.join(dir,'f_private_compensacion_contexto-2.sql')))throw Error('No sobrescribir baseline');
 const funcs=(await c.query("select proname,pg_get_function_identity_arguments(oid) args,pg_get_functiondef(oid) def from pg_proc where pronamespace='public'::regnamespace and (proname like '%compensacion%' or proname like '%notific%' or proname like '%bandeja%')")).rows;
 for(const f of funcs)fs.writeFileSync(path.join(dir,f.proname+'-'+(f.args.trim()?f.args.split(',').length:0)+'.sql'),f.def);
 const types=(await c.query("select codigo,categoria from tb_compensacion_evento_tipo where codigo in('VIDEO_VIRAL','ALERTA_TEMPRANA','RECUPERACION_CLIENTE','PENALIDAD')")).rows;
 const penalties=(await c.query("select id,codigo,monto_referencia,monto_bono_reportante from tb_compensacion_penalidad_tipo where codigo like 'MKT%' or codigo like 'ATC%' order by codigo")).rows;
 const tables=(await c.query("select tablename from pg_tables where schemaname='public' and (tablename like '%notific%' or tablename like '%bandeja%')")).rows;
 fs.writeFileSync(path.join(dir,'catalogos.json'),JSON.stringify({types,penalties,tables},null,2));console.log(JSON.stringify({functions:funcs.length,types,penalties,tables}));
}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});
