const regression = require('./pruebas-b03.cjs');

module.exports = async function test(client) {
  return regression(client, async (c, ctx, check, simulate, actors) => {
    await c.query("UPDATE tb_compensacion_periodo SET estado_periodo='ABIERTO',fecha_aprobacion=NULL,fecha_cierre=NULL WHERE id=-92005");
    await c.query("UPDATE tb_asistencia_solicitud SET estado_solicitud='RECHAZADA' WHERE id=-92012");
    await c.query(`UPDATE tb_asistencia_jornada SET estado_dia='COMPLETO',minutos_extra=0,minutos_tardanza=0,
      entrada_real=(fecha+TIME '09:00') AT TIME ZONE 'America/Lima',
      salida_real=(fecha+TIME '18:00') AT TIME ZONE 'America/Lima' WHERE id_colaborador=-92003`);
    check('b04_baseline_sin_bloqueos',(await simulate()).puede_calcular,true);
    for (const state of ['FALTA_ENTRADA','FALTA_SALIDA','PENDIENTE']) {
      await c.query('SAVEPOINT marcacion_b04');
      await c.query(`UPDATE tb_asistencia_jornada SET estado_dia=$1::varchar,
        entrada_real=CASE WHEN $1::varchar='FALTA_ENTRADA' THEN NULL ELSE entrada_real END,
        salida_real=CASE WHEN $1::varchar='FALTA_SALIDA' THEN NULL ELSE salida_real END
        WHERE id=$2`,[state,actors.day.id]);
      let s=await simulate();
      check(`${state}_bloquea`,s.puede_calcular,false);
      const block=s.bloqueos.find(b=>b.codigo==='ASISTENCIA_MARCACION_INCOMPLETA');
      check(`${state}_identifica_jornada`,String(block?.id_jornada),String(actors.day.id));
      await c.query('SAVEPOINT calculo_bloqueado');
      let blocked=false;
      try { await c.query("SELECT f_post_tb_compensacion_liquidacion_calcular(-92005,-92003,'Prueba B04')"); }
      catch(e) { blocked=e.message.includes('ASISTENCIA_MARCACION_INCOMPLETA'); }
      await c.query('ROLLBACK TO SAVEPOINT calculo_bloqueado');
      check(`${state}_impide_persistir`,blocked,true);
      check(`${state}_sin_liquidacion`,(await c.query('SELECT count(*)::integer AS n FROM tb_compensacion_liquidacion WHERE id_periodo=-92005')).rows[0].n,0);
      const day=(await c.query('SELECT * FROM tb_asistencia_jornada WHERE id=$1',[actors.day.id])).rows[0];
      await c.query(`INSERT INTO tb_asistencia_solicitud(id,id_jornada,id_colaborador,valores_actuales,valores_solicitados,motivo,id_usuario_solicita) OVERRIDING SYSTEM VALUE
        VALUES(-92300,$1,-92003,$2::jsonb,$3::jsonb,'Regularizar marcacion ficticia B04',$4)`,
        [day.id,JSON.stringify({version:day.version}),JSON.stringify({entrada_real:'2027-02-02T09:00:00-05:00',salida_real:'2027-02-02T18:00:00-05:00',estado_dia:'COMPLETO'}),actors.requester]);
      await c.query("SELECT f_post_tb_asistencia_solicitud_resolver(-92300,'APROBADA','Regularizacion controlada B04')");
      s=await simulate();
      check(`${state}_resolucion_desbloquea`,s.puede_calcular,true);
      check(`${state}_resolucion_sueldo`,s.total_sueldo,1500);
      await c.query('ROLLBACK TO SAVEPOINT marcacion_b04');
    }
    for (const state of ['JUSTIFICADO','VACACIONES','LICENCIA']) {
      await c.query('SAVEPOINT justificacion_b04');
      await c.query('UPDATE tb_asistencia_jornada SET estado_dia=$1,entrada_real=NULL,salida_real=NULL WHERE id=$2',[state,actors.day.id]);
      const s=await simulate();
      check(`${state}_no_requiere_marcacion`,s.puede_calcular,true);
      check(`${state}_preserva_sueldo`,s.total_sueldo,1500);
      await c.query('ROLLBACK TO SAVEPOINT justificacion_b04');
    }
    await c.query('SAVEPOINT sueldo_diario_b04');
    await c.query(`UPDATE tb_compensacion_regla SET tipo_calculo='POR_DIA',monto=50,
      configuracion='{"metodo_prorrateo":"DIAS_CALENDARIO"}'::jsonb WHERE id=-92006`);
    await c.query("UPDATE tb_asistencia_jornada SET estado_dia='FALTA_SALIDA',salida_real=NULL WHERE id=$1",[actors.day.id]);
    check('sueldo_por_dia_bloquea_marcacion',(await simulate()).bloqueos.some(b=>b.codigo==='ASISTENCIA_MARCACION_INCOMPLETA'),true);
    await c.query('ROLLBACK TO SAVEPOINT sueldo_diario_b04');
    await c.query('SAVEPOINT virtual_b04');
    await c.query('UPDATE tb_compensacion_asignacion SET id_cargo=$1 WHERE id=-92004',[ctx.virtual]);
    await c.query('UPDATE tb_compensacion_regla SET id_cargo=$1 WHERE id=-92006',[ctx.virtual]);
    await c.query("UPDATE tb_asistencia_jornada SET estado_dia='PENDIENTE' WHERE id=$1",[actors.day.id]);
    check('virtual_sin_bloqueo_marcacion',(await simulate()).bloqueos.some(b=>b.codigo==='ASISTENCIA_MARCACION_INCOMPLETA'),false);
    await c.query('ROLLBACK TO SAVEPOINT virtual_b04');
    await c.query('SAVEPOINT calendario_b04');
    await c.query(`UPDATE tb_compensacion_regla SET configuracion=configuracion || '{"fechas_no_laborables":["2027-02-02"]}'::jsonb WHERE id=-92006`);
    await c.query("UPDATE tb_asistencia_jornada SET estado_dia='FALTA_ENTRADA' WHERE id=$1",[actors.day.id]);
    check('feriado_sin_bloqueo_marcacion',(await simulate()).bloqueos.some(b=>b.codigo==='ASISTENCIA_MARCACION_INCOMPLETA'),false);
    await c.query('ROLLBACK TO SAVEPOINT calendario_b04');
  });
};
