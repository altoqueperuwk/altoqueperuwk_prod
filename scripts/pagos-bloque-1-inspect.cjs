const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
 if(!(c.connectionParameters.host+' '+c.connectionParameters.user).includes('ouehhtlrcvcixurgonrb'))throw Error('Solo desarrollo');
 const dir=path.join(root,'tmp/pagos-bloque-1');fs.mkdirSync(dir,{recursive:true});
 const names=['f_private_compensacion_contexto','f_private_compensacion_mis_bonos_catalogo','f_private_compensacion_mis_bonos_datos','f_get_compensacion_mis_bonos_descuentos','f_get_tb_asistencia_panel','f_get_tb_asistencia_solicitud','f_post_tb_asistencia_solicitud','f_post_tb_asistencia_solicitud_resolver','f_get_tb_navegacion_x_usuario','f_get_tb_compensacion_colaborador','f_get_tb_compensacion_liquidacion'];
 const funcs=(await c.query(`select p.proname,pg_get_function_identity_arguments(p.oid) args,pg_get_functiondef(p.oid) def from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and p.proname=any($1)`,[names])).rows;
 for(const f of funcs)fs.writeFileSync(path.join(dir,f.proname+'-'+(f.args.trim()?f.args.split(',').length:0)+'.sql'),f.def);
 const helper=(await c.query("select proname from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public' and (proname like 'f_private_compensacion_%' or proname like 'f_private_asistencia_%') order by proname")).rows.map(x=>x.proname);
 fs.writeFileSync(path.join(dir,'helpers.json'),JSON.stringify(helper));console.log(JSON.stringify({functions:funcs.map(x=>[x.proname,x.args.split(',').length]),helpers:helper.filter(x=>/perfil|actor|acceso|alcance|asistencia|personal|ruta|rol/.test(x))}));
 }finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});
