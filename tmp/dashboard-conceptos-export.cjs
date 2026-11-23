const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{
 const defs=(await c.query("select oid::regprocedure::text firma,pg_get_functiondef(oid) definicion from pg_proc where pronamespace='public'::regnamespace and proname='f_private_compensacion_mis_bonos_catalogo' order by pronargs")).rows;
 fs.writeFileSync('tmp/dashboard-catalogos-antes.json',JSON.stringify(defs,null,2));
 console.log(JSON.stringify({firmas:defs.map(r=>r.firma),conceptos:(await c.query("select codigo,nombre from tb_compensacion_concepto where codigo in('COMISION_REGISTRO_EFECTIVIZACION','COMISION_CALIFICACION_PRESENCIAL')")).rows}));
}finally{await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1});
