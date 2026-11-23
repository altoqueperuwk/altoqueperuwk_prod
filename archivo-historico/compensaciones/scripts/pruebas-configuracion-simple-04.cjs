module.exports = async client => {
  const checks = [];
  const check = (name, value) => { if (!value) throw Error('Caso fallido: ' + name); checks.push(name); };
  const fail = async (name, call) => {
    await client.query('SAVEPOINT invalid_penalty'); let rejected = false;
    try { await call(); } catch { rejected = true; }
    await client.query('ROLLBACK TO SAVEPOINT invalid_penalty'); check(name, rejected);
  };
  await client.query('SAVEPOINT penalty_fixtures');
  try {
    const writer = (await client.query("SELECT id,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND (id_rol=1 OR flag_super_admin) ORDER BY id LIMIT 1")).rows[0];
    const reviewer = (await client.query('SELECT id,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND id<>$1 AND id_rol IN (1,3) ORDER BY id LIMIT 1', [writer.id])).rows[0];
    const people = (await client.query('SELECT id FROM tb_usuario u WHERE id<>$1 AND NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador c WHERE c.id_usuario=u.id) ORDER BY id LIMIT 2', [reviewer.id])).rows;
    const ctx = (await client.query(`SELECT
      (SELECT id FROM tb_estado WHERE UPPER(nombre)='ACTIVO' ORDER BY id LIMIT 1) AS estado,
      (SELECT id FROM tb_sucursal ORDER BY id LIMIT 1) AS sede,
      (SELECT id FROM tb_compensacion_cargo ORDER BY id LIMIT 1) AS cargo,
      (SELECT id FROM tb_compensacion_jornada ORDER BY id LIMIT 1) AS jornada,
      (SELECT id FROM tb_compensacion_concepto WHERE naturaleza='DESCUENTO' ORDER BY id LIMIT 1) AS descuento,
      (SELECT id FROM tb_compensacion_concepto WHERE naturaleza='INGRESO' ORDER BY id LIMIT 1) AS bono`)).rows[0];
    if (people.length !== 2 || Object.values(ctx).some(x => x == null)) throw Error('Faltan catalogos de pruebas');
    const claim = user => client.query("SELECT set_config('request.jwt.claim.sub',$1,true)", [user.auth_user_id]);
    await claim(writer);
    await client.query("INSERT INTO tb_compensacion_acceso(id,id_usuario,recurso,alcance,puede_consultar,puede_registrar,puede_aprobar,puede_revisar,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-198010,$1,'INCIDENCIAS','GLOBAL',true,true,true,true,$2,$3) ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='GLOBAL',id_sucursal=NULL,puede_consultar=true,puede_registrar=true,puede_aprobar=true,puede_revisar=true,id_estado=EXCLUDED.id_estado", [writer.id,ctx.estado,writer.id]);
    await client.query("INSERT INTO tb_permiso_usuario(id,id_usuario,id_permiso_menu,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE SELECT -198011,$1,pm.id,$2,$1 FROM tb_permiso_menu pm WHERE pm.ruta='/compensaciones/incidencias' ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=EXCLUDED.id_estado", [writer.id,ctx.estado]);
    await client.query("INSERT INTO tb_compensacion_plan(id,codigo,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-198001,'TEST_CONFIG04','Prueba penalidad efectiva',$1,$2)", [ctx.estado, writer.id]);
    await client.query("INSERT INTO tb_compensacion_plan_version(id,id_plan,numero_version,fecha_inicio,estado_version,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-198002,-198001,1,'2028-02-01','BORRADOR',$1)", [writer.id]);
    for (let i = 0; i < 2; i++) {
      await client.query("INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES($1,$2,$3,'Prueba','Prueba penalidad efectiva','2028-02-01',$4,$5)", [-198003-i, people[i].id, 'TEST_CONFIG04_' + i, ctx.estado, writer.id]);
      await client.query("INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES($1,$2,$3,$4,$5,-198001,'2028-02-01','2028-02-29',$6,$7)", [-198005-i,-198003-i,ctx.cargo,ctx.sede,ctx.jornada,ctx.estado,writer.id]);
    }
    await client.query("INSERT INTO tb_compensacion_penalidad_tipo(id,id_plan_version,codigo,nombre,id_concepto_descuento,id_concepto_bono_reportante,monto_referencia,monto_bono_reportante,requiere_respuesta,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-198007,-198002,'TEST_CONFIG04','Penalidad ficticia',$1,$2,2,1,true,$3,$4)", [ctx.descuento,ctx.bono,ctx.estado,writer.id]);
    await client.query("INSERT INTO tb_compensacion_evento_tipo(id,codigo,nombre,categoria,requiere_beneficiario,requiere_responsable,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-198008,'TEST_CONFIG04','Reporte ficticio','PENALIDAD',false,true,$1,$2)", [ctx.estado,writer.id]);
    const capture = () => client.query("INSERT INTO tb_compensacion_configuracion_efectiva(id_plan,id_plan_version_origen,fecha_desde,reglas_snapshot,penalidades_snapshot,id_usuario) SELECT -198001,-198002,'2028-02-01','[]',jsonb_agg(to_jsonb(pt)),$1 FROM tb_compensacion_penalidad_tipo pt WHERE pt.id=-198007", [writer.id]);
    await capture();
    const catalog = () => client.query("SELECT f_get_tb_compensacion_incidencia_catalogo(-198004,'2028-02-01') AS v");
    const before = (await catalog()).rows[0].v;
    check('catalogo_sin_matriz_publicada', before.responsables.some(x => x.id === -198004) && before.penalidades.some(x => x.id === -198007 && Number(x.monto_referencia) === 2));
    const create = () => client.query("SELECT f_post_tb_compensacion_incidencia(p_id_tipo_evento=>-198008,p_id_colaborador_responsable=>-198004,p_id_penalidad_tipo=>-198007,p_fecha_evento=>'2028-02-01T10:00:00-05'::timestamptz,p_motivo=>'Prueba ficticia',p_id_colaborador_reportante=>-198003) AS v");
    const first = (await create()).rows[0].v.id;
    const captured = (await client.query('SELECT datos FROM tb_compensacion_evento WHERE id=$1', [first])).rows[0].datos;
    check('captura_completa_al_registrar', captured.politica_penalidad === 'REGISTRO_V1' && captured.penalidad_tipo_snapshot.requiere_respuesta === true && Number(captured.penalidad_tipo_snapshot.monto_referencia) === 2);
    await client.query('UPDATE tb_compensacion_penalidad_tipo SET monto_referencia=9,monto_bono_reportante=4,requiere_respuesta=false WHERE id=-198007');
    check('catalogo_efectivo_no_lee_mutacion_origen', Number((await catalog()).rows[0].v.penalidades.find(x => x.id === -198007).monto_referencia) === 2);
    await capture();
    const second = (await create()).rows[0].v.id;
    await client.query("UPDATE tb_compensacion_evento SET estado_evento='PENDIENTE' WHERE id=ANY($1::bigint[])", [[first,second]]);
    const resolve = id => client.query("SELECT f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','Prueba ficticia') AS v", [id]);
    await fail('no_autoaprobacion_incidencia', () => resolve(second));
    await client.query("INSERT INTO tb_compensacion_acceso(id,id_usuario,recurso,alcance,puede_consultar,puede_aprobar,puede_revisar,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-198009,$1,'INCIDENCIAS','GLOBAL',true,true,true,$2,$3) ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='GLOBAL',id_sucursal=NULL,puede_consultar=true,puede_aprobar=true,puede_revisar=true,id_estado=EXCLUDED.id_estado", [reviewer.id,ctx.estado,writer.id]);
    await client.query("INSERT INTO tb_permiso_usuario(id,id_usuario,id_permiso_menu,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE SELECT -198012,$1,pm.id,$2,$3 FROM tb_permiso_menu pm WHERE pm.ruta='/compensaciones/incidencias' ON CONFLICT(id_usuario,id_permiso_menu) DO UPDATE SET id_estado=EXCLUDED.id_estado", [reviewer.id,ctx.estado,writer.id]);
    await claim(reviewer);
    await fail('descargo_capturado_sigue_obligatorio', () => resolve(first));
    await client.query("INSERT INTO tb_compensacion_evento_revision(id_evento,numero_paso,etapa,decision,comentario,id_usuario_revisor,datos_decision) VALUES($1,1,'DESCARGO','OBSERVADO','Prueba ficticia',$2,'{}')", [first,writer.id]);
    const approved = (await resolve(first)).rows[0].v;
    check('descuento_original_conservado', Number(approved.importe_descuento) === 2 && Number(approved.importe_bono_reportante) === 1);
    check('nuevo_reporte_toma_nueva_captura', Number((await resolve(second)).rows[0].v.importe_descuento) === 9);
    const list = (await client.query('SELECT f_get_tb_compensacion_incidencia(p_id=>$1) AS v', [first])).rows[0].v;
    check('lectura_coincide_con_aprobacion', Number(list.items[0].monto_referencia) === 2 && Number(list.items[0].monto_bono_reportante) === 1);
    await claim(writer);
    await client.query("SET LOCAL TIME ZONE 'Pacific/Auckland'");
    const boundary = (await client.query("SELECT f_post_tb_compensacion_incidencia(p_id_tipo_evento=>-198008,p_id_colaborador_responsable=>-198004,p_id_penalidad_tipo=>-198007,p_fecha_evento=>'2028-02-29T23:30:00-05'::timestamptz,p_motivo=>'Prueba zona horaria',p_id_colaborador_reportante=>-198003) AS v")).rows[0].v.id;
    check('fecha_evento_lima_en_limite_mes', (await client.query("SELECT periodo_imputacion::text AS v FROM tb_compensacion_evento WHERE id=$1", [boundary])).rows[0].v === '2028-02-01');
    await client.query('UPDATE tb_compensacion_evento SET datos=jsonb_build_object(\'penalidad_tipo_snapshot\',jsonb_build_object(\'id\',-198007,\'monto_referencia\',3,\'monto_bono_reportante\',NULL)) WHERE id=$1', [boundary]);
    check('snapshot_antiguo_parcial_conserva_importes', Number((await client.query('SELECT (f_private_compensacion_incidencia_penalidad_registrada($1)).monto_referencia AS v', [boundary])).rows[0].v) === 3);
    const oldList = (await client.query('SELECT f_get_tb_compensacion_incidencia(p_id=>$1) AS v', [boundary])).rows[0].v;
    check('bono_nulo_capturado_no_se_reemplaza', oldList.items[0].monto_bono_reportante === null);
    for (const role of ['anon','authenticated']) {
      check('helper_penalidades_privado_' + role, !(await client.query("SELECT has_function_privilege($1,'public.f_private_compensacion_penalidades_fecha(bigint,date)','EXECUTE') AS v", [role])).rows[0].v);
      check('helper_incidencia_privado_' + role, !(await client.query("SELECT has_function_privilege($1,'public.f_private_compensacion_incidencia_penalidad_registrada(bigint)','EXECUTE') AS v", [role])).rows[0].v);
    }
    return checks;
  } finally {
    await client.query('ROLLBACK TO SAVEPOINT penalty_fixtures');
    await client.query('RELEASE SAVEPOINT penalty_fixtures');
  }
};
