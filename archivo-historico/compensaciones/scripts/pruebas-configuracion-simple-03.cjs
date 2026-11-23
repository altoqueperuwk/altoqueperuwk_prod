module.exports = async client => {
  const checks = [];
  const check = (name, condition) => { if (!condition) throw Error('Caso fallido: ' + name); checks.push(name); };
  const fail = async (name, call) => {
    await client.query('SAVEPOINT invalid_effective'); let rejected = false;
    try { await call(); } catch { rejected = true; }
    await client.query('ROLLBACK TO SAVEPOINT invalid_effective'); check(name, rejected);
  };
  await client.query('SAVEPOINT effective_fixtures');
  try {
    const actor = (await client.query("SELECT id,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND (id_rol=1 OR flag_super_admin) ORDER BY id LIMIT 1")).rows[0];
    await client.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [actor.auth_user_id]);
    const versions = (await client.query("SELECT v.id,v.id_plan FROM tb_compensacion_plan_version v JOIN tb_compensacion_plan p ON p.id=v.id_plan WHERE p.codigo='PLAN_COMPENSACIONES_GENERAL' AND v.estado_version='BORRADOR'")).rows;
    if (versions.length !== 1) throw Error('Configuracion de negocio ambigua');
    const version = versions[0];
    const rule = (await client.query("SELECT id,CASE WHEN tipo_calculo='PORCENTAJE' THEN porcentaje ELSE monto END AS value FROM tb_compensacion_regla WHERE id_plan_version=$1 AND tipo_calculo IN ('FIJO','POR_UNIDAD') ORDER BY id LIMIT 1", [version.id])).rows[0];
    const save = (old, value) => client.query('SELECT f_post_compensacion_configuracion_guardar($1,$2::jsonb) AS v', [version.id, JSON.stringify([{ tipo: 'REGLA', id: rule.id, anterior: String(old), valor: String(value) }])]);
    const firstValue = Number(rule.value) + 1;
    const result = (await save(rule.value, firstValue)).rows[0].v;
    const tomorrow = (await client.query("SELECT ((statement_timestamp() AT TIME ZONE 'America/Lima')::date+1)::text AS v")).rows[0].v;
    check('guardado_sin_publicacion_y_fecha_lima', result.tarifas_desde === tomorrow && result.parametros_guardados === 1);
    check('matriz_no_publicada', (await client.query('SELECT estado_version AS v FROM tb_compensacion_plan_version WHERE id=$1', [version.id])).rows[0].v === 'BORRADOR');
    const read = async date => (await client.query('SELECT monto FROM f_private_compensacion_reglas_fecha($1,$2::date) WHERE id=$3', [version.id_plan, date, rule.id])).rows[0];
    check('tarifa_efectiva_manana', Number((await read(tomorrow)).monto) === firstValue);
    const before = (await client.query('SELECT reglas_snapshot FROM tb_compensacion_configuracion_efectiva WHERE id=$1', [result.id_guardado])).rows[0].reglas_snapshot;
    const second = (await save(firstValue, firstValue + 1)).rows[0].v;
    check('ultimo_guardado_del_dia', second.id_guardado !== result.id_guardado && Number((await read(tomorrow)).monto) === firstValue + 1);
    check('snapshot_anterior_inmutable', JSON.stringify((await client.query('SELECT reglas_snapshot FROM tb_compensacion_configuracion_efectiva WHERE id=$1', [result.id_guardado])).rows[0].reglas_snapshot) === JSON.stringify(before));
    await fail('referencia_anterior_obsoleta', () => save(firstValue, firstValue + 2));
    const noop = (await save(firstValue + 1, firstValue + 1)).rows[0].v;
    check('guardado_repetido_sin_snapshot_nuevo', noop.id_guardado === second.id_guardado && noop.parametros_guardados === 0);
    for (const role of ['anon', 'authenticated']) {
      check('sin_acceso_tabla_' + role, !(await client.query("SELECT has_table_privilege($1,'public.tb_compensacion_configuracion_efectiva','SELECT,INSERT,UPDATE,DELETE') AS v", [role])).rows[0].v);
      check('helper_privado_' + role, !(await client.query("SELECT has_function_privilege($1,'public.f_private_compensacion_reglas_fecha(bigint,date)','EXECUTE') AS v", [role])).rows[0].v);
    }
    check('rpc_authenticated', (await client.query("SELECT has_function_privilege('authenticated','public.f_post_compensacion_configuracion_guardar(bigint,jsonb)','EXECUTE') AS v")).rows[0].v);
    await client.query('SAVEPOINT closed_target');
    await client.query(`INSERT INTO tb_compensacion_periodo(periodo,nombre,fecha_inicio,fecha_fin,estado_periodo,fecha_aprobacion,fecha_cierre,id_usuario_abre)
      SELECT date_trunc('month',$1::date)::date,'Prueba bloqueo de configuracion',date_trunc('month',$1::date)::date,
        (date_trunc('month',$1::date)+interval '1 month - 1 day')::date,'CERRADO',now(),now(),$2
      ON CONFLICT(periodo) DO UPDATE SET estado_periodo='CERRADO',fecha_aprobacion=now(),fecha_cierre=now()`, [tomorrow, actor.id]);
    await fail('no_guarda_en_periodo_cerrado', () => save(firstValue + 1, firstValue + 2));
    await client.query('ROLLBACK TO SAVEPOINT closed_target');
    await client.query("SELECT set_config('request.jwt.claim.sub','',true)");
    await fail('sin_autenticacion', () => save(firstValue + 1, firstValue + 2));
    await client.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [actor.auth_user_id]);

    // Escenario del motor, sin tocar operaciones o marcaciones reales.
    const ctx = (await client.query(`SELECT
      (SELECT id FROM tb_estado WHERE UPPER(nombre)='ACTIVO' ORDER BY id LIMIT 1) AS estado,
      (SELECT id FROM tb_sucursal ORDER BY id LIMIT 1) AS sede,
      (SELECT id FROM tb_compensacion_cargo WHERE codigo='ASISTENTE_VIRTUAL_PAGOS') AS cargo,
      (SELECT id FROM tb_compensacion_jornada ORDER BY id LIMIT 1) AS jornada,
      (SELECT id FROM tb_usuario u WHERE NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador c WHERE c.id_usuario=u.id) ORDER BY id LIMIT 1) AS persona`)).rows[0];
    if (Object.values(ctx).some(x => x == null)) throw Error('Faltan catalogos para probar sueldo');
    const salary = (await client.query("SELECT r.* FROM tb_compensacion_regla r JOIN tb_compensacion_concepto c ON c.id=r.id_concepto WHERE r.id_plan_version=$1 AND r.id_cargo=$2 AND c.categoria='SUELDO' ORDER BY r.id LIMIT 1", [version.id, ctx.cargo])).rows[0];
    if (!salary) throw Error('Falta sueldo virtual para probar motor');
    const snapshot1 = [{ ...salary, monto: 100, configuracion: { ...salary.configuracion, fechas_no_laborables: ['2092-02-10'] } }];
    const snapshot2 = [{ ...salary, monto: 200, configuracion: { ...salary.configuracion, fechas_no_laborables: ['2092-02-10'] } }];
    // Plan ficticio con origen BORRADOR: la simulacion no puede depender de publicacion.
    await client.query("INSERT INTO tb_compensacion_plan(id,codigo,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-197001,'TEST_CONFIG03','Prueba fuente efectiva',$1,$2)", [ctx.estado, actor.id]);
    await client.query("INSERT INTO tb_compensacion_plan_version(id,id_plan,numero_version,fecha_inicio,estado_version,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-197002,-197001,1,'2092-02-01','BORRADOR',$1)", [actor.id]);
    for (const [date, snapshot] of [['2092-02-01', snapshot1], ['2092-02-15', snapshot2]]) {
      // Solo referencia de auditoria; la regla conservada debe señalar el mismo origen.
      snapshot[0].id_plan_version = -197002;
      await client.query('INSERT INTO tb_compensacion_configuracion_efectiva(id_plan,id_plan_version_origen,fecha_desde,reglas_snapshot,id_usuario) VALUES(-197001,-197002,$1,$2::jsonb,$3)', [date, JSON.stringify(snapshot), actor.id]);
    }
    await client.query("INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-197003,$1,'TEST_CONFIG03','Prueba','Prueba fuente efectiva','2092-02-01',$2,$3)", [ctx.persona, ctx.estado, actor.id]);
    await client.query("INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-197004,-197003,$1,$2,$3,-197001,'2092-02-01','2092-02-29',$4,$5)", [ctx.cargo, ctx.sede, ctx.jornada, ctx.estado, actor.id]);
    await client.query("INSERT INTO tb_compensacion_periodo(id,periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre) OVERRIDING SYSTEM VALUE VALUES(-197005,'2092-02-01','Prueba fuente efectiva','2092-02-01','2092-02-29',$1)", [actor.id]);
    const simulation = (await client.query('SELECT f_private_compensacion_liquidacion_simular(-197005,-197003) AS v')).rows[0].v;
    check('motor_tramos_sin_version_publicada', simulation.tramos.length === 2 && simulation.tramos[0].fecha_fin === '2092-02-14' && simulation.tramos[1].fecha_inicio === '2092-02-15');
    const salaries = simulation.detalles.filter(x => x.categoria === 'SUELDO');
    check('motor_sueldo_con_parametros_efectivos', salaries.length === 2 && Number(simulation.total_sueldo) > 0
      && salaries.map(x => Number(x.regla_snapshot.monto)).sort((a,b) => a-b).join(',') === '100,200');
    check('calendario_efectivo_sin_publicacion', (await client.query("SELECT f_private_compensacion_calendario_asignacion(-197004,'2092-02-01')::text AS v")).rows[0].v.includes('2092-02-10'));
    const initial = JSON.stringify(simulation);
    await client.query('UPDATE tb_compensacion_regla SET monto=monto+123 WHERE id=$1', [salary.id]);
    check('recalculo_no_lee_monto_mutado_del_origen', JSON.stringify((await client.query('SELECT f_private_compensacion_liquidacion_simular(-197005,-197003) AS v')).rows[0].v) === initial);
    return checks;
  } finally {
    await client.query('ROLLBACK TO SAVEPOINT effective_fixtures');
    await client.query('RELEASE SAVEPOINT effective_fixtures');
  }
};
