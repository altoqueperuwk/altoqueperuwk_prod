// Desarrollo exclusivamente. DDL transaccional y fixtures siempre revertidos.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { connection, root } = require('./db-development.cjs');
const c = connection(process.env.ASISTENCIA_TEST_PG);
const targets = [
  ['25.compensaciones_asistencia_importacion_funciones.sql',['f_private_asistencia_minutos_tardanza','f_private_compensacion_puntualidad_mes','f_get_tb_asistencia_panel']],
  ['40.compensaciones_puntualidad_automatica.sql',['f_get_compensacion_puntualidad']],
  ['27.compensaciones_evidencias_funciones.sql',['f_private_compensacion_evento_validar_alcance','f_post_tb_compensacion_evento']],
  ['30.compensaciones_preliquidacion_funciones.sql',['f_private_compensacion_liquidacion_simular']],
];
(async () => {
  await c.connect();
  try {
    console.log('Destino de desarrollo confirmado por db-development.cjs');
    await c.query('BEGIN');
    for (const [file, names] of targets) {
      const source = fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');
      for (const name of names) {
        const match = source.match(new RegExp(`CREATE OR REPLACE FUNCTION public\\.${name}\\([\\s\\S]*?\\n\\$\\$;`));
        if (!match) throw Error(`No se encuentra ${name}`);
        await c.query(match[0]);
      }
    }
    await c.query('REVOKE ALL ON FUNCTION public.f_private_compensacion_puntualidad_mes(date,bigint) FROM PUBLIC,anon,authenticated');
    await c.query('REVOKE ALL ON FUNCTION public.f_get_compensacion_puntualidad(date) FROM PUBLIC,anon');
    await c.query('GRANT EXECUTE ON FUNCTION public.f_get_compensacion_puntualidad(date) TO authenticated');
    // Aislamiento: no toca asistencias reales fuera del SAVEPOINT.
    await c.query('SAVEPOINT fixture');
    const actor = (await c.query("SELECT auth_user_id FROM tb_usuario WHERE (id_rol=1 OR flag_super_admin) AND auth_user_id IS NOT NULL ORDER BY id LIMIT 1")).rows[0];
    if (!actor) throw Error('Falta administrador de pruebas');
    await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[actor.auth_user_id,JSON.stringify({sub:actor.auth_user_id,role:'authenticated'})]);
    const fixture=(await c.query(`SELECT j.*,to_char(j.fecha,'YYYY-MM-01') mes FROM tb_asistencia_jornada j JOIN tb_compensacion_asignacion a ON a.id=j.id_asignacion
      WHERE j.entrada_programada IS NOT NULL AND j.entrada_real IS NOT NULL
        AND (f_private_compensacion_puntualidad_mes(j.fecha,j.id_colaborador)->>'bono_referencia')::numeric>0
        AND (f_private_compensacion_puntualidad_mes(j.fecha,j.id_colaborador)->>'incidencias')::int=0
      ORDER BY j.fecha DESC LIMIT 1`)).rows[0];
    if (!fixture) throw Error('No hay jornada para fixture reversible');
    await c.query('DELETE FROM tb_asistencia_jornada WHERE id_colaborador=$1 AND date_trunc(\'month\',fecha)::date=$2::date AND id<>$3',[fixture.id_colaborador,fixture.mes,fixture.id]);
    let assertions=0;
    let period=(await c.query('SELECT id FROM tb_compensacion_periodo WHERE periodo=$1',[fixture.mes])).rows[0];
    if(!period) period=(await c.query("SELECT f_post_tb_compensacion_periodo_abrir($1::date,'QA rollback puntualidad') v",[fixture.mes])).rows[0].v;
    for (const [delay,expected] of [[0,0],[4,0],[5,0],[6,6],[8,8]]) {
      for (const configured of [0,5,10]) {
        const v=(await c.query("SELECT f_private_asistencia_minutos_tardanza('2026-10-01 09:00-05','2026-10-01 09:00-05'::timestamptz+make_interval(mins=>$1),$2) n",[delay,configured])).rows[0].n;
        assert.equal(v,expected); assertions++;
      }
      await c.query("UPDATE tb_asistencia_jornada SET estado_dia='COMPLETO',entrada_real=entrada_programada+make_interval(mins=>$1),salida_real=salida_programada,ingreso_justificado=false WHERE id=$2",[delay,fixture.id]);
      const result=(await c.query('SELECT f_private_compensacion_puntualidad_mes($1,$2) v',[fixture.mes,fixture.id_colaborador])).rows[0].v;
      assert.equal(result.tardanzas,delay>5 ? 1 : 0); assertions++;
      assert.equal(result.minutos_tarde,expected); assertions++;
      if(delay>5) { assert.equal(result.estado,'PERDIDO'); assert.equal(result.importe,0); assertions+=2; }
      else { assert.equal(result.estado,'CONSERVA'); assert.ok(result.importe>0); assertions+=2; }
      const simulation=(await c.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v',[period.id,fixture.id_colaborador])).rows[0].v;
      const bonuses=simulation.detalles.filter(line=>line.concepto_codigo==='BONO_PUNTUALIDAD');
      assert.equal(bonuses.length,delay>5 ? 0 : 1); assertions++;
      if(delay<=5) { assert.equal(Number(bonuses[0].importe),Number(result.importe)); assertions++; }
      const lateLines=simulation.detalles.filter(line=>line.datos_origen?.fuente_asistencia==='MINUTOS_TARDANZA');
      assert.equal(Number(result.descuento_tardanzas),lateLines.reduce((sum,line)=>sum+Number(line.importe),0)); assertions++;
      const again=(await c.query('SELECT f_private_compensacion_puntualidad_mes($1,$2) v',[fixture.mes,fixture.id_colaborador])).rows[0].v;
      assert.deepEqual(again,result); assertions++;
    }
    await c.query("UPDATE tb_asistencia_jornada SET entrada_real=entrada_programada WHERE id=$1",[fixture.id]);
    const corrected=(await c.query('SELECT f_private_compensacion_puntualidad_mes($1,$2) v',[fixture.mes,fixture.id_colaborador])).rows[0].v;
    assert.equal(corrected.estado,'CONSERVA'); assert.ok(corrected.importe>0); assertions+=2;
    for (const minutes of [0,1,5,14]) {
      await c.query("UPDATE tb_asistencia_jornada SET salida_real=salida_programada-make_interval(mins=>$1) WHERE id=$2",[minutes,fixture.id]);
      const summary=(await c.query('SELECT f_private_compensacion_puntualidad_mes($1,$2) v',[fixture.mes,fixture.id_colaborador])).rows[0].v;
      const simulation=(await c.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v',[period.id,fixture.id_colaborador])).rows[0].v;
      assert.equal(summary.minutos_salida_anticipada,minutes); assertions++;
      assert.equal(summary.salidas_anticipadas,minutes>0?1:0); assertions++;
      assert.equal(summary.estado,'CONSERVA'); assertions++; // La salida no se convierte en tardanza ni retira el bono.
      const earlyLines=simulation.detalles.filter(line=>line.datos_origen?.fuente_asistencia==='MINUTOS_SALIDA_ANTICIPADA');
      assert.equal(Number(summary.descuento_salidas_anticipadas),earlyLines.reduce((sum,line)=>sum+Number(line.importe),0)); assertions++;
      assert.equal(new Set(simulation.detalles.map(line=>line.clave_origen)).size,simulation.detalles.length); assertions++;
    }
    await c.query("UPDATE tb_asistencia_jornada SET entrada_real=entrada_programada+interval '6 minutes',salida_real=salida_programada-interval '1 minute' WHERE id=$1",[fixture.id]);
    const both=(await c.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v',[period.id,fixture.id_colaborador])).rows[0].v;
    assert.ok(both.detalles.some(line=>line.datos_origen?.fuente_asistencia==='MINUTOS_TARDANZA')); assertions++;
    assert.ok(both.detalles.some(line=>line.datos_origen?.fuente_asistencia==='MINUTOS_SALIDA_ANTICIPADA')); assertions++;
    await c.query('SAVEPOINT dos_dias');
    await c.query("UPDATE tb_asistencia_jornada SET salida_real=salida_programada WHERE id=$1",[fixture.id]);
    const second=(await c.query(`INSERT INTO tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,entrada_programada,salida_programada,
      entrada_real,salida_real,estado_dia,fuente,horario_snapshot)
      SELECT j.id_colaborador,j.id_asignacion,d::date,j.entrada_programada+(d::date-j.fecha)*interval '1 day',
        j.salida_programada+(d::date-j.fecha)*interval '1 day',
        j.entrada_programada+(d::date-j.fecha)*interval '1 day'+interval '8 minutes',
        j.salida_programada+(d::date-j.fecha)*interval '1 day','COMPLETO','MANUAL',j.horario_snapshot
      FROM tb_asistencia_jornada j JOIN tb_compensacion_asignacion a ON a.id=j.id_asignacion
      CROSS JOIN generate_series($2::date,$2::date+interval '1 month - 1 day',interval '1 day') d
      CROSS JOIN LATERAL f_private_compensacion_jornada_fecha(a.id_jornada,d::date) h
      WHERE j.id=$1 AND d::date<>j.fecha AND d::date>=a.fecha_inicio AND (a.fecha_fin IS NULL OR d::date<=a.fecha_fin)
        AND extract(isodow FROM d)::smallint=ANY(h.dias_semana)
        AND NOT(d::date=ANY(f_private_compensacion_calendario_asignacion(a.id,d::date))) LIMIT 1 RETURNING id`,[fixture.id,fixture.mes])).rows[0];
    assert.ok(second); assertions++;
    const twoDays=(await c.query('SELECT f_private_compensacion_puntualidad_mes($1,$2) v',[fixture.mes,fixture.id_colaborador])).rows[0].v;
    assert.equal(twoDays.tardanzas,2); assert.equal(twoDays.minutos_tarde,14); assert.equal(twoDays.importe,0); assertions+=3;
    assert.equal(twoDays.minutos_salida_anticipada,0); assertions++;
    await c.query('ROLLBACK TO SAVEPOINT dos_dias');
    await c.query("UPDATE tb_asistencia_jornada SET entrada_real=NULL,salida_real=NULL,estado_dia='PENDIENTE' WHERE id=$1",[fixture.id]);
    const missing=(await c.query('SELECT f_private_compensacion_puntualidad_mes($1,$2) v',[fixture.mes,fixture.id_colaborador])).rows[0].v;
    assert.equal(missing.estado,'SIN_DATOS'); assert.equal(missing.importe,0); assertions+=2;
    await c.query('SET LOCAL ROLE authenticated');
    const list=(await c.query('SELECT f_get_compensacion_puntualidad($1) v',[fixture.mes])).rows[0].v;
    assert.ok(Array.isArray(list.items)); assertions++;
    assert.equal(new Set(list.items.map(item=>item.id_colaborador)).size,list.items.length); assertions++;
    await c.query('RESET ROLE');
    assert.equal((await c.query("SELECT has_function_privilege('anon','public.f_get_compensacion_puntualidad(date)','EXECUTE') allowed")).rows[0].allowed,false); assertions++;
    await c.query('SAVEPOINT manual');
    try {
      await c.query("SELECT f_post_tb_compensacion_evento((SELECT id FROM tb_compensacion_evento_tipo WHERE codigo='BONO_PUNTUALIDAD'),now(),$1)",[fixture.id_colaborador]);
      throw Error('El registro manual no fue bloqueado');
    } catch (e) { assert.match(e.message,/automaticamente desde Asistencia/); assertions++; await c.query('ROLLBACK TO SAVEPOINT manual'); }
    await c.query('ROLLBACK TO SAVEPOINT fixture');
    console.log(`${assertions} comprobaciones SQL correctas; fixtures revertidos.`);
    if (process.argv.includes('--deploy')) {
      await c.query("NOTIFY pgrst, 'reload schema'");
      await c.query('COMMIT'); console.log('Funciones desplegadas solo en desarrollo. Sin mutaciones de datos de asistencia ni pagos.');
    } else { await c.query('ROLLBACK'); console.log('DDL de prueba también revertido.'); }
  } catch (error) { await c.query('ROLLBACK'); throw error; }
  finally { await c.end(); }
})().catch(error => { console.error(error.message); process.exitCode=1; });
