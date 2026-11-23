const regression=require('./pruebas-b02.cjs');
module.exports=async function test(client){
  return regression(client,async(c,ctx,check,simulate)=>{
    const admin=(await c.query("SELECT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL AND (u.id_rol=1 OR u.flag_super_admin) ORDER BY u.id LIMIT 1")).rows[0];
    const viewer=(await c.query("SELECT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL AND u.id_rol<>1 AND NOT COALESCE(u.flag_super_admin,false) AND u.id<>$1 AND NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador co WHERE co.id_usuario=u.id) ORDER BY u.id LIMIT 1",[ctx.actor])).rows[0];
    if(!admin||!viewer)throw new Error('Se requieren administrador y usuario no administrador autenticables');
    const claim=async(actor)=>c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor?.auth_user_id||'']);
    const read=async(params={})=>{
      params={busqueda:'TEST_B',...params};
      const keys=Object.keys(params);
      const named=keys.map((k,i)=>`p_${k} := $${i+1}`).join(',');
      return (await c.query(`SELECT f_get_tb_compensacion_colaborador_ficha(${named}) AS v`,Object.values(params))).rows[0].v;
    };
    await claim(admin);
    await c.query('UPDATE tb_compensacion_asignacion SET id_cargo=$1,fecha_inicio=\'2027-02-01\' WHERE id=-92004',[ctx.cargo]);
    await c.query('UPDATE tb_compensacion_regla SET configuracion=$1::jsonb WHERE id=-92006',[JSON.stringify({metodo_prorrateo:'DIAS_LABORABLES'})]);
    let s=await read({fecha_referencia:'2027-02-01'});
    check('ficha_total',s.total,1);
    check('ficha_usuario_fk',String(s.items[0].id_usuario),String(ctx.actor));
    check('ficha_sueldo_publicado',s.items[0].compensacion.sueldo_mensual_referencia,1200);
    check('ficha_no_liquidacion',s.items[0].compensacion.es_importe_liquidado,false);
    check('ficha_refrigerio',s.items[0].jornada.minutos_descanso,60);
    check('ficha_admin_crear',s.permisos_accion.puede_crear,true);
    check('ficha_admin_editar',s.items[0].permisos_accion.puede_editar_ficha,true);
    check('ficha_banco_sin_cuentas',s.items[0].cuentas_deposito.total,0);
    check('ficha_pagina_fuera',(await read({fecha_referencia:'2027-02-01',pagina:2})).items.length,0);
    check('ficha_busqueda',(await read({fecha_referencia:'2027-02-01',busqueda:'NO_EXISTE_B2_01'})).total,0);
    await c.query("UPDATE tb_compensacion_plan_version SET estado_version='BORRADOR' WHERE id=-92002");
    s=await read({fecha_referencia:'2027-02-01'});
    check('ficha_no_usa_borrador',s.items[0].compensacion.estado,'SIN_MATRIZ_PUBLICADA');
    check('ficha_borrador_sueldo_null',s.items[0].compensacion.sueldo_mensual_referencia,null);
    await c.query("UPDATE tb_compensacion_plan_version SET estado_version='PUBLICADA' WHERE id=-92002");
    await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,id_cargo,tipo_calculo,monto,prioridad,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-93003,-92002,$1,$2,'FIJO',1400,1,$3,$4)`,[ctx.sueldo,ctx.cargo,ctx.estado,ctx.actor]);
    check('ficha_regla_especifica',(await read({fecha_referencia:'2027-02-01'})).items[0].compensacion.sueldo_mensual_referencia,1400);
    await c.query("UPDATE tb_compensacion_regla SET tipo_calculo='POR_DIA',monto=50 WHERE id=-93003");
    s=await read({fecha_referencia:'2027-02-01'});
    check('ficha_tarifa_diaria_no_mensual',s.items[0].compensacion.sueldo_mensual_referencia,null);
    check('ficha_tarifa_diaria',s.items[0].compensacion.sueldo_regla.monto,50);
    await c.query('SAVEPOINT selector_sueldo_b2');
    await c.query(`INSERT INTO tb_compensacion_concepto(id,codigo,nombre,categoria,naturaleza,unidad,id_estado) OVERRIDING SYSTEM VALUE
      VALUES(-93007,'TEST_SUELDO_B2','Sueldo ficticio B2','SUELDO','INGRESO','MONTO',$1)`,[ctx.estado]);
    await c.query(`INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,id_cargo,id_sucursal,tipo_calculo,monto,prioridad,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-93008,-92002,-93007,$1,$2,'FIJO',1600,1000,$3,$4)`,[ctx.cargo,ctx.sede,ctx.estado,ctx.actor]);
    check('ficha_sueldo_coincide_motor',(await read({fecha_referencia:'2027-02-01'})).items[0].compensacion.sueldo_mensual_referencia,(await simulate()).total_sueldo);
    await c.query('ROLLBACK TO SAVEPOINT selector_sueldo_b2');
    await c.query('SAVEPOINT excepcion_b2');
    await c.query(`INSERT INTO tb_compensacion_excepcion(id,id_colaborador,id_concepto,tipo_calculo,monto,fecha_inicio,motivo,estado_aprobacion,id_usuario_aprueba,fecha_aprobacion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-93009,-92003,$1,'FIJO',200,'2027-02-01','Ficticio B2','APROBADA',$2,now(),$3,$2)`,[ctx.sueldo,ctx.actor,ctx.estado]);
    check('ficha_advierte_excepcion',(await read({fecha_referencia:'2027-02-01'})).items[0].compensacion.requiere_revision_excepcion,true);
    await c.query('ROLLBACK TO SAVEPOINT excepcion_b2');
    const bank=(await c.query('SELECT id FROM tb_banco ORDER BY id LIMIT 1')).rows[0].id;
    await c.query(`INSERT INTO tb_compensacion_cuenta_pago(id,id_colaborador,id_banco,tipo_cuenta,moneda,numero_cuenta,numero_cci,titular,es_principal,fecha_inicio,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-93004,-92003,$1,'AHORROS','PEN','1234567890','001122334455','Ficticio B2',true,'2027-02-01',$2,$3)`,[bank,ctx.estado,ctx.actor]);
    s=await read({fecha_referencia:'2027-02-01'});
    check('ficha_cuenta_enmascarada',s.items[0].cuentas_deposito.principal.numero_cuenta,'******7890');
    check('ficha_cci_enmascarado',s.items[0].cuentas_deposito.principal.numero_cci,'********4455');
    check('ficha_no_exporta_numero_completo',JSON.stringify(s).includes('1234567890'),false);
    await c.query("UPDATE tb_compensacion_cuenta_pago SET fecha_fin='2027-02-02' WHERE id=-93004");
    check('ficha_cuenta_vencida',(await read({fecha_referencia:'2027-02-03'})).items[0].cuentas_deposito.total,0);
    check('ficha_sin_asignacion',(await read({fecha_referencia:'2027-03-01'})).items[0].compensacion.estado,'SIN_ASIGNACION');
    const otherSite=(await c.query('SELECT id FROM tb_sucursal WHERE id<>$1 ORDER BY id LIMIT 1',[ctx.sede])).rows[0]?.id;
    if(!otherSite)throw new Error('Se requieren dos sedes para prueba de aislamiento');
    await c.query(`INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE
      VALUES(-93001,$1,'TEST_B2_01','Ficticio','Ficticio B2 propio','2027-02-01',$2,$3)`,[viewer.id,ctx.estado,ctx.actor]);
    await c.query(`INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-93002,-93001,$1,$2,$3,-92001,'2027-02-01','2027-02-28',$4,$5)`,[ctx.cargo,otherSite,ctx.jornada,ctx.estado,ctx.actor]);
    const access=async(scope,site,consult=true)=>c.query(`INSERT INTO tb_compensacion_acceso(id,id_usuario,recurso,alcance,id_sucursal,puede_consultar,puede_registrar,puede_editar,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE
      VALUES(-93005,$1,'COLABORADORES',$2,$3,$4,true,true,$5,$6)
      ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance=EXCLUDED.alcance,id_sucursal=EXCLUDED.id_sucursal,
      puede_consultar=EXCLUDED.puede_consultar,puede_registrar=true,puede_editar=true,id_estado=EXCLUDED.id_estado`,[viewer.id,scope,site,consult,ctx.estado,ctx.actor]);
    const finance=async(scope,site,consult)=>c.query(`INSERT INTO tb_compensacion_acceso(id,id_usuario,recurso,alcance,id_sucursal,puede_consultar,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE
      VALUES(-93006,$1,'LIQUIDACIONES',$2,$3,$4,$5,$6)
      ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance=EXCLUDED.alcance,id_sucursal=EXCLUDED.id_sucursal,
      puede_consultar=EXCLUDED.puede_consultar,id_estado=EXCLUDED.id_estado`,[viewer.id,scope,site,consult,ctx.estado,ctx.actor]);
    await finance('PROPIO',null,false);
    await access('SEDE',ctx.sede);await claim(viewer);
    s=await read({fecha_referencia:'2027-02-01'});
    check('ficha_sede_aislada',s.total,1);
    check('ficha_sede_id',String(s.items[0].id),'-92003');
    check('ficha_sin_permiso_financiero',s.items[0].compensacion.estado,'DATOS_RESTRINGIDOS');
    check('ficha_sin_reglas_filtradas',s.items[0].compensacion.reglas_referencia.length,0);
    await finance('SEDE',otherSite,true);
    check('ficha_alcance_financiero_independiente',(await read({fecha_referencia:'2027-02-01'})).items[0].permisos_accion.puede_ver_compensacion,false);
    check('ficha_filtro_no_amplia_sede',(await read({fecha_referencia:'2027-02-01',id_sucursal:otherSite})).total,0);
    await access('PROPIO',null);
    s=await read({fecha_referencia:'2027-02-01'});
    check('ficha_propio_id',String(s.items[0].id),'-93001');
    check('ficha_propio_no_edita',s.items[0].permisos_accion.puede_editar_ficha,false);
    check('ficha_propio_no_crea',s.permisos_accion.puede_crear,false);
    await finance('PROPIO',null,true);
    check('ficha_financiero_propio',(await read({fecha_referencia:'2027-02-01'})).items[0].permisos_accion.puede_ver_compensacion,true);
    check('ficha_propio_id_ajeno',(await read({fecha_referencia:'2027-02-01',id:-92003})).total,0);
    await access('PROPIO',null,false);
    await c.query('SAVEPOINT forbidden_ficha');let denied=false;
    try{await read({fecha_referencia:'2027-02-01'});}catch(e){denied=e.message.includes('No tiene permiso');}
    await c.query('ROLLBACK TO SAVEPOINT forbidden_ficha');check('ficha_sin_permiso_rechazada',denied,true);
    await claim(null);
    await c.query('SAVEPOINT anon_ficha');denied=false;
    try{await read();}catch(e){denied=e.message.includes('sesion autenticada');}
    await c.query('ROLLBACK TO SAVEPOINT anon_ficha');check('ficha_sin_sesion_rechazada',denied,true);
  });
};
