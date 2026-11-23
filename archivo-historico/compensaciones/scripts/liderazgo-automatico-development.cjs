// Desarrollo exclusivamente; fixtures de sueldo/equipo siempre en rollback.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {connection,root} = require('./db-development.cjs');
const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
const read=(file)=>fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');
const extract=(file,name)=>{const match=read(file).match(new RegExp(`CREATE OR REPLACE FUNCTION public\\.${name}\\([\\s\\S]*?\\n\\$\\$;`));if(!match)throw Error(`Falta funcion ${name}`);return match[0];};
const table=read('17.compensaciones_personal_configuracion.sql').split('-- Equipo real con vigencia mensual. La sede no sustituye esta relacion.')[1].split('CREATE TABLE IF NOT EXISTS public.tb_compensacion_plan (')[0];
async function install(){
  await c.query(table);
  await c.query(read('29.compensaciones_liderazgo_automatico.sql'));
  await c.query(extract('20.compensaciones_seguridad_personal_funciones.sql','f_private_compensacion_evento_contexto'));
  await c.query(extract('30.compensaciones_preliquidacion_funciones.sql','f_private_compensacion_liquidacion_simular'));
}
async function claims(actor){await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor.auth_user_id,JSON.stringify({sub:actor.auth_user_id,role:'authenticated'})]);}
async function denied(sql,args,pattern){await c.query('SAVEPOINT denied');let error;try{await c.query(sql,args);}catch(cause){error=cause;}await c.query('ROLLBACK TO SAVEPOINT denied');assert.ok(error,'Se esperaba denegacion');assert.match(error.message,pattern);}
(async()=>{await c.connect();try{
  await c.query('BEGIN');await install();
  const actor=(await c.query("SELECT id,auth_user_id FROM tb_usuario WHERE (id_rol=1 OR flag_super_admin) AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1")).rows[0];await claims(actor);
  const leader=(await c.query("SELECT c.id FROM tb_compensacion_colaborador c JOIN tb_compensacion_asignacion a ON a.id_colaborador=c.id JOIN tb_compensacion_cargo ca ON ca.id=a.id_cargo WHERE ca.codigo='JEFE_TIENDA' AND a.fecha_fin IS NULL ORDER BY c.id LIMIT 1")).rows[0];assert.ok(leader,'Falta jefe desarrollo');
  const persons=(await c.query("SELECT c.id FROM tb_compensacion_colaborador c WHERE c.id<>$1 ORDER BY c.id LIMIT 4",[leader.id])).rows;assert.equal(persons.length,4);
  const source='2090-12-01',month='2091-01-01';
  const period=(await c.query("INSERT INTO tb_compensacion_periodo(periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre) VALUES($1,'QA liderazgo rollback',$1,'2090-12-31',$2) RETURNING id",[source,actor.id])).rows[0];
  const concept=(await c.query("SELECT id FROM tb_compensacion_concepto WHERE codigo='BONO_PUNTUALIDAD'")).rows[0];
  const calculation=async()=> (await c.query('SELECT f_private_compensacion_liderazgo_mes($1,$2) v',[month,leader.id])).rows[0].v;
  assert.equal((await calculation()).estado,'SIN_EQUIPO');
  for(let index=0;index<3;index++){
    await c.query('SELECT f_put_compensacion_equipo_liderazgo($1,$2,$3)',[leader.id,persons[index].id,source]);
    const liq=(await c.query("INSERT INTO tb_compensacion_liquidacion(id_periodo,id_colaborador,numero_calculo,estado_liquidacion,colaborador_snapshot,fecha_calculo,fecha_aprobacion,id_usuario_calcula,total_bonos,total_pagar) VALUES($1,$2,1,'APROBADA','{}',now(),now(),$3,$4,$4) RETURNING id",[period.id,persons[index].id,actor.id,index<2?50:0])).rows[0];
    if(index<2)await c.query("INSERT INTO tb_compensacion_liquidacion_detalle(id_liquidacion,id_concepto,tipo_origen,clave_origen,concepto_codigo_snapshot,concepto_nombre_snapshot,categoria_snapshot,naturaleza_snapshot,importe) VALUES($1,$2,'MANUAL',$3,'BONO_PUNTUALIDAD','QA puntualidad','BONO','INGRESO',50)",[liq.id,concept.id,`QA:${index}`]);
  }
  let result=await calculation();assert.equal(result.estado,'CALCULADO');assert.equal(result.elegibles,2);assert.equal(result.importe,60);assert.equal(result.mes_fuente,source);assert.equal(result.detalles.length,1);assert.equal(result.detalles[0].cantidad,2);
  assert.deepEqual(await calculation(),result,'Calculo idempotente');
  const current=(await c.query("INSERT INTO tb_compensacion_periodo(periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre) VALUES($1,'QA destino rollback',$1,'2091-01-31',$2) RETURNING id",[month,actor.id])).rows[0];
  const simulated=(await c.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v',[current.id,leader.id])).rows[0].v;
  const lines=simulated.detalles.filter((item)=>item.concepto_codigo==='BONO_LIDERAZGO');assert.equal(lines.length,1);assert.equal(lines[0].importe,60);
  assert.ok(simulated.tramos.some((tramo)=>String(tramo.id_asignacion)===String(lines[0].id_asignacion) && String(tramo.id_plan_version)===String(lines[0].id_plan_version) && tramo.fecha_inicio===lines[0].fecha_inicio_tramo && tramo.fecha_fin===lines[0].fecha_fin_tramo),'La linea debe enlazar un tramo real del sueldo');
  await c.query('SELECT f_put_compensacion_equipo_liderazgo($1,$2,$3)',[leader.id,persons[3].id,source]);
  result=await calculation();assert.equal(result.estado,'PENDIENTE');assert.equal(result.importe,null);assert.equal(result.detalles.length,0);
  await denied('SELECT f_put_compensacion_equipo_liderazgo($1,$1,$2)',[leader.id,source],/propio subordinado/);
  await denied('SELECT f_put_compensacion_equipo_liderazgo($1,$2,$3)',[leader.id,persons[0].id,'2091-01-01'],/ya tiene un jefe/);
  const type=(await c.query("SELECT id FROM tb_compensacion_evento_tipo WHERE codigo='LIDERAZGO_SUBORDINADO'")).rows[0];
  await denied("SELECT f_private_compensacion_evento_contexto($1,'REGISTRAR')",[type.id],/automatico/);
  const atc=(await c.query("SELECT auth_user_id FROM tb_usuario WHERE id_rol=4 AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1")).rows[0];await claims(atc);
  await c.query('SET LOCAL ROLE authenticated');
  await denied('SELECT f_get_compensacion_liderazgo($1,$2)',[month,leader.id],/Atencion|acceso|Solo/);
  await denied('SELECT * FROM tb_compensacion_equipo_liderazgo',[],/permission denied/);
  await c.query('RESET ROLE');await claims(actor);
  const jefeUser=(await c.query("SELECT u.id,u.auth_user_id,c.id colaborador FROM tb_usuario u JOIN tb_compensacion_colaborador c ON c.id_usuario=u.id WHERE u.id_rol=3 AND u.auth_user_id IS NOT NULL ORDER BY u.id LIMIT 1")).rows[0];
  assert.ok(jefeUser,'Falta jefe de prueba');
  // Permiso exclusivamente dentro de la transaccion de QA, nunca persistido.
  await c.query("INSERT INTO tb_permiso_usuario(id_usuario,id_permiso_menu,id_estado,id_usuario_registra) SELECT $1,pm.id,e.id,$2 FROM tb_permiso_menu pm CROSS JOIN tb_estado e WHERE pm.ruta='/compensaciones/otros-bonos/liderazgo_subordinado' AND upper(e.nombre)='ACTIVO' LIMIT 1 ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=excluded.id_estado",[jefeUser.id,actor.id]);
  await claims(jefeUser);await c.query('SET LOCAL ROLE authenticated');
  const own=(await c.query('SELECT f_get_compensacion_liderazgo($1,NULL) v',[month])).rows[0].v;
  assert.equal(own.puede_configurar,false);assert.equal(own.personas.length,0);assert.ok(own.jefes.every((item)=>String(item.id)===String(jefeUser.colaborador)));
  await denied('SELECT f_get_compensacion_liderazgo($1,$2)',[month,persons.find((person)=>String(person.id)!==String(jefeUser.colaborador)).id],/propio equipo/);
  await denied('SELECT f_put_compensacion_equipo_liderazgo($1,$2,$3)',[leader.id,persons[0].id,source],/Solo administracion/);
  await c.query('RESET ROLE');await claims(actor);
  console.log('Liderazgo: mes anterior/anio cruzado, 2 de 3 = S/60, sueldo integrado, idempotencia, fuente pendiente, autoasignacion, solapamiento, manual y acceso ATC comprobados.');
  await c.query('ROLLBACK');console.log('Fixtures y cambios transaccionales revertidos.');
  if(process.argv.includes('--apply-development')){await c.query('BEGIN');await install();await c.query('COMMIT');console.log('Funciones y tabla instaladas en desarrollo. No se guardaron equipos, bonos ni sueldos de prueba.');}
}catch(cause){await c.query('ROLLBACK');throw cause;}finally{await c.end();}})().catch((cause)=>{console.error(cause.message);process.exitCode=1;});
