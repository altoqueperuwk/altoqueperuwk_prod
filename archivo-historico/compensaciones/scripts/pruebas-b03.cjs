const baseTests = require('./pruebas-b02.cjs');
module.exports = async function test(client, extension) {
  const extraChecks=[];
  const check=(name,actual,expected)=>{if(JSON.stringify(actual)!==JSON.stringify(expected))throw new Error(`Caso fallido ${name}: ${JSON.stringify(actual)} != ${JSON.stringify(expected)}`);extraChecks.push({name,actual,expected});};
  const extra=async(end,start,real,state='COMPLETO')=>(await client.query('SELECT f_private_asistencia_minutos_extra($1::timestamptz,$2::timestamptz,$3::timestamptz,$4::varchar) AS v',[end,start,real,state])).rows[0].v;
  const dateTime=(time)=>`2027-02-01 ${time}-05`;
  check('extra_puntual',await extra(dateTime('18:00'),dateTime('09:00'),dateTime('18:00')),0);
  check('entrada_anticipada_no_extra',await extra(dateTime('18:00'),dateTime('08:00'),dateTime('18:00')),0);
  check('extra_una_hora',await extra(dateTime('18:00'),dateTime('09:00'),dateTime('19:00')),60);
  check('extra_sin_entrada',await extra(dateTime('18:00'),null,dateTime('19:00')),0);
  check('extra_incompleta',await extra(dateTime('18:00'),dateTime('09:00'),dateTime('19:00'),'FALTA_SALIDA'),0);
  check('entrada_posterior_al_horario',await extra(dateTime('18:00'),dateTime('20:00'),dateTime('21:00')),60);
  check('extra_salida_invertida',await extra(dateTime('18:00'),dateTime('20:00'),dateTime('19:00')),0);
  check('extra_nocturna',await extra('2027-02-02 06:00-05','2027-02-01 22:00-05','2027-02-02 07:30-05'),90);
  const cfg={fuente_asistencia:'MINUTOS_EXTRA',metodo_extra:'RECARGO_TRAMOS'};
  const price=async(minutes,config=cfg)=>(await client.query('SELECT f_private_compensacion_importe_extra($1::integer,0.1::numeric,$2::jsonb) AS v',[minutes,JSON.stringify(config)])).rows[0].v;
  check('valor_extra_0',Number(await price(0)),0);
  check('valor_extra_60',Number(await price(60)),7.5);
  check('valor_extra_120',Number(await price(120)),15);
  check('valor_extra_180',Number(await price(180)),23.1);
  check('recargos_configurables',Number(await price(180,{...cfg,recargo_primero:50,recargo_siguiente:100})),30);
  const bad=async(name,sql,params,expectedMessage)=>{await client.query('SAVEPOINT invalid_input');let rejected=false;try{await client.query(sql,params);}catch(error){rejected=expectedMessage ? expectedMessage.test(error.message) : true;}finally{await client.query('ROLLBACK TO SAVEPOINT invalid_input');}check(name,rejected,true);};
  await bad('feriado_inexistente_rechazado','SELECT f_private_compensacion_fechas_no_laborables($1::jsonb)',[JSON.stringify({fechas_no_laborables:['2027-02-30']})]);
  await bad('feriados_objeto_rechazado','SELECT f_private_compensacion_fechas_no_laborables($1::jsonb)',[JSON.stringify({fechas_no_laborables:{}})]);
  await bad('recargo_texto_rechazado','SELECT f_private_compensacion_importe_extra(60,0.1,$1::jsonb)',[JSON.stringify({...cfg,recargo_primero:'25'})]);
  check('feriado_desduplicado',(await client.query("SELECT f_private_compensacion_fechas_no_laborables('{\"fechas_no_laborables\":[\"2027-02-01\",\"2027-02-01\"]}')::text AS v")).rows[0].v,'{2027-02-01}');
  check('calendario_excluye_feriado',(await client.query("SELECT f_private_compensacion_dias_programados('2027-02-01','2027-02-28',ARRAY[1,2,3,4,5,6]::smallint[],ARRAY['2027-02-01'::date]) AS v")).rows[0].v,23);
  const baseline=await baseTests(client,async(c,ctx,sharedCheck,simulate)=>{
    await c.query('UPDATE tb_compensacion_asignacion SET id_cargo=$1,id_jornada=$2,fecha_inicio=\'2027-02-01\',fecha_fin=\'2027-02-28\' WHERE id=-92004',[ctx.cargo,ctx.jornada]);
    await c.query('DELETE FROM tb_asistencia_jornada WHERE id_colaborador=-92003');
    await c.query('UPDATE tb_compensacion_regla SET configuracion=$1::jsonb WHERE id=-92006',[JSON.stringify({metodo_prorrateo:'DIAS_LABORABLES'})]);
    await c.query(`INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,fecha,entrada_programada,salida_programada,entrada_real,salida_real,estado_dia,fuente,id_usuario) OVERRIDING SYSTEM VALUE
      SELECT -92200-row_number() OVER(ORDER BY d),-92003,-92004,d::date,(d::date+TIME '09:00') AT TIME ZONE 'America/Lima',(d::date+TIME '18:00') AT TIME ZONE 'America/Lima',
      (d::date+TIME '09:00') AT TIME ZONE 'America/Lima',(d::date+TIME '18:00') AT TIME ZONE 'America/Lima','COMPLETO','MANUAL',$1
      FROM generate_series('2027-02-01'::timestamp,'2027-02-28'::timestamp,INTERVAL '1 day') d WHERE EXTRACT(isodow FROM d)<7`,[ctx.actor]);
    // Reutiliza concepto BONO ya existente; no inserta un concepto permanente para la prueba.
    const bonus=(await c.query("SELECT id FROM tb_compensacion_concepto WHERE codigo='BONO_INNOVACION' LIMIT 1")).rows[0];
    if(!bonus)throw new Error('Falta concepto de bono para prueba');
    await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,monto,configuracion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-92009,-92002,$1,'POR_MINUTO',0,$2::jsonb,$3,$4)`,[bonus.id,JSON.stringify(cfg),ctx.estado,ctx.actor]);
    await c.query("UPDATE tb_asistencia_jornada SET minutos_extra=180,salida_real=salida_programada+INTERVAL '3 hours' WHERE id_colaborador=-92003 AND fecha='2027-02-01'");
    check('motor_extra_180',Number((await simulate()).total_bonos),24.06);
    await c.query("UPDATE tb_asistencia_jornada SET minutos_extra=0,salida_real=salida_programada WHERE id_colaborador=-92003");
    await c.query('SAVEPOINT importacion_b03');
    await c.query("UPDATE tb_asistencia_carga SET fecha_desde='2027-02-03',fecha_hasta='2027-02-03' WHERE id=-92007");
    await c.query("UPDATE tb_asistencia_jornada SET fuente='HUELLERO' WHERE id_colaborador=-92003 AND fecha='2027-02-03'");
    await c.query(`INSERT INTO tb_asistencia_marcacion(id,id_carga,id_colaborador,numero_fila,fecha_hora_marcacion,tipo_marcacion,huella_marcacion,estado_validacion,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-92015,-92007,-92003,1,'2027-02-03T09:00:00-05:00','ENTRADA','TEST_B03_ENTRADA','VALIDA',$1),
      (-92016,-92007,-92003,2,'2027-02-03T21:00:00-05:00','SALIDA','TEST_B03_SALIDA','VALIDA',$1)`,[ctx.actor]);
    await c.query('SELECT f_private_asistencia_consolidar_carga(-92007,$1::bigint)',[ctx.actor]);
    check('huellero_calcula_extra_180',(await c.query("SELECT minutos_extra FROM tb_asistencia_jornada WHERE id_colaborador=-92003 AND fecha='2027-02-03'")).rows[0].minutos_extra,180);
    await c.query('ROLLBACK TO SAVEPOINT importacion_b03');
    await c.query('UPDATE tb_compensacion_regla SET configuracion=$1::jsonb WHERE id=-92006',[JSON.stringify({metodo_prorrateo:'DIAS_LABORABLES',fechas_no_laborables:['2027-02-01']})]);
    await c.query("DELETE FROM tb_asistencia_jornada WHERE id_colaborador=-92003 AND fecha='2027-02-01'");
    check('feriado_sin_marcacion_no_bloquea',(await simulate()).puede_calcular,true);
    check('feriado_preserva_sueldo_mes',(await simulate()).total_sueldo,1200);
    await c.query("UPDATE tb_asistencia_carga SET fecha_desde='2027-02-01',fecha_hasta='2027-02-01' WHERE id=-92007");
    await c.query('SELECT f_private_asistencia_consolidar_carga(-92007,$1::bigint)',[ctx.actor]);
    check('huellero_feriado_descanso',(await c.query("SELECT estado_dia FROM tb_asistencia_jornada WHERE id_colaborador=-92003 AND fecha='2027-02-01'")).rows[0].estado_dia,'DESCANSO');
    await c.query("UPDATE tb_asistencia_jornada SET estado_dia='COMPLETO' WHERE id_colaborador=-92003 AND fecha='2027-02-01'");
    check('trabajo_feriado_requiere_revision',(await simulate()).bloqueos.some(b=>b.codigo==='TRABAJO_NO_LABORABLE_PENDIENTE'),true);
    await c.query('UPDATE tb_compensacion_regla SET configuracion=$1::jsonb WHERE id=-92006',[JSON.stringify({metodo_prorrateo:'DIAS_LABORABLES',calendario_anio:2026})]);
    check('calendario_otro_anio_bloquea',(await simulate()).bloqueos.some(b=>b.codigo==='CALENDARIO_ANIO_PENDIENTE'),true);
    await c.query('UPDATE tb_compensacion_regla SET configuracion=$1::jsonb,id_cargo=$2 WHERE id=-92006',[JSON.stringify({metodo_prorrateo:'DIAS_LABORABLES'}),ctx.cargo]);
    // Dos cargos, dos sueldos, cada uno medio mes: 600 + 900 = 1500.
    const boss=(await c.query("SELECT id FROM tb_compensacion_cargo WHERE codigo='JEFE_TIENDA'")).rows[0].id;
    await c.query("UPDATE tb_compensacion_asignacion SET fecha_fin='2027-02-14' WHERE id=-92004");
    await c.query(`INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-92010,-92003,$1,$2,$3,-92001,'2027-02-15','2027-02-28',$4,$5)`,[boss,ctx.sede,ctx.jornada,ctx.estado,ctx.actor]);
    await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,id_cargo,tipo_calculo,monto,configuracion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-92011,-92002,$1,$2,'FIJO',1800,'{"metodo_prorrateo":"DIAS_LABORABLES"}',$3,$4)`,[ctx.sueldo,boss,ctx.estado,ctx.actor]);
    await c.query("UPDATE tb_asistencia_jornada SET id_asignacion=-92010 WHERE id_colaborador=-92003 AND fecha>='2027-02-15'");
    check('cambio_cargo_tramos',(await simulate()).total_sueldo,1500);
    check('cambio_cargo_dos_tramos',(await simulate()).tramos.length,2);
    await c.query('SAVEPOINT vigencias_b03');
    await c.query('UPDATE tb_compensacion_asignacion SET id_jornada=$1 WHERE id=-92010',[ctx.part_am]);
    await c.query("UPDATE tb_asistencia_jornada SET minutos_extra=60 WHERE id_colaborador=-92003 AND fecha='2027-02-16'");
    check('extra_part_time_respeta_refrigerio',Number((await simulate()).total_bonos),31.25);
    await c.query('ROLLBACK TO SAVEPOINT vigencias_b03');
    await c.query('SAVEPOINT versiones_b03');
    await c.query('UPDATE tb_asistencia_jornada SET id_asignacion=-92004 WHERE id_colaborador=-92003');
    await c.query('DELETE FROM tb_compensacion_asignacion WHERE id=-92010');
    await c.query("UPDATE tb_compensacion_asignacion SET fecha_fin='2027-02-28' WHERE id=-92004");
    await c.query("UPDATE tb_compensacion_plan_version SET fecha_fin='2027-02-14' WHERE id=-92002");
    await c.query(`INSERT INTO tb_compensacion_plan_version(id,id_plan,numero_version,fecha_inicio,fecha_fin,estado_version,fecha_publicacion,id_usuario_publica,id_usuario)
      OVERRIDING SYSTEM VALUE VALUES(-92013,-92001,2,'2027-02-15','2027-02-28','PUBLICADA',now(),$1,$1)`,[ctx.actor]);
    await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,id_cargo,tipo_calculo,monto,configuracion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-92014,-92013,$1,$2,'FIJO',1800,'{"metodo_prorrateo":"DIAS_LABORABLES"}',$3,$4)`,[ctx.sueldo,ctx.cargo,ctx.estado,ctx.actor]);
    check('cambio_version_medio_mes',(await simulate()).total_sueldo,1500);
    check('cambio_version_dos_tramos',(await simulate()).tramos.length,2);
    await c.query('ROLLBACK TO SAVEPOINT versiones_b03');
    // Contexto autenticado existente: sin modificar tb_usuario ni credenciales.
    const admin=(await c.query("SELECT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL AND (u.id_rol=1 OR u.flag_super_admin) ORDER BY u.id LIMIT 1")).rows[0];
    if(!admin)throw new Error('Sin administrador autenticable para pruebas RPC');
    await c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[admin.auth_user_id]);
    await c.query("UPDATE tb_compensacion_plan_version SET estado_version='BORRADOR' WHERE id=-92002");
    await bad('rpc_config_rechaza_feriado_invalido',`SELECT f_post_tb_compensacion_regla(p_id_plan_version := -92002,p_id_concepto := $1,p_tipo_calculo := 'FIJO',p_monto := 1200,p_configuracion := $2::jsonb)`,[ctx.sueldo,JSON.stringify({fechas_no_laborables:['2027-02-30']})],/Fecha no laborable inexistente/);
    // Antes de probar creación válida, el plan ficticio vuelve a borrador para editarlo.
    await c.query("UPDATE tb_compensacion_plan_version SET estado_version='BORRADOR' WHERE id=-92002");
    await bad('rpc_patch_rechaza_calendario_invalido',`SELECT f_patch_tb_compensacion_regla(p_id := -92006,p_configuracion := $1::jsonb)`,[JSON.stringify({fechas_no_laborables:['2027-02-30']})],/Fecha no laborable inexistente/);
    await c.query("UPDATE tb_compensacion_plan_version SET estado_version='PUBLICADA' WHERE id=-92002");
    const requester=(await c.query('SELECT id FROM tb_usuario WHERE id<>$1 ORDER BY id LIMIT 1',[admin.id])).rows[0].id;
    const day=(await c.query("SELECT * FROM tb_asistencia_jornada WHERE id_colaborador=-92003 AND fecha='2027-02-02'")).rows[0];
    await c.query(`INSERT INTO tb_asistencia_solicitud(id,id_jornada,id_colaborador,valores_actuales,valores_solicitados,motivo,id_usuario_solicita) OVERRIDING SYSTEM VALUE
      VALUES(-92012,$1,-92003,$2::jsonb,'{"salida_real":"2027-02-02T21:00:00-05:00"}','Prueba ficticia de extra',$3)`,[day.id,JSON.stringify({version:day.version}),requester]);
    await c.query("SELECT f_post_tb_asistencia_solicitud_resolver(-92012,'APROBADA','Prueba controlada')");
    check('rpc_correccion_recalcula_extra',(await c.query('SELECT minutos_extra FROM tb_asistencia_jornada WHERE id=$1',[day.id])).rows[0].minutos_extra,180);
    await c.query("UPDATE tb_asistencia_solicitud SET estado_solicitud='PENDIENTE' WHERE id=-92012");
    await c.query("UPDATE tb_compensacion_periodo SET estado_periodo='CERRADO',fecha_aprobacion=now(),fecha_cierre=now() WHERE id=-92005");
    await bad('rpc_correccion_protege_periodo_cerrado',"SELECT f_post_tb_asistencia_solicitud_resolver(-92012,'APROBADA','Prueba controlada')",[],/periodo cerrado/);
    // Claims solamente locales y restaurados junto con los fixtures al SAVEPOINT.
    if (extension) await extension(c,ctx,check,simulate,{admin,requester,day});
  });
  return [...baseline,...extraChecks];
};
