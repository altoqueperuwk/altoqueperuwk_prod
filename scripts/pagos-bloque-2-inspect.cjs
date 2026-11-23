const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
 if(!(c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'))throw Error('Solo desarrollo');
 const dir=path.join(root,'tmp/pagos-bloque-2');fs.mkdirSync(dir,{recursive:true});
 const rows=(await c.query(`select p.proname,pg_get_function_identity_arguments(p.oid) args,pg_get_functiondef(p.oid) def from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and (p.proname like '%compensacion%')`)).rows;
 fs.writeFileSync(path.join(dir,'functions.json'),JSON.stringify(rows));
 for(const f of rows)fs.writeFileSync(path.join(dir,f.proname+'-'+(f.args.trim()?f.args.split(',').length:0)+'.sql'),f.def);
 console.log('Definiciones de desarrollo guardadas: '+rows.length);
}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});
