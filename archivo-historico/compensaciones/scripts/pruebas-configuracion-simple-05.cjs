// Todo se ejecuta dentro de los SAVEPOINT de B02/B03; no quedan datos de prueba.
const regression = require('./pruebas-b03.cjs');
module.exports = async client => {
  const own = [];
  await regression(client, async (c,ctx,_check,simulate,{requester}) => {
    const check = (name,actual,expected) => {
      if (JSON.stringify(actual)!==JSON.stringify(expected)) throw Error(`${name}: ${JSON.stringify(actual)} != ${JSON.stringify(expected)}`);
      own.push({name,actual,expected});
    };
    await c.query("UPDATE tb_compensacion_periodo SET estado_periodo='ABIERTO',fecha_aprobacion=NULL,fecha_cierre=NULL WHERE id=-92005");
    await c.query("UPDATE tb_asistencia_solicitud SET estado_solicitud='RECHAZADA' WHERE id=-92012");
    await c.query(`INSERT INTO tb_compensacion_jornada(id,codigo,nombre,modalidad,hora_entrada,hora_salida,minutos_tolerancia,minutos_descanso,dias_semana,id_estado,id_usuario)
      OVERRIDING SYSTEM VALUE VALUES(-199001,'TEST_SIMPLE_05','Horario ficticio','TIEMPO_COMPLETO','09:00','18:00',5,60,ARRAY[1,2,3,4,5,6]::smallint[],$1,$2)`,[ctx.estado,ctx.actor]);
    await c.query('UPDATE tb_compensacion_asignacion SET id_jornada=-199001 WHERE id IN(-92004,-92010)');
    // Primera captura antes de cambiar el catálogo.
    await c.query("UPDATE tb_asistencia_jornada SET fuente='HUELLERO',horario_snapshot=NULL WHERE id_colaborador=-92003 AND fecha IN('2027-02-02','2027-02-03')");
    await c.query("UPDATE tb_asistencia_carga SET fecha_desde='2027-02-02',fecha_hasta='2027-02-02' WHERE id=-92007");
    await c.query(`INSERT INTO tb_asistencia_marcacion(id,id_carga,id_colaborador,numero_fila,fecha_hora_marcacion,tipo_marcacion,huella_marcacion,estado_validacion,id_usuario)
      OVERRIDING SYSTEM VALUE VALUES(-199002,-92007,-92003,1,'2027-02-02 09:09-05','ENTRADA','TEST_SIMPLE_05_E','VALIDA',$1),
      (-199003,-92007,-92003,2,'2027-02-02 18:00-05','SALIDA','TEST_SIMPLE_05_S','VALIDA',$1)`,[ctx.actor]);
    await c.query('SELECT f_private_asistencia_consolidar_carga(-92007,$1::bigint)',[ctx.actor]);
    const day = async date => (await c.query("SELECT *,to_char(entrada_programada AT TIME ZONE 'America/Lima','HH24:MI') AS entrada FROM tb_asistencia_jornada WHERE id_colaborador=-92003 AND fecha=$1::date",[date])).rows[0];
    check('captura_tolerancia_original',(await day('2027-02-02')).horario_snapshot.minutos_tolerancia,5);
    await c.query("SELECT f_patch_tb_compensacion_jornada(p_id:=-199001,p_hora_entrada:='10:00'::time,p_minutos_tolerancia:=15,p_minutos_descanso:=30)");
    const effective = async expr => (await c.query(`SELECT to_jsonb(f_private_compensacion_jornada_fecha(-199001,${expr})) AS v`)).rows[0].v;
    check('horario_hoy_no_cambia',(await effective("(statement_timestamp() AT TIME ZONE 'America/Lima')::date")).hora_entrada,'09:00:00');
    check('horario_manana_aplica',(await effective("(statement_timestamp() AT TIME ZONE 'America/Lima')::date+1")).hora_entrada,'10:00:00');
    check('dos_capturas_automaticas',Number((await c.query('SELECT count(*) AS n FROM tb_compensacion_jornada_vigencia WHERE id_jornada=-199001')).rows[0].n),2);
    await c.query('SELECT f_patch_tb_compensacion_jornada(p_id:=-199001,p_minutos_tolerancia:=15)');
    check('sin_cambio_no_duplica_vigencia',Number((await c.query('SELECT count(*) AS n FROM tb_compensacion_jornada_vigencia WHERE id_jornada=-199001')).rows[0].n),2);
    await c.query('SELECT f_private_asistencia_consolidar_carga(-92007,$1::bigint)',[ctx.actor]);
    const old = await day('2027-02-02');
    check('reimportacion_preserva_entrada',old.entrada,'09:00');
    check('reimportacion_preserva_tolerancia',old.horario_snapshot.minutos_tolerancia,5);
    check('reimportacion_preserva_descanso',old.horario_snapshot.minutos_descanso,60);
    check('reimportacion_preserva_tardanza',old.minutos_tardanza,9);
    // Sin jornada previa: usa los parámetros efectivos nuevos.
    await c.query("DELETE FROM tb_asistencia_jornada WHERE id_colaborador=-92003 AND fecha='2027-02-03'");
    await c.query("UPDATE tb_asistencia_carga SET fecha_desde='2027-02-03',fecha_hasta='2027-02-03' WHERE id=-92007");
    await c.query(`INSERT INTO tb_asistencia_marcacion(id,id_carga,id_colaborador,numero_fila,fecha_hora_marcacion,tipo_marcacion,huella_marcacion,estado_validacion,id_usuario)
      OVERRIDING SYSTEM VALUE VALUES(-199004,-92007,-92003,3,'2027-02-03 10:09-05','ENTRADA','TEST_SIMPLE_05_E2','VALIDA',$1),
      (-199005,-92007,-92003,4,'2027-02-03 18:00-05','SALIDA','TEST_SIMPLE_05_S2','VALIDA',$1)`,[ctx.actor]);
    await c.query('SELECT f_private_asistencia_consolidar_carga(-92007,$1::bigint)',[ctx.actor]);
    const next = await day('2027-02-03');
    check('nueva_jornada_entrada',next.entrada,'10:00');
    check('nueva_jornada_tolerancia',next.horario_snapshot.minutos_tolerancia,15);
    check('nueva_jornada_sin_tardanza',next.minutos_tardanza,0);
    check('nueva_jornada_descanso',next.horario_snapshot.minutos_descanso,30);
    await c.query(`INSERT INTO tb_asistencia_solicitud(id,id_jornada,id_colaborador,valores_actuales,valores_solicitados,motivo,id_usuario_solicita)
      OVERRIDING SYSTEM VALUE VALUES(-199006,$1,-92003,$2::jsonb,'{"entrada_real":"2027-02-02T09:12:00-05:00","salida_real":"2027-02-02T18:00:00-05:00"}','Prueba horario registrado',$3)`,[old.id,JSON.stringify({version:old.version}),requester]);
    await c.query("SELECT f_post_tb_asistencia_solicitud_resolver(-199006,'APROBADA','Prueba controlada')");
    check('correccion_usa_tolerancia_registrada',(await day('2027-02-02')).minutos_tardanza,12);
    check('correccion_preserva_descanso',(await day('2027-02-02')).horario_snapshot.minutos_descanso,60);
    await c.query('UPDATE tb_asistencia_jornada SET minutos_extra=0 WHERE id_colaborador=-92003');
    await c.query("UPDATE tb_asistencia_jornada SET minutos_extra=60 WHERE id_colaborador=-92003 AND fecha='2027-02-02'");
    check('extra_preserva_horas_ordinarias_registradas',Number((await simulate()).total_bonos),7.81);
    await c.query('UPDATE tb_asistencia_jornada SET minutos_extra=0 WHERE id_colaborador=-92003');
    await c.query("UPDATE tb_asistencia_jornada SET minutos_extra=60 WHERE id_colaborador=-92003 AND fecha='2027-02-03'");
    check('extra_nuevo_usa_refrigerio_nuevo',Number((await simulate()).total_bonos),8.33);
    await c.query('UPDATE tb_asistencia_jornada SET minutos_extra=0 WHERE id_colaborador=-92003');
    const panel = (await c.query("SELECT f_get_tb_asistencia_panel('2027-02-02','2027-02-03',-92003) AS v")).rows[0].v;
    check('panel_muestra_horarios_mixtos',panel.cabecera.horarios_mixtos,true);
    check('panel_dos_horarios_mismo_catalogo',panel.cabecera.horarios.length,2);
    // Un registro anterior sin captura conserva sus horas programadas conocidas.
    await c.query("UPDATE tb_asistencia_jornada SET entrada_programada='2027-02-04 08:00-05',salida_programada='2027-02-04 12:00-05',horario_snapshot=NULL WHERE id_colaborador=-92003 AND fecha='2027-02-04'");
    check('legacy_preserva_hora_conocida',(await c.query("SELECT to_jsonb(f_private_compensacion_horario_asignacion(-92004,'2027-02-04')) AS v")).rows[0].v.hora_entrada,'08:00:00');
    // Vigencia ficticia intermedia independiente del cambio de cargo del día 15.
    await c.query(`INSERT INTO tb_compensacion_jornada_vigencia(id_jornada,fecha_desde,horario_snapshot,id_usuario)
      SELECT -199001,'2027-02-20',to_jsonb(j)||'{"hora_entrada":"11:00:00"}'::jsonb,$1 FROM tb_compensacion_jornada j WHERE id=-199001`,[ctx.actor]);
    const result = await simulate();
    check('motor_separa_cambio_horario',result.tramos.length,3);
    check('motor_preserva_sueldo_cambio_horas',result.total_sueldo,1500);
    check('historial_captura_horario',Number((await c.query('SELECT count(*) AS n FROM tb_asistencia_jornada_his WHERE id_colaborador=-92003 AND horario_snapshot IS NOT NULL')).rows[0].n)>0,true);
    check('tabla_vigencias_privada',(await c.query("SELECT NOT has_table_privilege('authenticated','public.tb_compensacion_jornada_vigencia','SELECT,INSERT,UPDATE,DELETE') AS v")).rows[0].v,true);
    check('helper_horario_privado',(await c.query("SELECT NOT has_function_privilege('authenticated','public.f_private_compensacion_horario_asignacion(bigint,date)','EXECUTE') AS v")).rows[0].v,true);
  });
  return own;
};
