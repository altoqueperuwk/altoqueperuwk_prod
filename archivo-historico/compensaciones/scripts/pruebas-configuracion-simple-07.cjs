// Datos ficticios dentro del SAVEPOINT B02: siempre se revierten.
module.exports=async client=>require('./pruebas-b02.cjs')(client,async(c,ctx,check,simulate)=>{
  await c.query('UPDATE tb_compensacion_asignacion SET id_cargo=$1,id_jornada=$2 WHERE id=-92004',[ctx.cargo,ctx.jornada]);
  await c.query("DELETE FROM tb_asistencia_jornada WHERE id_colaborador=-92003");
  await c.query(`INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario)
    OVERRIDING SYSTEM VALUE SELECT -202000-row_number() OVER(ORDER BY d),-92003,-92004,d::date,'COMPLETO','MANUAL',$1
    FROM generate_series('2027-02-01'::timestamp,'2027-02-28'::timestamp,interval '1 day') d WHERE extract(isodow FROM d)<7`,[ctx.actor]);
  await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,id_cargo,tipo_calculo,monto,configuracion,id_estado,id_usuario)
    OVERRIDING SYSTEM VALUE SELECT -201001,-92002,id,$1,'FIJO',300,'{"umbral_porcentaje":80}',$2,$3 FROM tb_compensacion_concepto WHERE codigo='BONO_META_AREA'`,[ctx.cargo,ctx.estado,ctx.actor]);
  await c.query(`INSERT INTO tb_compensacion_meta_sede(id,id_plan_version,id_sucursal,codigo_indicador,periodo,valor_meta,unidad,id_estado,id_usuario)
    OVERRIDING SYSTEM VALUE VALUES(-201002,-92002,$1,'SAFETYPAY_MONTO','2027-02-01',1000,'MONTO',$2,$3)`,[ctx.sede,ctx.estado,ctx.actor]);
  await c.query(`INSERT INTO tb_operacion_proceso(id,tipo_servicio,ruta_destino,nombre_estado,monto_deposito_cliente,fecha_pagado,id_usuario)
    OVERRIDING SYSTEM VALUE VALUES(-201003,'EFECTIVIZACION','safetypay','PAGADO',799,'2027-02-10 12:00-05',$1)`,[ctx.actor]);
  const evaluate=async()=> (await c.query("SELECT f_private_compensacion_meta_evaluar(-92001,$1,'2027-02-01') AS v",[ctx.sede])).rows[0].v;
  const auto=async()=> (await c.query('SELECT f_private_compensacion_meta_area_calcular(-92005,-92003) AS v')).rows[0].v;
  const bonus=async()=>Number((await auto()).detalles[0]?.importe||0);
  check('meta_79_9_no_bono',await bonus(),0);
  await c.query('UPDATE tb_operacion_proceso SET monto_deposito_cliente=800 WHERE id=-201003');
  check('meta_80_bolsa_completa',await bonus(),300);
  check('motor_integra_meta',(await simulate()).detalles.filter(x=>x.concepto_codigo==='BONO_META_AREA').length,1);
  check('meta_snapshot_fuente',(await auto()).detalles[0].datos_origen.meta.fuente,'OPERACIONES_PAGADAS_SAFETYPAY_V1');
  const user=(await c.query('SELECT id FROM tb_usuario u WHERE NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador co WHERE co.id_usuario=u.id) ORDER BY id LIMIT 1')).rows[0]?.id;
  if(!user)throw Error('Falta usuario disponible para prueba de reparto');
  await c.query(`INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra)
    OVERRIDING SYSTEM VALUE VALUES(-201004,$1,'TEST_META_07','Prueba','Segundo ficticio meta','2027-02-01',$2,$3)`,[user,ctx.estado,ctx.actor]);
  await c.query(`INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario)
    OVERRIDING SYSTEM VALUE VALUES(-201005,-201004,$1,$2,$3,-92001,'2027-02-01','2027-02-28',$4,$5)`,[ctx.cargo,ctx.sede,ctx.jornada,ctx.estado,ctx.actor]);
  check('poblacion_pendiente_bloquea',(await auto()).bloqueos[0].codigo,'META_POBLACION_PENDIENTE');
  await c.query(`INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario)
    OVERRIDING SYSTEM VALUE SELECT -203000-row_number() OVER(ORDER BY d),-201004,-201005,d::date,'COMPLETO','MANUAL',$1
    FROM generate_series('2027-02-01'::timestamp,'2027-02-28'::timestamp,interval '1 day') d WHERE extract(isodow FROM d)<7`,[ctx.actor]);
  check('reparto_dos_asesores',await bonus(),150);
  await c.query('UPDATE tb_compensacion_regla SET monto=300.01 WHERE id=-201001');
  const second=(await c.query('SELECT f_private_compensacion_meta_area_calcular(-92005,-201004) AS v')).rows[0].v;
  check('reparto_centavos_suma_exacta',Math.round((await bonus()+Number(second.detalles[0].importe))*100),30001);
  await c.query("UPDATE tb_asistencia_jornada SET estado_dia='AUSENTE' WHERE id_colaborador=-201004 AND fecha>'2027-02-16'");
  check('menos_15_dias_no_participa',await bonus(),300.01);
  await c.query('UPDATE tb_compensacion_regla SET tope_importe=250 WHERE id=-201001');
  check('bolsa_respeta_tope',await bonus(),250);
  await c.query(`INSERT INTO tb_operacion_proceso(id,tipo_servicio,ruta_destino,nombre_estado,monto_deposito_cliente,fecha_pagado,id_usuario)
    OVERRIDING SYSTEM VALUE VALUES(-201006,'POS','safetypay','PAGADO',999,'2027-02-10 12:00-05',$1),
    (-201007,'EFECTIVIZACION','bcp','PAGADO',999,'2027-02-10 12:00-05',$1),
    (-201008,'EFECTIVIZACION','safetypay','PENDIENTE',999,'2027-02-10 12:00-05',$1),
    (-201009,'EFECTIVIZACION','safetypay','PAGADO',999,'2027-03-01 05:00+00',$1)`,[ctx.actor]);
  check('fuente_excluye_pos_otro_banco_pendiente_otro_mes',(await evaluate()).acumulado,800);
  await c.query(`INSERT INTO tb_operacion_proceso(id,id_operacion_padre,tipo_servicio,ruta_destino,nombre_estado,monto_deposito_cliente,fecha_pagado,id_usuario)
    OVERRIDING SYSTEM VALUE VALUES(-201010,-201003,'EFECTIVIZACION','safetypay','PAGADO',850,'2027-02-10 13:00-05',$1)`,[ctx.actor]);
  check('familia_padre_hijo_sin_duplicar',(await evaluate()).acumulado,850);
  check('familia_una_operacion',(await evaluate()).operaciones,1);
  await c.query('INSERT INTO tb_operacion_proceso_eliminada(id_operacion_proceso,id_usuario) VALUES(-201010,$1)',[ctx.actor]);
  check('operacion_eliminada_no_aporta',(await evaluate()).acumulado,800);
  await c.query('DELETE FROM tb_operacion_proceso_eliminada WHERE id_operacion_proceso=-201010');
  await c.query('UPDATE tb_operacion_proceso SET id_usuario_gestor=$1 WHERE id=-201010',[user]);
  check('gestor_prevalece_sobre_registrador',(await evaluate()).acumulado,850);
  await c.query("UPDATE tb_compensacion_asignacion SET fecha_inicio='2027-02-11' WHERE id=-201005");
  check('gestor_sin_asignacion_en_fecha_no_aporta',(await evaluate()).acumulado,0);
  await c.query("UPDATE tb_compensacion_asignacion SET fecha_inicio='2027-02-01' WHERE id=-201005");
  await c.query("UPDATE tb_compensacion_asignacion SET modalidad='REMOTO' WHERE id=-201005");
  check('virtual_no_participa_bolsa',(await auto()).poblacion.length,1);
  await c.query("UPDATE tb_compensacion_asignacion SET modalidad='PRESENCIAL' WHERE id=-201005");
  await c.query("SET LOCAL TIME ZONE 'Pacific/Auckland'");
  check('fuente_mes_lima_independiente_timezone',(await evaluate()).acumulado,850);
  await c.query("SET LOCAL TIME ZONE 'America/Lima'");
  const inherited=(await c.query("SELECT f_private_compensacion_meta_evaluar(-92001,$1,'2027-03-01') AS v",[ctx.sede])).rows[0].v;
  check('meta_mes_sin_dato_hereda',inherited.meta_heredada,true);
  check('meta_heredada_tiene_origen',inherited.periodo_origen,'2027-02-01');
  await c.query('UPDATE tb_compensacion_meta_sede SET valor_meta=0 WHERE id=-201002');
  check('meta_cero_bloquea',(await auto()).bloqueos[0].codigo,'META_SEDE_PENDIENTE');
  for(const signature of ['f_private_compensacion_meta_evaluar(bigint,bigint,date)','f_private_compensacion_meta_area_calcular(bigint,bigint)']){
    check('helper_privado_'+signature,(await c.query("SELECT NOT has_function_privilege('authenticated',$1,'EXECUTE') AS v",['public.'+signature])).rows[0].v,true);
  }
});
