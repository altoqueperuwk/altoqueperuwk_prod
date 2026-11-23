const fs=require('fs');
const {make}=require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs');
(async()=>{const c=make();await c.connect();try{
const rows=(await c.query("SELECT oid::text,pg_get_functiondef(oid) definition,proacl::text acl,proconfig,prosecdef FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname='f_get_reporte_cierre'")).rows;
if(rows.length!==1)throw Error('Unexpected overload count');
const b=rows[0];const dir='archivo-historico/outputs/pos-report-prod-20261111';fs.mkdirSync(dir,{recursive:true});
fs.writeFileSync(dir+'/before.sql',b.definition);
let sql=b.definition;const marker=/INTO v_pos_todas\s+FROM \(\s+SELECT\s+op\.codigo_operacion_deposito_cliente AS operacion,/;
if(!marker.test(sql))throw Error('POS select marker missing');
if(!/AS operacion,\s+op.nombre_pos,\s+op.nombre_empresa_pos,/.test(sql))sql=sql.replace(marker,m=>m+'\n      op.nombre_pos,\n      op.nombre_empresa_pos,');
if(sql!==b.definition){await c.query('BEGIN');await c.query("SET LOCAL lock_timeout='1500ms'; SET LOCAL statement_timeout='12s'");await c.query(sql);await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');}
const a=(await c.query("SELECT oid::text,pg_get_functiondef(oid) definition,proacl::text acl,proconfig,prosecdef FROM pg_proc WHERE oid=$1::oid",[b.oid])).rows[0];
if(a.definition!==sql||a.acl!==b.acl||JSON.stringify(a.proconfig)!==JSON.stringify(b.proconfig)||a.prosecdef!==b.prosecdef)throw Error('Metadata verification failed');
fs.writeFileSync(dir+'/deployed.sql',a.definition);console.log(JSON.stringify({compiled:sql!==b.definition,metadataPreserved:true,oid:a.oid}));
console.log(JSON.stringify((await c.query("SELECT id_empresa_salida, nombre_empresa_salida, count(*)::int total, count(nombre_pos)::int with_pos,count(nombre_empresa_pos)::int with_company FROM tb_operacion_proceso WHERE lower(tipo_servicio)='pos' AND lower(nombre_banco_empresa_cuenta_salida)='interbank' AND id_estado<>10 GROUP BY 1,2 ORDER BY total DESC LIMIT 6")).rows));
}finally{await c.end()}})().catch(e=>{console.error(e.code||'',e.message);process.exitCode=1});
