// Development-only harness. Never prints credentials or customer identifiers.
const fs=require('node:fs');
const {Client}=require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/match-concurrency-dev-20261021';
const uri=fs.readFileSync(root+'/.env.example','utf8').match(/postgres(?:ql)?:\/\/[^\s"']+/)?.[0];
const u=new URL(uri);if(u.hostname!=='aws-0-us-east-2.pooler.supabase.com'||!decodeURIComponent(u.username).includes('ouehhtlrcvcixurgonrb'))throw Error('Development-only guard');
const make=()=>new Client({connectionString:uri,ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:15000,application_name:'codex_dev_match_test'});
const extract=(file,name)=>{const s=fs.readFileSync(root+'/backend/backend_implementacion/'+file,'utf8'),a=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'('),b=s.indexOf('$$;',s.indexOf('AS $$',a));if(a<0||b<0)throw Error('Missing '+name);return s.slice(a,b+3);};
const definitions=[['05.ruta_operacion_y_cajas.sql','f_lock_tb_cajas_operativas'],['04.pago_deuda.sql','f_lock_tb_pago_deuda_familia'],['04.pago_deuda.sql','f_patch_tb_pago_deuda_match'],['04.pago_deuda.sql','f_patch_tb_pago_deuda_salida'],['04.pago_deuda.sql','f_patch_tb_pago_deuda_pagado'],['05.ruta_operacion_y_cajas.sql','f_post_tb_operacion_caja_desde_proceso']];
async function main(){fs.mkdirSync(dir,{recursive:true});const c=make();await c.connect();try{
 if(process.argv.includes('--inspect')){
  await c.query('BEGIN READ ONLY');
  const pairs=(await c.query(`SELECT ef.id effect,bd.id debt,bd.id_operacion_padre root,ef.id_empresa_ingreso company,ef.id_empresa_cuenta_ingreso account,c.id box,ef.monto_deposito_cliente amount,bd.id_estado debt_state,bd.monto_devuelto returned,ef.codigo_operacion_deposito_cliente code,ef.fecha_deposito_cliente deposit_date
    FROM tb_operacion_proceso ef JOIN tb_operacion_proceso bd ON bd.dni_cliente=ef.dni_cliente AND upper(bd.tipo_flujo_pago_deuda)='BANCO' AND bd.ruta_destino='bbva' AND bd.id_estado=8 AND coalesce(bd.monto_devuelto,0)<bd.monto_deposito_cliente
    JOIN tb_caja_operativa c ON c.id_empresa=ef.id_empresa_ingreso AND c.id_empresa_cuenta_bancaria=ef.id_empresa_cuenta_ingreso
    WHERE ef.ruta_destino='bbva' AND ef.tipo_servicio='EFECTIVIZACION' AND ef.id_estado=3 AND ef.id_operacion_match IS NULL AND ef.id_empresa_ingreso IN (7,12)
      AND ef.fecha_registro >= '2026-10-21T00:00:00-05:00' AND abs(extract(epoch FROM ef.fecha_deposito_cliente-coalesce(bd.fecha_pendiente,bd.fecha_registro)))<=86400
    ORDER BY ef.id,bd.id`)).rows;
  const funcs=(await c.query("SELECT proname,pg_get_function_arguments(oid) args FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname IN ('f_get_tb_pago_deuda_match','f_sync_tb_caja_operativa_despues_movimiento')")).rows;
  fs.writeFileSync(dir+'/pairs-before.json',JSON.stringify(pairs,null,2));console.log(JSON.stringify({pairs,funcs},null,2));await c.query('ROLLBACK');
 }
 if(process.argv.includes('--deploy')){
  if(fs.existsSync(dir+'/deployed.json'))throw Error('Already deployed; inspect before repeating');
  const before=(await c.query("SELECT proname,pg_get_functiondef(oid) definition,pg_get_function_identity_arguments(oid) args,proconfig FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[definitions.map(x=>x[1])])).rows;
  fs.writeFileSync(dir+'/before-functions.json',JSON.stringify(before,null,2));fs.writeFileSync(dir+'/rollback.sql','BEGIN;\n'+before.map(x=>x.definition+';').join('\n')+'\nDROP FUNCTION IF EXISTS public.f_lock_tb_pago_deuda_familia(bigint,bigint);\nDROP FUNCTION IF EXISTS public.f_lock_tb_cajas_operativas(bigint[]);\nCOMMIT;\n');
  await c.query("BEGIN; SET LOCAL lock_timeout='2s'; SET LOCAL statement_timeout='12s'");
  try{for(const [file,name] of definitions)await c.query(extract(file,name));
   await c.query('REVOKE ALL ON FUNCTION public.f_lock_tb_pago_deuda_familia(bigint,bigint), public.f_lock_tb_cajas_operativas(bigint[]) FROM PUBLIC,anon,authenticated');
   await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');
   fs.writeFileSync(dir+'/deployed.json',JSON.stringify({environment:'development',at:new Date().toISOString(),functions:definitions.map(x=>x[1]),committed:true},null,2));console.log('Deployed development functions only');
  }catch(e){await c.query('ROLLBACK');throw e;}
 }
 }finally{await c.end();}}
module.exports={make,dir,root,extract};
if(require.main===module)main().catch(e=>{console.error(e.message);process.exitCode=1;});
