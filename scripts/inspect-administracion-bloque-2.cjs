const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
const dir=path.join(root,'tmp/administracion-bloque-2');fs.mkdirSync(dir,{recursive:true});
const rows=(await c.query(`select proname,pg_get_functiondef(oid) definition from pg_proc where pronamespace='public'::regnamespace and (proname like '%compensacion%' or proname like '%asistencia%' or proname='f_get_tb_navegacion_x_usuario') order by proname`)).rows;
for(const r of rows){const file=path.join(dir,r.proname+'.sql');if(!fs.existsSync(file))fs.writeFileSync(file,r.definition);}
console.log(JSON.stringify({functions:rows.map(r=>r.proname).filter(n=>/equipo|jefe|configuracion|parametros|asignacion|colaborador_ficha|solicitud_resolver/.test(n)),routes:(await c.query(`select distinct pm.ruta from tb_permiso_usuario pu join tb_permiso_menu pm on pm.id=pu.id_permiso_menu where pu.id_usuario=20 and pu.id_estado=1 and pm.id_estado=1 and pm.ruta like '/compensaciones/%' order by pm.ruta`)).rows},null,2));
}finally{await c.end()}})().catch(e=>{console.error(e.message);process.exitCode=1});
