// Development-only financial regression: every payment test is rolled back.
const fs=require('node:fs'), crypto=require('node:crypto');
const {Client}=require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/payment-decouple-20261020';
const uri=fs.readFileSync(root+'/.env.example','utf8').match(/postgres(?:ql)?:\/\/[^\s"']+/)?.[0];
const u=new URL(uri);if(u.hostname!=='aws-0-us-east-2.pooler.supabase.com'||!decodeURIComponent(u.username).includes('ouehhtlrcvcixurgonrb'))throw Error('Development-only guard');
const make=()=>new Client({connectionString:uri,ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:20000,application_name:'codex_dev_payment_decouple'});
const client=make();
const names=['f_get_tb_ruta_operacion_kpi','f_sync_tb_ruta_operacion_kpi_operacion','f_get_tb_ruta_operacion_kpi_operaciones_v2','f_post_tb_operacion_caja','f_apply_tb_operacion_caja_delta','f_post_tb_operacion_caja_desde_proceso','f_patch_tb_operacion_proceso_pagado_lote'];
const view=`CREATE OR REPLACE VIEW public.v_ruta_operacion_metadata AS SELECT id,ruta,id_estado,id_usuario,fecha_registro FROM public.tb_ruta_operacion_kpi; REVOKE ALL ON public.v_ruta_operacion_metadata FROM PUBLIC,anon,authenticated;`;
const extract=(name,overload=0)=>{const file=name.includes('pagado_lote')?'03.operacion_proceso_y_excel.sql':'05.ruta_operacion_y_cajas.sql'; const s=fs.readFileSync(root+'/backend/backend_implementacion/'+file,'utf8');let a=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'(');if(overload)a=s.indexOf('CREATE OR REPLACE FUNCTION public.'+name+'(',a+1);const b=s.indexOf('$$;',s.indexOf('AS $$',a));if(a<0||b<0)throw Error('Missing source '+name);return s.slice(a,b+3);};
const helper='f_sync_tb_caja_operativa_despues_movimiento';
async function install(){await client.query(view);await client.query(extract(helper));await client.query(`REVOKE ALL ON FUNCTION public.${helper}(bigint,bigint) FROM PUBLIC,anon,authenticated`);for(const name of names)await client.query(extract(name));await client.query(extract('f_sync_tb_ruta_operacion_kpi_operacion',1));}
const hash=x=>crypto.createHash('sha256').update(JSON.stringify(x)).digest('hex');
async function setup(kind){
 const source=(await client.query("SELECT id FROM public.tb_operacion_proceso WHERE id_estado=3 AND tipo_servicio='EFECTIVIZACION' AND id_empresa_salida=2 AND id_caja_cierre IS NULL ORDER BY id LIMIT 1")).rows[0];
 if(!source)throw Error('Missing pending fixture source');
 const clone=async(id,src,patch)=>{await client.query(`INSERT INTO public.tb_operacion_proceso OVERRIDING SYSTEM VALUE SELECT (jsonb_populate_record(NULL::public.tb_operacion_proceso,to_jsonb(s)||$3::jsonb||jsonb_build_object('id',$1::bigint))).* FROM public.tb_operacion_proceso s WHERE s.id=$2`,[id,src,JSON.stringify(patch)]);};
 const base={id_estado:3,nombre_estado:'Pendiente',fecha_pagado:null,id_caja_cierre:null,id_caja_cierre_ingreso:null,id_caja_cierre_salida:null,id_operacion_padre:null,id_operacion_match:null,flag_derivado:false,flag_retenido:kind==='retained',flag_fuera_horario:kind==='outside',tipo_flujo_pago_deuda:null,codigo_operacion_deposito_cliente:'TEST_DECOUPLE',monto_deposito_cliente:100,monto_transferencia_cliente:88,resultado_comision_servicio:12,resultado_comision_banco_ingreso:0,resultado_comision_banco_salida:0};
 await clone(-900001,source.id,{...base,tipo_servicio:kind==='pos'?'POS':'EFECTIVIZACION'});
 if(kind==='batch')await clone(-900002,source.id,base);
 if(kind==='debt'){
  const bank=(await client.query("SELECT id,id_operacion_padre FROM public.tb_operacion_proceso WHERE tipo_flujo_pago_deuda='BANCO' AND id_estado<>10 AND id_operacion_padre IS NOT NULL ORDER BY id LIMIT 1")).rows[0];if(!bank)throw Error('Missing debt fixture');
  await clone(-900003,bank.id_operacion_padre,{...base,tipo_servicio:'PAGO DEUDA',tipo_flujo_pago_deuda:'SOLICITUD',monto_transferencia_cliente:100,resultado_comision_servicio:10});
  await clone(-900004,bank.id,{...base,tipo_servicio:'PAGO DEUDA',tipo_flujo_pago_deuda:'BANCO',id_operacion_padre:-900003,id_operacion_match:-900005,monto_devuelto:100,monto_transferencia_cliente:100,resultado_comision_servicio:10});
  await clone(-900005,source.id,{...base,tipo_flujo_pago_deuda:'RETORNO',id_operacion_match:-900004});
 }
 // Test funding is transaction-local and rolled back with all fixtures.
 await client.query('UPDATE public.tb_caja_operativa SET saldo_actual=100000,saldo_total=100000');
 if(kind==='legacy'){
  await client.query("SELECT set_config('app.defer_kpi_sync','on',true)");
  await client.query("SELECT public.f_post_tb_operacion_caja(p_id_caja:=6,p_tipo_origen:='EFECTIVIZACION',p_tipo_movimiento:='INGRESO',p_id_operacion_proceso:= -900001,p_monto_ingreso:=0,p_flag_contabiliza_operacion:=false)");
  await client.query("SELECT set_config('app.defer_kpi_sync','off',true)");
 }
}
async function fingerprint(){
 const boxes=(await client.query(`SELECT id,saldo_actual,saldo_total,total_recaudado,ingresos,ingresos_retenido,gastos,ganancia,ganancia_retenido,salida,operaciones FROM public.tb_caja_operativa ORDER BY id`)).rows;
 const movements=(await client.query(`SELECT id_caja,id_operacion_proceso,tipo_origen,tipo_movimiento,monto_ingreso,monto_gasto,monto_ganancia,monto_salida,saldo_anterior,saldo_actual,id_estado,flag_contabiliza_operacion FROM public.tb_operacion_caja WHERE id_operacion_proceso BETWEEN -900005 AND -900001 ORDER BY id_operacion_proceso,tipo_origen,tipo_movimiento,id_caja`)).rows;
 const states=(await client.query('SELECT id,id_estado,nombre_estado FROM public.tb_operacion_proceso WHERE id BETWEEN -900005 AND -900001 ORDER BY id')).rows;
 const kpi=(await client.query("SELECT to_jsonb(k)-ARRAY['id_usuario','nombre_usuario','fecha_registro'] AS value FROM public.f_get_tb_ruta_operacion_kpi_operaciones_v2('bcp',2) k")).rows;
 return {boxes,movements,states,kpi};
}
async function test(kind,candidate){
 await client.query("BEGIN; SET LOCAL lock_timeout='1s'; SET LOCAL statement_timeout='15s'");
 try{
 if(candidate)await install();
 else for(const d of JSON.parse(fs.readFileSync(dir+'/before-functions.json','utf8')))await client.query(d.definition);
 await setup(kind);
 const cacheBefore=(await client.query('SELECT md5(jsonb_agg(to_jsonb(k) ORDER BY id)::text) hash FROM public.tb_ruta_operacion_kpi k')).rows[0].hash;
 const sql=kind==='debt'?"SELECT public.f_patch_tb_pago_deuda_pagado(-900004) result":kind==='batch'?"SELECT public.f_patch_tb_operacion_proceso_pagado_lote('[-900001,-900002]'::jsonb,4,'Pagado') result":"SELECT public.f_patch_tb_operacion_proceso_pagado(-900001,4,'Pagado') result";
 const start=performance.now();const result=(await client.query(sql)).rows[0].result;const ms=Math.round(performance.now()-start);
 if(result?.error)throw Error(kind+': '+result.error);
 const snapshot=await fingerprint();
 const cacheAfter=(await client.query('SELECT md5(jsonb_agg(to_jsonb(k) ORDER BY id)::text) hash FROM public.tb_ruta_operacion_kpi k')).rows[0].hash;
 const gate=(await client.query("SELECT count(*)::int n FROM pg_locks WHERE pid=pg_backend_pid() AND locktype='advisory' AND classid=1096043344")).rows[0].n;
 const bankGates=(await client.query("SELECT count(*)::int n FROM pg_locks WHERE pid=pg_backend_pid() AND locktype='advisory' AND classid=1096043344 AND objid::bigint=(hashtext('bcp')::bigint & 4294967295)")).rows[0].n;
 return {kind,candidate,ms,hash:hash(snapshot),snapshot,cacheUnchanged:cacheBefore===cacheAfter,routeGates:gate,bankGates};
 }finally{await client.query('ROLLBACK');}
}
async function main(){await client.connect();try{
 await client.query("SET statement_timeout='15s'; SET lock_timeout='1s'");fs.mkdirSync(dir,{recursive:true});
 if(fs.existsSync(dir+'/before-functions.json')&&!process.argv.includes('--resume'))throw Error('Preserve existing baseline; inspect evidence before rerunning');
 let before=fs.existsSync(dir+'/before-functions.json')?JSON.parse(fs.readFileSync(dir+'/before-functions.json','utf8')):(await client.query("SELECT p.proname,p.pronargs,pg_get_functiondef(p.oid) definition,pg_get_function_identity_arguments(p.oid) args,p.proacl::text acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname=ANY($1::text[])",[names])).rows;
 if(!before.some(d=>d.proname==='f_sync_tb_ruta_operacion_kpi_operacion'&&d.pronargs===2))before.push((await client.query("SELECT p.proname,p.pronargs,pg_get_functiondef(p.oid) definition,pg_get_function_identity_arguments(p.oid) args,p.proacl::text acl FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE n.nspname='public' AND p.proname='f_sync_tb_ruta_operacion_kpi_operacion' AND p.pronargs=2")).rows[0]);
 fs.writeFileSync(dir+'/before-functions.json',JSON.stringify(before,null,2));
 const checks=[];
 for(const kind of ['normal','pos','retained','outside','legacy','batch','debt']){
  const old=await test(kind,false),next=await test(kind,true);
  fs.writeFileSync(dir+'/'+kind+'-comparison.json',JSON.stringify({old,next},null,2));
  const equal=old.hash===next.hash;checks.push({kind,equal,oldMs:old.ms,newMs:next.ms,cacheUnchanged:next.cacheUnchanged,routeGates:next.routeGates,bankGates:next.bankGates});
  if(!equal)throw Error('Financial regression: '+kind);
  if(next.bankGates!==0||!next.cacheUnchanged)throw Error('Global KPI contention remains: '+kind);
 }
 fs.writeFileSync(dir+'/regression.json',JSON.stringify(checks,null,2));
 console.log(JSON.stringify(checks,null,2));
 // Deployment is separate and explicit: tests never commit payments or funding.
 if(process.argv.includes('--deploy')){
  await client.query('BEGIN');try{await install();await client.query('COMMIT');}catch(e){await client.query('ROLLBACK');throw e;}
  fs.writeFileSync(dir+'/deployed.json',JSON.stringify({environment:'development',functions:[...names,helper],committed:true}));
 }
 }finally{await client.end();}}
main().catch(e=>{console.error(e.message);process.exitCode=1;});
