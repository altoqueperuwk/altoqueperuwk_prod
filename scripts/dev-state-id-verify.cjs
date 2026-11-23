const fs=require('node:fs');
const {Client}=require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const root='D:/empresa/altoqueperuwk_prod';
const uri=fs.readFileSync(root+'/.env.example','utf8').match(/postgres(?:ql)?:\/\/[^\s"']+/)?.[0];
const u=new URL(uri);
if(u.hostname!=='aws-0-us-east-2.pooler.supabase.com'||!decodeURIComponent(u.username).includes('ouehhtlrcvcixurgonrb'))throw Error('Development only');
const c=new Client({connectionString:uri,ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:12000,application_name:'codex_dev_state_id_verify'});
(async()=>{await c.connect();try{
 await c.query("BEGIN READ ONLY; SET LOCAL statement_timeout='10s'");
 const result={captured:new Date().toISOString(),environment:'development'};
 result.database=(await c.query("SELECT op.id,op.id_estado,op.nombre_estado,est.nombre catalogo_estado,op.ruta_origen,op.ruta_destino,op.codigo_operacion_deposito_cliente,op.id_empresa_salida,op.id_empresa_cuenta_salida FROM public.tb_operacion_proceso op LEFT JOIN public.tb_estado est ON est.id=op.id_estado WHERE op.id IN (23305,23306) ORDER BY op.id")).rows;
 const assist=(await c.query("SELECT * FROM public.f_get_tb_operacion_asistida_bandeja(p_ruta:='pos',p_fecha_registro_desde:='2026-10-20T00:00:00-05:00',p_fecha_registro_hasta:='2026-10-31T23:59:59.999-05:00',p_id_usuario_consulta:=1)")).rows;
 result.posRpc=assist.map(x=>x.f_get_tb_operacion_asistida_bandeja??x).filter(x=>Number(x.id)===23305).map(x=>({id:x.id,id_estado:x.id_estado,nombre_estado:x.nombre_estado,codigo:x.codigo_operacion_deposito_cliente}));
 const deleted=(await c.query("SELECT * FROM public.f_get_tb_operacion_proceso(p_id:=23306,p_tipo_servicio:='EFECTIVIZACION',p_ruta_destino:='bbva',p_flag_derivado:=false,p_id_estado:=10,p_id_empresa_salida:=7,p_id_empresa_cuenta_salida:=6)")).rows;
 result.deletedRpc=deleted.map(x=>x.f_get_tb_operacion_proceso??x).filter(x=>Number(x.id)===23306).map(x=>({id:x.id,id_estado:x.id_estado,nombre_estado:x.nombre_estado,codigo:x.codigo_operacion_deposito_cliente}));
 fs.mkdirSync(root+'/archivo-historico/outputs/dev-state-id-verify-20261020',{recursive:true});
 fs.writeFileSync(root+'/archivo-historico/outputs/dev-state-id-verify-20261020/database.json',JSON.stringify(result,null,2));
 console.log(JSON.stringify(result,null,2));
 }finally{await c.query('ROLLBACK');await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});
