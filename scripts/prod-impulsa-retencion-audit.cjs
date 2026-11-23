const fs=require('node:fs');
const {make}=require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs');
const dir='D:/empresa/altoqueperuwk_prod/archivo-historico/outputs/impulsa-retencion-prod-20261021';
(async()=>{const c=make();await c.connect();try{
 await c.query("BEGIN READ ONLY; SET LOCAL statement_timeout='12s'; SET LOCAL lock_timeout='1s'");
 const definitions=(await c.query("SELECT proname,pg_get_function_arguments(oid) args,pg_get_functiondef(oid) definition FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[['f_get_tb_ruta_operacion_kpi_operaciones_v2','f_get_tb_ruta_operacion_gastos_salida_v2','f_get_tb_recaudacion_cuenta_flag_retenida']])).rows;
 const context=(await c.query("SELECT e.id company,e.nombre,ecb.id account,ecb.id_banco bank,b.nombre banco,c.id box,c.fecha_apertura FROM tb_empresa e JOIN tb_empresa_cuenta_bancaria ecb ON ecb.id_empresa=e.id JOIN tb_banco b ON b.id=ecb.id_banco LEFT JOIN tb_caja_operativa c ON c.id_empresa=e.id AND c.id_empresa_cuenta_bancaria=ecb.id WHERE e.id=4 AND ecb.id_banco=2")).rows;
 const results=[];for(const x of context){const args=['bcp',x.company,x.account,x.box];results.push({context:x,retained:(await c.query('SELECT f_get_tb_recaudacion_cuenta_flag_retenida($1,$2) value',['bcp',x.account])).rows[0].value,kpi:(await c.query('SELECT * FROM f_get_tb_ruta_operacion_kpi_operaciones_v2($1,$2,$3,$4)',args)).rows,gastosSalida:(await c.query('SELECT f_get_tb_ruta_operacion_gastos_salida_v2($1,$2,$3,$4) value',args)).rows[0].value});}
 await c.query('ROLLBACK');
 fs.mkdirSync(dir,{recursive:true});fs.writeFileSync(dir+'/database.json',JSON.stringify({at:new Date().toISOString(),definitions,results},null,2));
 console.log(JSON.stringify({results,functions:definitions.map(x=>({name:x.proname,args:x.args,impulsaConditions:x.definition.split('\n').filter(l=>/id_empresa.*= 4.*(id_empresa_cuenta|ecb\.id).*?= 3/.test(l)),retentionReferences:x.definition.split('\n').filter(l=>/retenid|retencion/i.test(l)).slice(0,14)}))},null,2));
 // Inspect only public deployment artifacts; no browser session or customer data.
 const base='https://altoqueperuwk-prod.pages.dev';const html=await (await fetch(base+'/operaciones/bcp')).text();
 const assets=[...html.matchAll(/(?:src|href)="([^\"]+\.js)"/g)].map(m=>new URL(m[1],base).href);
 const queue=[...new Set(assets)],seen=new Set(),hits=[];
 while(queue.length&&seen.size<120){const url=queue.shift();if(seen.has(url)||!url.startsWith(base+'/assets/'))continue;seen.add(url);const r=await fetch(url);if(!r.ok)continue;const s=await r.text();
  if(s.includes('5:3:33')){const i=s.indexOf('5:3:33');hits.push({asset:url,retentionCode:s.slice(Math.max(0,i-100),i+750),impulsa:s.includes('4:2:3'),habita:s.includes('11:2:12'),abitex:s.includes('12:2:14')});}
  for(const m of s.matchAll(/["'](?:\.\/|\/assets\/)?([a-zA-Z0-9_-]+\.js)["']/g)){const next=new URL(m[1],url).href;if(!seen.has(next))queue.push(next);}
 }
 const web={at:new Date().toISOString(),assetsChecked:seen.size,hits};fs.writeFileSync(dir+'/frontend.json',JSON.stringify(web,null,2));console.log(JSON.stringify(web,null,2));
 }finally{await c.end();}})().catch(e=>{console.error(e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NONE__','[redacted]'));process.exitCode=1;});
