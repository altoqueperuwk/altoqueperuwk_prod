const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{const dir=path.join(root,'tmp/administracion-bloque-5');fs.mkdirSync(dir,{recursive:true});
const rows=(await c.query("select proname,pg_get_functiondef(oid) definition from pg_proc where pronamespace='public'::regnamespace and (proname like '%compensacion%liquidacion%' or proname like '%compensacion%pago%' or proname like '%compensacion%cierre%' or proname like '%compensacion%ajuste%' or proname in('f_private_compensacion_contexto','f_get_tb_compensacion_periodo','f_post_tb_compensacion_periodo_abrir'))")).rows;
for(const r of rows){const f=path.join(dir,r.proname+'.sql');if(!fs.existsSync(f))fs.writeFileSync(f,r.definition)}
console.log(rows.map(r=>r.proname).join('\n'));
console.log('Permisos administrativos de Sueldos/Cierres: '+JSON.stringify((await c.query("select pm.ruta from tb_permiso_usuario pu join tb_permiso_menu pm on pm.id=pu.id_permiso_menu join tb_usuario u on u.id=pu.id_usuario where u.username='administrador' and pu.id_estado=1 and pm.ruta in('/compensaciones/liquidaciones','/compensaciones/cierres')")).rows));
}finally{await c.end()}})().catch(e=>{console.error(e.message);process.exitCode=1});
