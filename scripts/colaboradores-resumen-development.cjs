// Instala solo SQL106 en desarrollo después de probar consultas dentro de ROLLBACK.
const fs=require('node:fs'),assert=require('node:assert/strict');
const {connection}=require('../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection('C:/Users/Lenovo/AppData/Local/Temp/codex-compensacion-pg-5b9fbd7dcd6041278643b580fc8ae5c2/node_modules/pg');
const source=fs.readFileSync('backend/backend_implementacion/106.compensaciones_colaboradores_resumen.sql','utf8');
const fn=source.match(/CREATE OR REPLACE FUNCTION public\.f_get_tb_compensacion_colaborador\([\s\S]*?\$\$;/)[0];
(async()=>{assert.match(c.connectionParameters.host+' '+c.connectionParameters.user,/ouehhtlrcvcixurgonrb/);await c.connect();try{
 assert.equal((await c.query('select system_identifier::text id from pg_control_system()')).rows[0].id,'7666007964130682852');
 await c.query('BEGIN');await c.query(fn);
 const actors=(await c.query("select auth_user_id,id_rol from tb_usuario u join tb_estado e on e.id=u.id_estado where auth_user_id is not null and upper(btrim(e.nombre))='ACTIVO' and id_rol in(1,2,4) order by id_rol,u.id")).rows;
 const tests=[];
 for(const role of [1]){
  const actor=actors.find(a=>Number(a.id_rol)===role);if(!actor)continue;
  await c.query("select set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor.auth_user_id,JSON.stringify({sub:actor.auth_user_id,role:'authenticated'})]);
  await c.query('SET LOCAL ROLE authenticated');
  const call=async(extra='')=>(await c.query(`select public.f_get_tb_compensacion_colaborador_ficha(p_tamano_pagina=>1${extra}) d`)).rows[0].d;
  const first=await call();const items=[];
  for(let page=1;page<=Math.max(1,first.total_paginas);page++){const r=await call(',p_pagina=>'+page);assert.deepEqual(r.resumen,first.resumen);items.push(...r.items);}
  assert.equal(first.resumen.colaboradores,items.length);
  assert.equal(first.resumen.activos,items.filter(x=>x.estado_nombre.trim().toUpperCase()==='ACTIVO').length);
  assert.equal(first.resumen.inactivos,items.filter(x=>x.estado_nombre.trim().toUpperCase()==='INACTIVO').length);
  assert.equal(first.resumen.sedes,new Set(items.map(x=>x.asignacion?.id_sucursal).filter(Boolean)).size);
  const empty=await call(",p_busqueda=>'__sin_resultados_qa_106__'");assert.deepEqual(empty.resumen,{colaboradores:0,activos:0,inactivos:0,sedes:0});
  tests.push('KPI, paginacion, alcance y vacio rol '+role);
  if(role===1){const users=(await c.query('select * from public.f_get_tb_compensacion_usuario_elegible()')).rows;assert.ok(users.every(row=>Object.values(row)[0].id_colaborador===null));tests.push('elegibles sin ficha');}
  await c.query('RESET ROLE');
 }
 await c.query('SAVEPOINT sin_sesion');
 await c.query("select set_config('request.jwt.claim.sub','',true),set_config('request.jwt.claims','{}',true)");
 await c.query('SET LOCAL ROLE authenticated');
 await assert.rejects(()=>c.query('select public.f_get_tb_compensacion_colaborador_ficha()'));
 await c.query('ROLLBACK TO SAVEPOINT sin_sesion');tests.push('sesion requerida');
 await c.query('ROLLBACK');
 if(process.argv.includes('--apply-development')){await c.query('BEGIN');await c.query(fn);await c.query("NOTIFY pgrst,'reload schema'");await c.query('COMMIT');}
 console.log(JSON.stringify({tests,transactionRolledBack:true,appliedDevelopment:process.argv.includes('--apply-development'),dataChanged:false}));
}finally{await c.query('ROLLBACK').catch(()=>{});await c.end();}})().catch(e=>{console.error(e.message);process.exitCode=1;});

