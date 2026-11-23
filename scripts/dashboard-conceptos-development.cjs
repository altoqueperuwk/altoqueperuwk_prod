// Verifica nombres y conserva intactos codigos/fuentes/importes. Solo entorno de desarrollo.
const fs=require('node:fs'),path=require('node:path'),os=require('node:os'),assert=require('node:assert/strict');
const {connection,artifactDir}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(path.join(os.tmpdir(),'codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg'));
const sql=fs.readFileSync('backend/backend_implementacion/101.compensaciones_nombres_conceptos.sql','utf8');
const patch=sql.slice(sql.indexOf('BEGIN;')+6,sql.indexOf('COMMIT;'));
const rows=async(q,p=[])=>(await c.query(q,p)).rows;
const codes=['COMISION_REGISTRO_EFECTIVIZACION','COMISION_CALIFICACION_PRESENCIAL'];
const catalog=async rol=>rows('select * from f_private_compensacion_mis_bonos_catalogo($1) order by codigo',[rol]);
const rpc=async(q,p=[])=>{await c.query('set local role authenticated');try{return(await rows(q,p))[0].v;}finally{await c.query('reset role').catch(()=>{});}};
const strip=data=>data.map(({concepto,...rest})=>rest);
(async()=>{await c.connect();try{
 await c.query('begin');const roles=[1,2,3,4,5,6];const before=new Map();for(const r of roles)before.set(r,await catalog(r));
 const tableBefore=await rows('select * from tb_compensacion_concepto where codigo=any($1) order by codigo',[codes]);
 const atc=(await rows("select auth_user_id from tb_usuario where username='atc_ivonne'"))[0];assert.ok(atc);
 await c.query("select set_config('request.jwt.claim.sub',$1,true)",[atc.auth_user_id]);
 const args=['2026-11-01','SEGUIMIENTO',null,null,1,100];
 const beforeRpc=await rpc('select f_get_compensacion_mis_bonos_descuentos($1::date,$2::text,$3::text,$4::text,$5::integer,$6::integer) v',args);
 await c.query(patch);await c.query(patch); // Idempotencia: no inserta conceptos adicionales.
 for(const rol of roles){const after=await catalog(rol);assert.deepEqual(strip(after),strip(before.get(rol)));for(const row of after){if(codes.includes(row.codigo))assert.equal(row.concepto,row.codigo===codes[0]?'Registro Nuevo':'Atención Calificada');}}
 const tableAfter=await rows('select * from tb_compensacion_concepto where codigo=any($1) order by codigo',[codes]);
 assert.deepEqual(tableAfter.map(({nombre,...r})=>r),tableBefore.map(({nombre,...r})=>r));assert.equal(tableAfter.length,2);
 const afterRpc=await rpc('select f_get_compensacion_mis_bonos_descuentos($1::date,$2::text,$3::text,$4::text,$5::integer,$6::integer) v',args);
 assert.deepEqual(afterRpc.kpis,beforeRpc.kpis);assert.deepEqual(strip(afterRpc.items),strip(beforeRpc.items));
 for(const group of [afterRpc.items,afterRpc.conceptos])for(const row of group){if(codes.includes(row.codigo))assert.equal(row.concepto,row.codigo===codes[0]?'Registro Nuevo':'Atención Calificada');}
 await c.query('rollback');
 if(process.argv.includes('--apply')){await c.query('begin');await c.query(patch);await c.query('commit');}
 const dir=artifactDir('dashboard-conceptos');fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({passed:true,applied:process.argv.includes('--apply'),checks:['catalogos de seis roles sin cambios de codigos/fuentes','tabla: solo nombres','RPC ATC tabla/filtro actualizados e importes intactos','idempotencia'],fixturesRolledBack:true},null,2));console.log(JSON.stringify({passed:true,applied:process.argv.includes('--apply'),dir}));
}catch(e){await c.query('rollback').catch(()=>{});throw e;}finally{await c.end();}})().catch(e=>{console.error(e.message,e.where||'');process.exitCode=1});
