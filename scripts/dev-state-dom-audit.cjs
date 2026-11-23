const fs = require('node:fs');
const { Client } = require('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const root = 'D:/empresa/altoqueperuwk_prod';
const uri = fs.readFileSync(root+'/.env.example','utf8').match(/postgres(?:ql)?:\/\/[^\s"']+/)?.[0];
const u = new URL(uri);
if (u.hostname !== 'aws-0-us-east-2.pooler.supabase.com' || !decodeURIComponent(u.username).includes('ouehhtlrcvcixurgonrb')) throw Error('Development only');
const c = new Client({connectionString:uri,ssl:{ca:fs.readFileSync('C:/Users/Lenovo/Downloads/prod-ca-2021.crt','utf8'),rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:15000,application_name:'codex_dev_states_readonly'});
(async()=>{await c.connect(); try {
 await c.query("BEGIN READ ONLY; SET LOCAL statement_timeout='12s'; SET LOCAL TIME ZONE 'America/Lima'");
 const result={environment:'development',captured:new Date().toISOString()};
 result.functions=(await c.query("SELECT proname, pg_get_function_arguments(oid) args,pg_get_functiondef(oid) definition FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname IN ('f_get_tb_operacion_asistida_bandeja','f_get_tb_operacion_asistida_kpi','f_get_tb_pago_deuda_kpi','f_get_tb_pago_deuda_bandeja','f_get_tb_ruta_operacion_kpi_operaciones_v2','f_get_tb_ruta_operacion_gastos_salida_v2','f_get_tb_operacion_bandeja_unificada')")).rows;
 result.operations=(await c.query("SELECT to_jsonb(t)-ARRAY['dni_cliente','nombre_cliente','email_cliente','celular_cliente'] row FROM tb_operacion_proceso t WHERE fecha_registro >= '2026-10-20 09:00-05' ORDER BY id")).rows.map(x=>x.row);
 result.movements=(await c.query("SELECT to_jsonb(t)-ARRAY['dni_cliente','nombre_cliente'] row FROM tb_operacion_caja t WHERE fecha_registro >= '2026-10-20 09:00-05' ORDER BY id")).rows.map(x=>x.row);
 result.boxes=(await c.query("SELECT to_jsonb(t) row FROM tb_caja_operativa t WHERE id_empresa=7 OR id IN (3,36) ORDER BY id")).rows.map(x=>x.row);
 result.bankKpi=(await c.query("SELECT * FROM f_get_tb_ruta_operacion_kpi_operaciones_v2(p_ruta:='bbva',p_id_empresa:=7)")).rows;
 result.bankExpenses=(await c.query("SELECT * FROM f_get_tb_ruta_operacion_gastos_salida_v2(p_ruta:='bbva',p_id_empresa:=7)")).rows;
 result.assisted={};
 for(const route of ['pos','linkpago']){
  const args=[route,'2026-10-20T00:00:00-05:00','2026-10-31T23:59:59.999-05:00'];
  const kpi=(await c.query('SELECT * FROM f_get_tb_operacion_asistida_kpi($1,$2,$3,p_id_usuario_consulta:=1)',args)).rows;
  const tables={};
  for(const state of [null,'Solicitado','Pagado','Eliminado']){
   const rows=(await c.query('SELECT * FROM f_get_tb_operacion_asistida_bandeja($1,$2,$3,p_id_usuario_consulta:=1,p_nombre_estado:=$4)',[...args,state])).rows;
   tables[state??'Todos']=rows.map(r=>r.f_get_tb_operacion_asistida_bandeja??r).map(({dni_cliente,nombre_cliente,email_cliente,celular_cliente,...rest})=>rest);
  }
  const independent=(await c.query("SELECT count(*)::int total,count(*) FILTER (WHERE id_estado=4)::int paid,coalesce(sum(resultado_comision_servicio) FILTER (WHERE id_estado=4),0) commissions,coalesce(sum(coalesce(resultado_comision_banco_ingreso,0)+coalesce(resultado_comision_banco_salida,0)) FILTER (WHERE id_estado=4),0) expenses,coalesce(sum(monto_transferencia_cliente) FILTER (WHERE id_estado=4),0) out FROM tb_operacion_proceso WHERE ruta_origen=$1 AND fecha_registro BETWEEN $2::timestamptz AND $3::timestamptz AND id_estado<>10",args)).rows;
  result.assisted[route]={kpi,tables,independent};
 }
 result.debtKpi=(await c.query("SELECT * FROM f_get_tb_pago_deuda_kpi('2026-10-20T00:00:00-05:00','2026-10-31T23:59:59.999-05:00',p_id_usuario_consulta:=1)")).rows;
 result.debtIndependent=(await c.query("SELECT count(*) FILTER (WHERE id_estado<>4)::int pending,count(*) FILTER (WHERE id_estado=4)::int paid,sum(monto_deposito_cliente) amount,sum(resultado_comision_servicio) FILTER (WHERE id_estado=4) commissions,sum(coalesce(monto_devuelto,0)) returned FROM tb_operacion_proceso WHERE tipo_flujo_pago_deuda='SOLICITUD' AND id_operacion_padre IS NULL AND fecha_registro BETWEEN '2026-10-20T00:00:00-05:00' AND '2026-10-31T23:59:59.999-05:00'")).rows;
 const op=id=>result.operations.find(x=>x.id===id);
 const sum=(rows,key)=>rows.reduce((n,x)=>n+Number(x[key]??0),0);
 const returns=[op(23301),op(23302)], debtBanks=[op(23294),op(23296),op(23298)];
 const bankExpected={caja_inicial:0,total_recaudado:Number(op(23303).monto_deposito_cliente)+sum(returns,'monto_deposito_cliente'),ingresos:0,salidas:sum(debtBanks,'monto_transferencia_cliente')+Number(op(23289).monto_transferencia_cliente),ganancias:Number(op(23303).monto_deposito_cliente)-Number(op(23303).monto_transferencia_cliente)-Number(op(23303).resultado_comision_banco_ingreso)-Number(op(23303).resultado_comision_banco_salida),gastos_operacionales:sum([op(23303),...returns],'resultado_comision_banco_ingreso')+sum(debtBanks,'resultado_comision_banco_salida'),pendiente_transferencia:sum([op(23303),op(23305),op(23300)],'monto_transferencia_cliente')};
 bankExpected.caja_actual=bankExpected.caja_inicial+bankExpected.total_recaudado+bankExpected.ingresos-bankExpected.salidas;
 result.bankReconciliation=Object.entries(bankExpected).map(([field,expected])=>({field,expected,actual:Number(result.bankKpi[0][field]),equal:Math.abs(expected-Number(result.bankKpi[0][field]))<0.000001}));
 if(result.bankReconciliation.some(x=>!x.equal))throw Error('BBVA reconciliation mismatch');
 result.checks=[...result.bankReconciliation.map(x=>({scope:'bbva',...x}))];
 for(const [route,v] of Object.entries(result.assisted)){
  for(const [field,source] of [['comisiones','commissions'],['gastos','expenses'],['salidas','out'],['total_operaciones','total'],['total_pagadas','paid']])result.checks.push({scope:route,field,expected:Number(v.independent[0][source]),actual:Number(v.kpi[0][field]),equal:Number(v.independent[0][source])===Number(v.kpi[0][field])});
  result.checks.push({scope:route,field:'ganancia',expected:Number(v.independent[0].commissions)-Number(v.independent[0].expenses),actual:Number(v.kpi[0].ganancia),equal:Math.abs(Number(v.independent[0].commissions)-Number(v.independent[0].expenses)-Number(v.kpi[0].ganancia))<0.000001});
 }
 for(const [field,source] of [['total_operaciones_pendientes','pending'],['total_operaciones_pagados','paid'],['monto_solicitados','amount'],['comisiones','commissions'],['monto_devueltos','returned']])result.checks.push({scope:'deuda',field,expected:Number(result.debtIndependent[0][source]),actual:Number(result.debtKpi[0][field]),equal:Number(result.debtIndependent[0][source])===Number(result.debtKpi[0][field])});
 if(result.checks.some(x=>!x.equal))throw Error('KPI reconciliation failed');
 result.blocked=(await c.query("SELECT count(*)::int n FROM pg_stat_activity WHERE cardinality(pg_blocking_pids(pid))>0")).rows;
 fs.mkdirSync(root+'/archivo-historico/outputs/dev-state-dom-audit-20261020',{recursive:true});
 fs.writeFileSync(root+'/archivo-historico/outputs/dev-state-dom-audit-20261020/database.json',JSON.stringify(result,null,2));
 console.log(JSON.stringify({assisted:Object.fromEntries(Object.entries(result.assisted).map(([k,v])=>[k,{kpi:v.kpi,independent:v.independent,tables:Object.fromEntries(Object.entries(v.tables).map(([s,rows])=>[s,rows.map(r=>({id:r.id,state:r.id_estado}))]))}])),debt:result.debtKpi,independent:result.debtIndependent,blocked:result.blocked},null,2));
 } finally {await c.query('ROLLBACK');await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1});
