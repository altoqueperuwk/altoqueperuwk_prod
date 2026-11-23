// Read-only production audit. Never call mutation RPCs or expose customer details.
const fs=require('node:fs');
const {make}=require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs');
const dir='D:/empresa/altoqueperuwk_prod/archivo-historico/outputs/habita-bbva-kpi-audit-20261023';
(async()=>{const c=make();await c.connect();try{
 await c.query("BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY; SET LOCAL statement_timeout='12s'; SET LOCAL lock_timeout='1s'");
 const time=(await c.query("SELECT now() at time zone 'America/Lima' lima,now() utc")).rows[0];
 const definitions=(await c.query("SELECT proname,pg_get_function_arguments(oid) args,pg_get_functiondef(oid) definition,prosrc body FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[['f_get_tb_ruta_operacion_kpi_operaciones_v2','f_get_tb_ruta_operacion_gastos_salida_v2','f_get_tb_operacion_bandeja_unificada']])).rows;
 const context=(await c.query("SELECT e.id company,e.nombre,ecb.id account,b.id bank,b.nombre banco,c.id box,c.fecha_apertura,c.saldo_inicial,c.saldo_actual FROM tb_empresa e JOIN tb_empresa_cuenta_bancaria ecb ON ecb.id_empresa=e.id JOIN tb_banco b ON b.id=ecb.id_banco JOIN tb_caja_operativa c ON c.id_empresa=e.id AND c.id_empresa_cuenta_bancaria=ecb.id WHERE e.id=11 AND upper(b.nombre)='BBVA'")).rows;
 const result=[];for(const x of context){const kpi=(await c.query("SELECT * FROM f_get_tb_ruta_operacion_kpi_operaciones_v2('bbva',$1,$2,$3)",[x.company,x.account,x.box])).rows;
 const closures=(await c.query('SELECT id,id_caja,fecha_apertura,fecha_cierre,total_recaudado,salida,gastos,ganancia FROM tb_caja_operativa_cierre WHERE id_caja=$1 ORDER BY fecha_cierre DESC LIMIT 4',[x.box])).rows;
 result.push({context:x,kpi,closures});}
 fs.writeFileSync(dir+'/initial.json',JSON.stringify({time,definitions,result},null,2));
 console.log(JSON.stringify({time,result},null,2));await c.query('ROLLBACK');
 }finally{await c.end();}})().catch(e=>{console.error(e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NONE__','[redacted]'));process.exitCode=1;});
