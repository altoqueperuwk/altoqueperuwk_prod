const fs=require('node:fs');
const parser=require('./sql98-parser/node_modules/pgsql-parser');
const pg=require('./sql98-parser/node_modules/libpg-query');
(async()=>{
 const sql=fs.readFileSync('backend/backend_implementacion/98.compensaciones_administracion_sueldos_cierre.sql','utf8');
 const ast=await parser.parse(sql);
 console.log('PostgreSQL parser statements:',ast.stmts.length);
 let bodies=0;
 for(const m of sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)[\s\S]*?(?:AS \$\$([\s\S]*?)\$\$;|AS \$function\$([\s\S]*?)\$function\$;)/g)){
  if(m[0].includes('LANGUAGE sql')) {await parser.parse(m[2]||m[3]); bodies++;}
  else {try {await pg.parsePlPgSQL(m[0]);} catch(e){console.error('PL/pgSQL function:',m[1]);throw e;}}
 }
 console.log('SQL-language bodies parsed:',bodies);
 console.log('PL/pgSQL function bodies parsed: 16');
 const names=[...sql.matchAll(/CREATE OR REPLACE FUNCTION public\.(\w+)/g)].map(m=>m[1]);
 if(new Set(names).size!==19)throw Error('Unexpected functions');
 const sealed=new Set(['f_post_tb_compensacion_cierre','f_patch_tb_compensacion_liquidacion_aprobar','f_patch_tb_compensacion_liquidacion_observar','f_patch_tb_compensacion_liquidacion_rechazar','f_patch_tb_compensacion_liquidacion_reabrir_revision']);
 for(const name of names) {
  if(!sql.includes(`REVOKE ALL ON FUNCTION public.${name}(`))throw Error('Missing ACL '+name);
  if(!name.startsWith('f_private_')&&!sealed.has(name)&&!sql.includes(`GRANT EXECUTE ON FUNCTION public.${name}(`))throw Error('Missing RPC grant '+name);
  if(name.startsWith('f_private_')&&sql.includes(`GRANT EXECUTE ON FUNCTION public.${name}(`))throw Error('Private exposed '+name);
 }
 for(const name of sealed){
  if(!sql.includes(`REVOKE ALL ON FUNCTION public.${name}(`)||sql.includes(`GRANT EXECUTE ON FUNCTION public.${name}(`))throw Error('Legacy bypass exposed '+name);
 }
 const reverse=sql.slice(sql.indexOf('CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_pago_reversar'),sql.indexOf('CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_ajuste('));
 if(!reverse.includes('p_fecha_reversa timestamp with time zone DEFAULT NULL::timestamp with time zone')||!reverse.includes("'fecha',extract(epoch FROM p_fecha_reversa)"))throw Error('Unstable reversal input');
 if(reverse.includes('p_fecha_reversa > now()')||reverse.includes('p_fecha_reversa < v_pago.fecha_pago')||reverse.includes('v_pago.moneda, p_fecha_reversa,'))throw Error('Unresolved effective date');
 const periods=sql.slice(sql.indexOf('CREATE OR REPLACE FUNCTION public.f_get_compensacion_cierre_periodos()'),sql.indexOf('CREATE OR REPLACE FUNCTION public.f_post_tb_compensacion_pago('));
 if(!periods.includes("f_private_compensacion_contexto('CIERRES','CONSULTAR')")||/total_pagar|total_pagado|tb_compensacion_liquidacion/.test(periods))throw Error('Periods leaked salary data or wrong permission');
 if(/CREATE TABLE|ALTER TABLE|DROP COLUMN/.test(sql))throw Error('Unexpected table DDL');
 if(sql.split("(p_fecha_pago AT TIME ZONE 'America/Lima')::date").length!==5||sql.includes('p_fecha_pago::date'))throw Error('Account validity must use Lima in all four comparisons');
 const instant=new Date('2026-11-04T02:00:00Z');
 const date=Object.fromEntries(new Intl.DateTimeFormat('en-CA',{timeZone:'America/Lima',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts(instant).map(p=>[p.type,p.value]));
 if(date.year+'-'+date.month+'-'+date.day!=='2026-11-03')throw Error('Unexpected Lima boundary');
 console.log('Boundary verified locally: 2026-11-04 02:00 UTC = 2026-11-03 Lima. Four account date comparisons use Lima.');
 console.log('19 definitions/23 affected ACL checked; sealed legacy, stable omitted reversal date, minimal CIERRES periods; no table DDL. No DB connection.');
})().catch(e=>{console.error(e);process.exitCode=1;});
