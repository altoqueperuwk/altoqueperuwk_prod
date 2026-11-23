const fs=require('node:fs'),path=require('node:path'),os=require('node:os');
const {connection,root}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
(async()=>{await c.connect();try{const dir=path.join(root,'tmp/administracion-bloque-4');fs.mkdirSync(dir,{recursive:true});
const rows=(await c.query("select proname,pg_get_functiondef(oid) definition from pg_proc where pronamespace='public'::regnamespace and (proname like '%compensacion%incidencia%' or proname like '%compensacion%penalidad%' or proname like '%compensacion%descuento_personal%' or proname like '%compensacion%auditoria%' or proname like '%compensacion%pagos%revis%' or proname in('f_private_compensacion_contexto','f_private_compensacion_evento_validar_alcance','f_get_compensacion_pagos_control','f_post_compensacion_pagos_cuadre','f_private_compensacion_administracion_revision','f_private_compensacion_facturacion_descuento_incidente','f_private_compensacion_liquidacion_simular'))")).rows;
for(const r of rows){const f=path.join(dir,r.proname+'.sql');if(!fs.existsSync(f))fs.writeFileSync(f,r.definition)}
console.log(rows.map(r=>r.proname).join('\n'));
console.log(JSON.stringify((await c.query("select codigo,nombre,monto_referencia from tb_compensacion_penalidad_tipo order by codigo")).rows));
}finally{await c.end()}})().catch(e=>{console.error(e.message);process.exitCode=1});
