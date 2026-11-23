// Fixtures ficticios sobre tablas de Compensaciones, siempre ROLLBACK TO SAVEPOINT.
module.exports = async function test(client, extension) {
  const checks = [];
  const check = (name, actual, expected) => {
    if (JSON.stringify(actual) !== JSON.stringify(expected)) throw new Error(`Prueba fallida: ${name}; ${JSON.stringify(actual)} != ${JSON.stringify(expected)}`);
    checks.push({ name, actual, expected });
  };
  const days = async (start, end, week) => (await client.query(
    'SELECT public.f_private_compensacion_dias_laborables($1::date,$2::date,$3::smallint[]) AS value', [start, end, week])).rows[0].value;
  check('febrero_completo', await days('2027-02-01','2027-02-28',[1,2,3,4,5,6]), 24);
  check('medio_mes', await days('2027-02-15','2027-02-28',[1,2,3,4,5,6]), 12);
  check('solo_domingo', await days('2027-02-07','2027-02-07',[1,2,3,4,5,6]), 0);
  check('sin_dias', await days('2027-02-01','2027-02-28',[]), 0);
  check('rango_inverso', await days('2027-02-28','2027-02-01',[1]), 0);
  check('inicio_null', await days(null,'2027-02-28',[1]), 0);
  check('sin_calendario', await days('2027-02-01','2027-02-28',null), 0);
  await client.query("SET LOCAL TIME ZONE 'Pacific/Auckland'");
  check('independiente_timezone', await days('2027-02-01','2027-02-28',[1,2,3,4,5,6]), 24);
  await client.query("SET LOCAL TIME ZONE 'America/Lima'");
  await client.query('SAVEPOINT fixtures_b02');
  try {
    const ctx = (await client.query(`SELECT
      (SELECT u.id FROM tb_usuario u WHERE NOT EXISTS (SELECT 1 FROM tb_compensacion_colaborador c WHERE c.id_usuario=u.id) ORDER BY u.id LIMIT 1) AS actor,
      (SELECT id FROM tb_estado WHERE UPPER(nombre)='ACTIVO' ORDER BY id LIMIT 1) AS estado,
      (SELECT id FROM tb_sucursal ORDER BY id LIMIT 1) AS sede,
      (SELECT id FROM tb_compensacion_cargo WHERE codigo='ATENCION_CLIENTE') AS cargo,
      (SELECT id FROM tb_compensacion_cargo WHERE codigo='ASISTENTE_VIRTUAL_PAGOS') AS virtual,
      (SELECT id FROM tb_compensacion_jornada WHERE codigo='GENERAL_LUN_SAB_09_18') AS jornada,
      (SELECT id FROM tb_compensacion_jornada WHERE codigo='PART_TIME_LUN_SAB_08_12') AS part_am,
      (SELECT id FROM tb_compensacion_jornada WHERE codigo='PART_TIME_LUN_SAB_14_18_TEMPORAL') AS part_pm,
      (SELECT id FROM tb_compensacion_concepto WHERE codigo='SUELDO_BASE') AS sueldo,
      (SELECT id FROM tb_compensacion_concepto WHERE codigo='PENALIDAD_TARDANZA') AS tardanza`)).rows[0];
    if (Object.values(ctx).some((v) => v == null)) throw new Error('Catalogos o usuario de prueba no disponibles');
    await client.query(`INSERT INTO tb_compensacion_plan(id,codigo,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-92001,'TEST_B02','Plan ficticio B02',$1,$2)`, [ctx.estado,ctx.actor]);
    await client.query(`INSERT INTO tb_compensacion_plan_version(id,id_plan,numero_version,fecha_inicio,fecha_fin,estado_version,fecha_publicacion,id_usuario_publica,id_usuario)
      OVERRIDING SYSTEM VALUE VALUES(-92002,-92001,1,'2027-02-01','2027-02-28','PUBLICADA',now(),$1,$1)`, [ctx.actor]);
    await client.query(`INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra)
      OVERRIDING SYSTEM VALUE VALUES(-92003,$1,'TEST_B02','Prueba B02','Colaborador ficticio B02','2027-02-01',$2,$1)`, [ctx.actor,ctx.estado]);
    await client.query(`INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario)
      OVERRIDING SYSTEM VALUE VALUES(-92004,-92003,$1,$2,$3,-92001,'2027-02-01','2027-02-28',$4,$5)`, [ctx.cargo,ctx.sede,ctx.jornada,ctx.estado,ctx.actor]);
    await client.query(`INSERT INTO tb_compensacion_periodo(id,periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre) OVERRIDING SYSTEM VALUE
      VALUES(-92005,'2027-02-01','Periodo ficticio B02','2027-02-01','2027-02-28',$1)`, [ctx.actor]);
    await client.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,monto,configuracion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-92006,-92002,$1,'FIJO',1200,'{"metodo_prorrateo":"DIAS_LABORABLES"}',$2,$3)`, [ctx.sueldo,ctx.estado,ctx.actor]);
    const simulate = async () => (await client.query('SELECT public.f_private_compensacion_liquidacion_simular(-92005,-92003) AS value')).rows[0].value;
    const codes = (s) => s.bloqueos.map((b) => b.codigo);
    check('sin_huellero_bloquea_presencial', codes(await simulate()).includes('ASISTENCIA_INCOMPLETA'), true);
    await client.query(`INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario) OVERRIDING SYSTEM VALUE
      SELECT -92100-row_number() OVER (ORDER BY d),-92003,-92004,d::date,'COMPLETO','MANUAL',$1
      FROM generate_series('2027-02-01'::timestamp,'2027-02-28'::timestamp,INTERVAL '1 day') d WHERE EXTRACT(isodow FROM d)<7`, [ctx.actor]);
    let result = await simulate();
    check('mes_completo_importe', result.total_sueldo, 1200);
    check('mes_completo_sin_bloqueos', result.puede_calcular, true);
    await client.query("UPDATE tb_asistencia_jornada SET estado_dia='AUSENTE' WHERE id_colaborador=-92003 AND fecha='2027-02-01'");
    check('ausencia_descuenta_dia', (await simulate()).total_sueldo, 1150);
    await client.query("UPDATE tb_asistencia_jornada SET estado_dia='JUSTIFICADO' WHERE id_colaborador=-92003 AND fecha='2027-02-01'");
    check('justificado_pagable', (await simulate()).total_sueldo, 1200);
    await client.query(`INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-92199,-92003,-92004,'2027-02-07','COMPLETO','MANUAL',$1)`, [ctx.actor]);
    check('domingo_no_infla_sueldo', (await simulate()).total_sueldo, 1200);
    await client.query("DELETE FROM tb_asistencia_jornada WHERE id_colaborador=-92003 AND fecha='2027-02-01'");
    check('domingo_no_oculta_dia_faltante', codes(await simulate()).includes('ASISTENCIA_INCOMPLETA'), true);
    await client.query("UPDATE tb_compensacion_asignacion SET fecha_inicio='2027-02-15' WHERE id=-92004");
    check('alta_medio_mes', (await simulate()).total_sueldo, 600);
    await client.query("UPDATE tb_compensacion_colaborador SET fecha_cese='2027-02-20' WHERE id=-92003");
    check('cese_tramo', (await simulate()).total_sueldo, 300);
    await client.query("UPDATE tb_compensacion_colaborador SET fecha_cese=NULL WHERE id=-92003");
    for (const [label, jornada] of [['part_am',ctx.part_am],['part_pm',ctx.part_pm]]) {
      await client.query('UPDATE tb_compensacion_asignacion SET id_jornada=$1 WHERE id=-92004', [jornada]);
      check(`${label}_usa_sueldo_configurado`, (await simulate()).total_sueldo, 600);
    }
    await client.query('UPDATE tb_compensacion_asignacion SET fecha_inicio=\'2027-02-01\',id_cargo=$1,id_jornada=$2 WHERE id=-92004', [ctx.virtual,ctx.jornada]);
    await client.query('DELETE FROM tb_asistencia_jornada WHERE id_colaborador=-92003');
    result = await simulate();
    check('virtual_sin_huellero_pagable', result.total_sueldo, 1200);
    check('virtual_sin_bloqueo_asistencia', result.puede_calcular, true);
    await client.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,monto,configuracion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-92008,-92002,$1,'POR_MINUTO',1,'{"fuente_asistencia":"MINUTOS_TARDANZA"}',$2,$3)`, [ctx.tardanza,ctx.estado,ctx.actor]);
    await client.query(`INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,fecha,minutos_tardanza,estado_dia,fuente,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-92198,-92003,-92004,'2027-02-01',30,'COMPLETO','MANUAL',$1)`, [ctx.actor]);
    check('virtual_no_recibe_penalidad_minutos', (await simulate()).total_descuentos, 0);
    await client.query(`INSERT INTO tb_asistencia_carga(id,nombre_archivo,ruta_archivo,hash_archivo,fecha_desde,fecha_hasta,estado_carga,id_usuario,id_usuario_confirma,fecha_confirmacion)
      OVERRIDING SYSTEM VALUE VALUES(-92007,'TEST_B02.xlsx','prueba-local','TEST_B02','2027-02-01','2027-02-28','CONFIRMADA',$1,$1,now())`, [ctx.actor]);
    const consolidated = (await client.query('SELECT f_private_asistencia_consolidar_carga(-92007,$1::bigint) AS value', [ctx.actor])).rows[0].value;
    // La consolidacion de un Excel procesa a todo el personal presencial activo,
    // no solo al fixture. Aislar la asercion al colaborador virtual de esta prueba.
    check('huellero_no_genera_ausencias_virtuales', Number((await client.query("SELECT count(*) n FROM tb_asistencia_jornada WHERE id_colaborador=-92003 AND fuente='HUELLERO'")).rows[0].n), 0);
    check('huellero_no_actualiza_virtuales', Number((await client.query("SELECT count(*) n FROM tb_asistencia_jornada WHERE id_colaborador=-92003 AND id_asignacion=-92004 AND fecha='2027-02-01' AND fuente='MANUAL' AND estado_dia='COMPLETO' AND version=1")).rows[0].n), 1);
    await client.query('UPDATE tb_compensacion_regla SET configuracion=$1::jsonb WHERE id=-92006', [JSON.stringify({metodo_prorrateo:'DIAS_CALENDARIO'})]);
    check('compatibilidad_calendario_virtual', (await simulate()).total_sueldo, 1200);
    if (extension) await extension(client, ctx, check, simulate);
  } finally { await client.query('ROLLBACK TO SAVEPOINT fixtures_b02'); }
  return checks;
};
