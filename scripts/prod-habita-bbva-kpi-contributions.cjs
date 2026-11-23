const fs=require('node:fs'),assert=require('node:assert/strict');
const {make}=require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs');
const dir='D:/empresa/altoqueperuwk_prod/archivo-historico/outputs/habita-bbva-kpi-audit-20261023';
const initial=JSON.parse(fs.readFileSync(dir+'/initial.json','utf8'));
const oldFn=initial.definitions.find(x=>x.proname==='f_get_tb_ruta_operacion_kpi_operaciones_v2');
const end=oldFn.body.indexOf('END) AS ganancias');assert.ok(end>0);
const start=oldFn.body.lastIndexOf('SUM(CASE',end);
const expr=oldFn.body.slice(start+'SUM('.length,end+'END'.length);
const wa=oldFn.body.indexOf('WHERE op.id_estado <> 10',oldFn.body.indexOf('-- Efectivizacion:'));
const wb=oldFn.body.indexOf('  ) a ON true',wa);assert.ok(wa>0&&wb>wa);
const where=oldFn.body.slice(wa,wb);
const group=(rows,key)=>{const g={};for(const r of rows){const k=key(r);const v=g[k]??={count:0,gain:0,deposit:0,transfer:0,expenses:0};v.count++;v.gain+=Number(r.gain);v.deposit+=Number(r.deposit);v.transfer+=Number(r.transfer);v.expenses+=Number(r.inExpense)+Number(r.outExpense);}for(const v of Object.values(g))for(const k of ['gain','deposit','transfer','expenses'])v[k]=Math.round(v[k]*100)/100;return g;};
(async()=>{const c=make();await c.connect();try{
 await c.query("BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY; SET LOCAL statement_timeout='12s'; SET LOCAL lock_timeout='1s'");
 const live=(await c.query("SELECT prosrc FROM pg_proc WHERE oid='public.f_get_tb_ruta_operacion_kpi_operaciones_v2(character varying,bigint,bigint,bigint)'::regprocedure")).rows[0].prosrc;assert.equal(live,oldFn.body,'Definition changed during audit');
 const raw=(await c.query(`WITH caja AS (SELECT co.*,co.id id_caja,'bbva'::text ruta FROM public.tb_caja_operativa co WHERE co.id=36), contrib AS (
 SELECT op.id,op.tipo_servicio service,op.nombre_estado state,op.id_estado state_id,op.flag_derivado derived,op.flag_retenido retained,
 op.ruta_origen origin,op.ruta_destino destination,op.id_empresa_salida output_company,op.id_empresa_cuenta_salida output_account,
 op.id_caja_cierre closure,op.id_caja_cierre_ingreso income_closure,op.id_caja_cierre_salida output_closure,
 to_char(op.fecha_registro AT TIME ZONE 'America/Lima','YYYY-MM-DD HH24:MI:SS') registered,
 to_char(op.fecha_deposito_cliente AT TIME ZONE 'America/Lima','YYYY-MM-DD HH24:MI:SS') deposited,
 to_char(op.fecha_pagado AT TIME ZONE 'America/Lima','YYYY-MM-DD HH24:MI:SS') paid,
 op.codigo_operacion_deposito_cliente code,op.tipo_flujo_pago_deuda debt_flow,op.id_operacion_match match,
 coalesce(op.monto_deposito_cliente,0) deposit,coalesce(op.monto_transferencia_cliente,0) transfer,
 coalesce(op.resultado_comision_banco_ingreso,0) "inExpense",coalesce(op.resultado_comision_banco_salida,0) "outExpense",
 ${expr} gain FROM public.tb_operacion_proceso op CROSS JOIN caja c ${where}) SELECT * FROM contrib WHERE gain<>0 ORDER BY id`)).rows;
 const rpc=(await c.query("SELECT * FROM f_get_tb_ruta_operacion_kpi_operaciones_v2('bbva',11,37,36)")).rows[0];
 const sum=raw.reduce((a,r)=>a+Number(r.gain),0);assert.ok(Math.abs(sum-Number(rpc.ganancias))<.0001,'Exact gain reconstruction');
 const tray=(await c.query("SELECT * FROM f_get_tb_operacion_bandeja_unificada(p_tab:='UNIFICADO',p_ruta:='bbva',p_id_empresa:=11,p_id_empresa_cuenta_bancaria:=37,p_filtro_estado:='Todos')")).rows.map(r=>r.f_get_tb_operacion_bandeja_unificada);
 const visible=new Set(tray.map(r=>r.id));
 const summary={at:new Date().toISOString(),rpcGain:rpc.ganancias,reconstructed:Math.round(sum*100)/100,byService:group(raw,r=>r.service),byState:group(raw,r=>r.state),byDepositDate:group(raw,r=>r.deposited?.slice(0,10)??'NULL'),byRegistrationDate:group(raw,r=>r.registered?.slice(0,10)??'NULL'),byOutput:group(raw,r=>`${r.output_company}:${r.output_account}`),byVisible:group(raw,r=>visible.has(Number(r.id))?'in_tray':'not_in_tray')};
 const simplified=tray.map(r=>({id:r.id,service:r.tipo_servicio,state:r.nombre_estado,code:r.codigo_operacion_deposito_cliente,registered:r.fecha_registro,deposited:r.fecha_deposito_cliente,closure:r.id_caja_cierre,income_closure:r.id_caja_cierre_ingreso,output_closure:r.id_caja_cierre_salida,derived:r.flag_derivado,deposit:r.monto_deposito_cliente,transfer:r.monto_transferencia_cliente,inExpense:r.resultado_comision_banco_ingreso,outExpense:r.resultado_comision_banco_salida,ingressCompany:r.id_empresa_ingreso,ingressAccount:r.id_empresa_cuenta_ingreso}));
 fs.writeFileSync(dir+'/contributions.json',JSON.stringify({summary,rows:raw,tray:simplified},null,2));console.log(JSON.stringify(summary,null,2));
 console.log(JSON.stringify({largest:raw.slice().sort((a,b)=>Number(b.gain)-Number(a.gain)).slice(0,8).map(({code,...r})=>r)},null,2));
 await c.query('ROLLBACK');}finally{await c.end();}})().catch(e=>{console.error(e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NONE__','[redacted]'));process.exitCode=1;});
