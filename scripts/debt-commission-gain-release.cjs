const fs=require('node:fs'),assert=require('node:assert/strict');
const {make:devMake,extract}=require('./dev-match-concurrency.cjs');
const prod=process.argv.includes('--production'),deploy=process.argv.includes('--deploy');
const root='D:/empresa/altoqueperuwk_prod',dir=root+'/archivo-historico/outputs/debt-commission-gain-20261023/'+(prod?'production':'development');
fs.mkdirSync(dir,{recursive:true});
const make=prod?require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs').make:devMake;
const names=['f_get_tb_ruta_operacion_kpi_operaciones_v2','f_get_tb_ruta_operacion_ganancias_efectivizacion_v2'];
const norm=s=>s.replace(/\r\n/g,'\n').trim();
const body=s=>norm(s.match(/\bAS (\$\w*\$)([\s\S]*)\1;?\s*$/)[2]);
const candidates=names.map(name=>({name,sql:extract('05.ruta_operacion_y_cajas.sql',name)}));for(const x of candidates)x.body=body(x.sql);
function baseline(x){let s=x.body;if(x.name===names[0]){
 s=s.replace('(COALESCE(a.ganancias, 0) + COALESCE(cm.ganancias, 0))::numeric AS ganancias','COALESCE(a.ganancias, 0)::numeric AS ganancias');
 s=s.replace("         -- Pago Deuda aporta su comisión cobrada, nunca el capital de la familia.\n         AND UPPER(BTRIM(COALESCE(op.tipo_servicio, op.nombre_codigo_servicio, ''))) <> 'PAGO DEUDA'\n",'');
 const a=s.indexOf('  LEFT JOIN LATERAL (\n    SELECT COALESCE(SUM(COALESCE(oc.monto_ganancia, 0)), 0)::numeric AS ganancias\n');const b=s.indexOf('  ) cm ON true\n',a);assert.ok(a>=0&&b>a);s=s.slice(0,a)+s.slice(b+'  ) cm ON true\n'.length);
 }else{const a=s.indexOf('), comisiones_pago_deuda AS (');const b=s.indexOf('\n)\nSELECT',a);assert.ok(a>=0&&b>a);s=s.slice(0,a)+')'+s.slice(b+2);s=s.replace('t.ganancias + pd.ganancias AS ganancias','t.ganancias').replace('FROM total t\nCROSS JOIN comisiones_pago_deuda pd;','FROM total t;');}return norm(s);}
const parameters=[['p_ruta','varchar'],['p_id_empresa','bigint'],['p_id_empresa_cuenta_bancaria','bigint'],['p_id_caja','bigint'],['p_historico','boolean'],['p_fecha_consulta','date']];
function sqlBody(s,args){for(let i=0;i<parameters.length;i++){const [k,type]=parameters[i];s=s.replace(new RegExp('\\b'+k+'\\b','g'),'$'+(i+1)+'::'+type);}return {text:s,values:args};}
const call=async(c,name,args)=> (await c.query(`SELECT * FROM public.${name}(${args.map((_,i)=>'$'+(i+1)).join(',')})`,args)).rows;
const sameOthers=(a,b)=>{const strip=r=>{const {ganancias,...rest}=r;return rest;};assert.deepEqual(a.map(strip),b.map(strip),'Non-gain fields changed');};
const metaSql="SELECT oid,proname name,pg_get_function_arguments(oid) args,pg_get_function_result(oid) result,proacl,proconfig,proowner,prosecdef,pg_get_functiondef(oid) definition,prosrc body FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[]) ORDER BY proname";
async function fixtureTests(c){
 const tables=['tb_caja_operativa','tb_ruta_operacion_caja','tb_operacion_proceso','tb_operacion_caja'];
 for(const t of tables)await c.query(`CREATE TEMP TABLE fx_${t} AS SELECT * FROM public.${t} WITH NO DATA`);
 const fixtureBody=s=>{for(const t of tables)s=s.replaceAll('public.'+t,'pg_temp.fx_'+t);return s;};
 const receipts=[{label:'paid receipt',amount:20,expected:20},{label:'processed, not received',state:8,expected:0},{label:'deleted receipt',state:10,expected:0},{label:'closed receipt',closure:9,expected:0},{label:'before opening',time:'2026-10-23T09:59:59Z',expected:0},{label:'opening boundary',time:'2026-10-23T10:00:00Z',expected:20},{label:'other box',box:99,expected:0},{label:'principal return is not commission',origin:'PAGO_DEUDA_DEVOLUCION',expected:0},{label:'outgoing is not received commission',movement:'SALIDA',expected:0}];
 const report=[];
 for(const route of ['bcp','bbva','interbank','scotiabank','banbif']){
  const special=route==='scotiabank'||route==='banbif',company=special?(route==='scotiabank'?5:7):11,account=special?(route==='scotiabank'?33:16):37;
  for(const t of tables)await c.query(`TRUNCATE fx_${t}`);
  await c.query("INSERT INTO fx_tb_caja_operativa(id,id_empresa,id_empresa_cuenta_bancaria,id_estado,fecha_apertura,saldo_inicial,saldo_actual) VALUES(1,$1,$2,1,'2026-10-23T10:00:00Z',0,0)",[company,account]);
  await c.query('INSERT INTO fx_tb_ruta_operacion_caja(ruta,id_empresa,id_empresa_cuenta_bancaria,id_estado) VALUES($1,$2,$3,1)',[route,company,account]);
  // Parent and child must not become principal income or negative profit.
  await c.query(`INSERT INTO fx_tb_operacion_proceso(id,tipo_servicio,nombre_codigo_servicio,nombre_estado,id_estado,id_empresa_ingreso,id_empresa_cuenta_ingreso,id_empresa_salida,id_empresa_cuenta_salida,ruta_origen,ruta_destino,fecha_registro,fecha_deposito_cliente,fecha_pagado,monto_deposito_cliente,monto_transferencia_cliente,resultado_comision_banco_salida,tipo_flujo_pago_deuda) VALUES
   (101,'Pago Deuda','Pago Deuda','Pagado',4,$1,$2,NULL,NULL,'deuda',$3,'2026-10-23T11:00Z','2026-10-23T11:00Z','2026-10-23T11:00Z',1000,NULL,0,'SOLICITUD'),
   (102,'Pago Deuda','Pago Deuda','Pagado',4,$1,$2,$1,$2,'deuda',$3,'2026-10-23T11:00Z','2026-10-23T11:00Z','2026-10-23T11:00Z',1000,1000,.5,'BANCO'),
   (201,'Efectivizacion','Efectivizacion','Pendiente',3,$1,$2,$1,$2,$3,$3,'2026-10-23T11:00Z','2026-10-23T11:00Z',NULL,100,90,2,NULL)`,[company,account,route]);
  await c.query('UPDATE fx_tb_operacion_proceso SET resultado_comision_banco_ingreso=1 WHERE id=201');
  for(const t of receipts){await c.query('TRUNCATE fx_tb_operacion_caja');
   await c.query(`INSERT INTO fx_tb_operacion_caja(id,id_caja,id_operacion_proceso,id_estado,nombre_estado,id_caja_cierre,fecha_registro,tipo_origen,tipo_movimiento,monto_ganancia,monto_ingreso,monto_salida,monto_gasto) VALUES(1,$1,999,$2,$3,$4,$5,$6,$7,$8,20,0,0)`,[t.box??1,t.state??4,t.state===8?'Procesado':t.state===10?'Eliminado':'Pagado',t.closure??null,t.time??'2026-10-23T11:00:00Z',t.origin??'PAGO_DEUDA_COMISION',t.movement??'INGRESO',t.amount??20]);
   const result=(await c.query(sqlBody(fixtureBody(candidates[0].body),[route,company,account,1]))).rows[0];assert.equal(Number(result.ganancias),7+t.expected,route+' '+t.label);
   if(special){const r=(await c.query(sqlBody(fixtureBody(candidates[1].body),[route,company,account,1,false,'2026-10-23']))).rows[0];assert.equal(Number(r.ganancias),t.expected,'special '+route+' '+t.label);}
   report.push({route,label:t.label,passed:true});
  }
 }
 return report;
}
async function main(){const c=make();await c.connect();try{
 await c.query("BEGIN ISOLATION LEVEL REPEATABLE READ; SET LOCAL lock_timeout='2s'; SET LOCAL statement_timeout='12s'");
 const before=(await c.query(metaSql,[names])).rows;assert.equal(before.length,2);
 for(const x of candidates){const b=before.find(r=>r.name===x.name);assert.equal(norm(b.body),baseline(x),'Baseline drift '+x.name);}
 const tests=prod?[]:await fixtureTests(c);
 const contexts=(await c.query("SELECT rc.ruta,c.id box,c.id_empresa company,c.id_empresa_cuenta_bancaria account FROM tb_ruta_operacion_caja rc JOIN tb_caja_operativa c ON c.id_empresa=rc.id_empresa AND c.id_empresa_cuenta_bancaria=rc.id_empresa_cuenta_bancaria WHERE rc.ruta IN ('bcp','bbva','interbank','scotiabank','banbif') AND rc.id_estado=1 AND c.id_estado=1 ORDER BY rc.ruta,c.id")).rows;
 const oldBody=baseline(candidates[0]),end=oldBody.indexOf('END) AS ganancias'),start=oldBody.lastIndexOf('SUM(CASE',end),gainCase=oldBody.slice(start+4,end+3),whereStart=oldBody.indexOf('WHERE op.id_estado <> 10',oldBody.indexOf('-- Efectivizacion:')),whereEnd=oldBody.indexOf('  ) a ON true',whereStart),baseWhere=oldBody.slice(whereStart,whereEnd);
 const reports=[];
 for(const route of ['bcp','bbva','interbank','scotiabank','banbif']){
  const args=[route,null,null,null],old=await call(c,names[0],args),next=(await c.query(sqlBody(candidates[0].body,args))).rows;sameOthers(old,next);
  const oldDebt=(await c.query(`WITH c AS(SELECT co.*,co.id id_caja,rc.ruta FROM tb_ruta_operacion_caja rc JOIN tb_caja_operativa co ON co.id_empresa=rc.id_empresa AND co.id_empresa_cuenta_bancaria=rc.id_empresa_cuenta_bancaria WHERE rc.ruta=$1 AND rc.id_estado=1 AND co.id_estado=1) SELECT coalesce(sum(${gainCase}),0) value FROM c CROSS JOIN public.tb_operacion_proceso op ${baseWhere} AND upper(trim(coalesce(op.tipo_servicio,op.nombre_codigo_servicio,'')))='PAGO DEUDA'`,[route])).rows[0].value;
  const received=(await c.query(`SELECT coalesce(sum(oc.monto_ganancia),0) value FROM tb_operacion_caja oc JOIN tb_caja_operativa c ON c.id=oc.id_caja JOIN tb_ruta_operacion_caja rc ON rc.id_empresa=c.id_empresa AND rc.id_empresa_cuenta_bancaria=c.id_empresa_cuenta_bancaria WHERE rc.ruta=$1 AND rc.id_estado=1 AND c.id_estado=1 AND oc.id_caja_cierre IS NULL AND oc.fecha_registro>=c.fecha_apertura AND oc.id_estado=4 AND upper(trim(oc.nombre_estado))='PAGADO' AND upper(trim(oc.tipo_origen))='PAGO_DEUDA_COMISION' AND upper(trim(oc.tipo_movimiento))='INGRESO'`,[route])).rows[0].value;
  const expected=Number(old[0].ganancias)-Number(oldDebt)+Number(received);assert.ok(Math.abs(Number(next[0].ganancias)-expected)<.0001,'Route gain reconciliation '+route);
  reports.push({args,old,next,oldDebt,received,expected});
 }
 const companyChecks=[];
 for(const x of contexts){const args=[x.ruta,x.company,x.account,x.box];const old=await call(c,names[0],args),next=(await c.query(sqlBody(candidates[0].body,args))).rows;sameOthers(old,next);companyChecks.push({context:x,args,old,next});}
 const specialChecks=[];for(const x of contexts.filter(x=>(x.ruta==='scotiabank'&&((x.company==='5'&&x.account==='33')||(x.company==='8'&&x.account==='7')))||(x.ruta==='banbif'&&x.company==='7'&&x.account==='16'))){
  for(const historical of [false,true]){const args=[x.ruta,x.company,x.account,x.box,historical,'2026-10-23'];const old=await call(c,names[1],args),next=(await c.query(sqlBody(candidates[1].body,args))).rows;sameOthers(old,next);if(historical)assert.deepEqual(old,next,'Special historical unchanged');specialChecks.push({context:x,args,old,next});}
 }
 const report={environment:prod?'production':'development',at:new Date().toISOString(),tests,routeReports:reports,companyChecks,specialChecks};fs.writeFileSync(dir+'/validation.json',JSON.stringify(report,null,2));
 if(deploy){assert.ok(!fs.existsSync(dir+'/deployed.json'),'Already deployed');if(prod){const dev=JSON.parse(fs.readFileSync(dir.replace('/production','/development')+'/deployed.json','utf8'));assert.equal(dev.committed,true);for(const x of candidates)assert.equal(norm(fs.readFileSync(dir.replace('/production','/development')+'/'+x.name+'.body.sql','utf8')),x.body);}
  fs.writeFileSync(dir+'/before.json',JSON.stringify(before,null,2));fs.writeFileSync(dir+'/rollback.sql','BEGIN;\n'+before.map(x=>x.definition+';').join('\n')+'\nCOMMIT;\n');
  for(const x of candidates){const original=before.find(b=>b.name===x.name);const sql=original.definition.replace(/AS (\$\w*\$)[\s\S]*\1;?\s*$/,()=>`AS $debt_gain$\n${x.body}\n$debt_gain$;`);await c.query(sql);fs.writeFileSync(dir+'/'+x.name+'.body.sql',x.body);}
  const after=(await c.query(metaSql,[names])).rows;for(const b of before){const a=after.find(x=>x.name===b.name);const strip=x=>{const {definition,body,...r}=x;return r;};assert.deepEqual(strip(a),strip(b));assert.equal(norm(a.body),candidates.find(x=>x.name===b.name).body);}
  for(const r of reports)assert.deepEqual(await call(c,names[0],r.args),r.next,'Compiled route result');for(const r of specialChecks)assert.deepEqual(await call(c,names[1],r.args),r.next,'Compiled special result');
  await c.query("NOTIFY pgrst, 'reload schema'");await c.query('COMMIT');fs.writeFileSync(dir+'/deployed.json',JSON.stringify({committed:true,at:new Date().toISOString(),functions:names,routeReports:reports,companyCount:companyChecks.length,specialChecks},null,2));
  const post=(await c.query(metaSql,[names])).rows;for(const x of post)assert.equal(norm(x.body),candidates.find(y=>y.name===x.name).body,'Postcommit body');
 }else await c.query('ROLLBACK');
 console.log(JSON.stringify({committed:deploy,environment:prod?'production':'development',fixtureTests:tests.length,companyCount:companyChecks.length,routeReports:reports.map(r=>({route:r.args[0],before:r.old[0].ganancias,removeOldDebt:r.oldDebt,receivedCommission:r.received,after:r.next[0].ganancias})),habita:companyChecks.filter(r=>r.context.company==='11').map(r=>({route:r.context.ruta,account:r.context.account,before:r.old[0].ganancias,after:r.next[0].ganancias})),specialChecks:specialChecks.map(r=>({route:r.context.ruta,company:r.context.company,historical:r.args[4],before:r.old[0].ganancias,after:r.next[0].ganancias}))},null,2));
 }catch(e){await c.query('ROLLBACK').catch(()=>{});throw e;}finally{await c.end();}}
main().catch(e=>{console.error(e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NONE__','[redacted]'));process.exitCode=1;});
