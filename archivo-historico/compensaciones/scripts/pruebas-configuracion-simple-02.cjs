module.exports = async client => {
    const checks = [];
    const check = (name, condition) => { if (!condition) throw Error('Caso fallido: ' + name); checks.push(name); };
    await client.query('SAVEPOINT snapshot_fixtures');
    try {
        const ctx = (await client.query(`SELECT
          (SELECT id FROM tb_estado WHERE UPPER(nombre)='ACTIVO' ORDER BY id LIMIT 1) AS estado,
          (SELECT id FROM tb_sucursal ORDER BY id LIMIT 1) AS sede,
          (SELECT id FROM tb_compensacion_cargo ORDER BY id LIMIT 1) AS cargo,
          (SELECT id FROM tb_compensacion_jornada ORDER BY id LIMIT 1) AS jornada,
          (SELECT id FROM tb_usuario u WHERE NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador c WHERE c.id_usuario=u.id) ORDER BY id LIMIT 1) AS persona,
          (SELECT id FROM tb_compensacion_concepto WHERE codigo='COMISION_LLAMADA') AS concepto`)).rows[0];
        if (Object.values(ctx).some(x => x == null)) throw Error('Faltan catalogos de pruebas');
        const writer = (await client.query("SELECT id,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND (id_rol=1 OR flag_super_admin) ORDER BY id LIMIT 1")).rows[0];
        const reviewer = (await client.query('SELECT id,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND id<>$1 ORDER BY id LIMIT 1', [writer.id])).rows[0];
        if (!writer || !reviewer) throw Error('Se requieren dos cuentas autenticables');
        const claim = user => client.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [user.auth_user_id]);
        await claim(writer);
        await client.query("INSERT INTO tb_compensacion_plan(id,codigo,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-196001,'TEST_CONFIG02','Prueba tarifa registrada',$1,$2)", [ctx.estado, writer.id]);
        await client.query("INSERT INTO tb_compensacion_plan_version(id,id_plan,numero_version,fecha_inicio,fecha_fin,estado_version,fecha_publicacion,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-196002,-196001,1,'2028-02-01','2028-02-29','PUBLICADA',now(),$1)", [writer.id]);
        await client.query("INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-196003,$1,'TEST_CONFIG02','Prueba','Prueba tarifa registrada','2028-02-01',$2,$3)", [ctx.persona, ctx.estado, writer.id]);
        await client.query("INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-196004,-196003,$1,$2,$3,-196001,'2028-02-01','2028-02-29',$4,$5)", [ctx.cargo, ctx.sede, ctx.jornada, ctx.estado, writer.id]);
        await client.query("INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,monto,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-196005,-196002,$1,'POR_UNIDAD',0.20,$2,$3)", [ctx.concepto, ctx.estado, writer.id]);
        await client.query("INSERT INTO tb_compensacion_evento_tipo(id,codigo,nombre,categoria,id_concepto,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-196006,'TEST_CONFIG02','Llamada ficticia','LLAMADA',$1,$2,$3)", [ctx.concepto, ctx.estado, writer.id]);
        // Permiso temporal de revision; revierte con todas las fixtures.
        await client.query("INSERT INTO tb_compensacion_acceso(id,id_usuario,recurso,alcance,puede_consultar,puede_aprobar,puede_revisar,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-196007,$1,'EVIDENCIAS','GLOBAL',true,true,true,$2,$3) ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='GLOBAL',id_sucursal=NULL,puede_aprobar=true,puede_revisar=true,id_estado=EXCLUDED.id_estado", [reviewer.id, ctx.estado, writer.id]);
        const create = async () => (await client.query("SELECT f_post_tb_compensacion_evento(p_id_tipo_evento => -196006,p_fecha_evento => '2028-02-01T09:00:00-05'::timestamptz,p_id_colaborador_beneficiario => -196003) AS v")).rows[0].v.id;
        const first = await create();
        const snapshot = (await client.query('SELECT criterios_validacion_snapshot AS v FROM tb_compensacion_evento WHERE id=$1', [first])).rows[0].v;
        check('captura_al_registrar', snapshot.politica_tarifa === 'REGISTRO_V1' && Number(snapshot.regla_registro.monto) === 0.2);
        await client.query("UPDATE tb_compensacion_regla SET monto=0.30 WHERE id=-196005");
        const second = await create();
        check('nuevo_registro_nueva_tarifa', Number((await client.query("SELECT criterios_validacion_snapshot->'regla_registro'->>'monto' AS v FROM tb_compensacion_evento WHERE id=$1", [second])).rows[0].v) === 0.3);
        await client.query("UPDATE tb_compensacion_evento SET estado_evento='PENDIENTE' WHERE id=ANY($1::bigint[])", [[first, second]]);
        const approve = id => client.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO',p_cantidad => 2) AS v", [id]);
        await client.query('SAVEPOINT self_approval');
        let rejected = false; try { await approve(first); } catch { rejected = true; }
        await client.query('ROLLBACK TO SAVEPOINT self_approval'); check('no_autoaprobacion', rejected);
        await claim(reviewer);
        // Ya no hay version publicada: el snapshot debe bastar al aprobar.
        await client.query("UPDATE tb_compensacion_plan_version SET estado_version='RETIRADA' WHERE id=-196002");
        check('tarifa_anterior_conservada', Number((await approve(first)).rows[0].v.importe_aprobado) === 0.4);
        check('tarifa_nueva_conservada', Number((await approve(second)).rows[0].v.importe_aprobado) === 0.6);
        check('snapshot_no_se_pierde', (await client.query("SELECT criterios_validacion_snapshot->>'politica_tarifa' AS v FROM tb_compensacion_evento WHERE id=$1", [first])).rows[0].v === 'REGISTRO_V1');
        await claim(writer); await client.query('SAVEPOINT no_rate');
        rejected = false; try { await create(); } catch { rejected = true; }
        await client.query('ROLLBACK TO SAVEPOINT no_rate'); check('sin_tarifa_no_registra', rejected);
        await client.query("SET LOCAL TIME ZONE 'Pacific/Auckland'");
        await client.query("UPDATE tb_compensacion_plan_version SET estado_version='PUBLICADA' WHERE id=-196002");
        const tz = (await client.query("SELECT f_private_compensacion_evento_tarifa_registro(-196006,-196003,'2028-02-29T23:30:00-05') AS v")).rows[0].v;
        check('fecha_lima_independiente_sesion', tz.regla_registro.id === -196005);
        return checks;
    } finally {
        await client.query('ROLLBACK TO SAVEPOINT snapshot_fixtures');
        await client.query('RELEASE SAVEPOINT snapshot_fixtures');
    }
};
