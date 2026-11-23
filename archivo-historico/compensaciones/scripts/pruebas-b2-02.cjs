const regression=require('./pruebas-b02.cjs');
module.exports=async function test(client){
  const checks=[];
  const canonical=value=>Array.isArray(value)?value.map(canonical):value&&typeof value==='object'?Object.fromEntries(Object.keys(value).sort().map(k=>[k,canonical(value[k])])):value;
  const check=(name,actual,expected)=>{if(JSON.stringify(canonical(actual))!==JSON.stringify(canonical(expected)))throw new Error(`Caso ${name}: ${JSON.stringify(actual)} != ${JSON.stringify(expected)}`);checks.push({name,actual,expected});};
  const t=time=>`2027-02-01T${time}:00-05:00`;
  const states=async(entry,exit,minutes=0,state='COMPLETO',virtual=false,start=t('09:00'),end=t('18:00'))=>
    (await client.query('SELECT f_private_asistencia_estados_visualizacion($1::timestamptz,$2::timestamptz,$3::timestamptz,$4::timestamptz,$5::integer,$6::varchar,$7::boolean) AS v',[start,end,entry,exit,minutes,state,virtual])).rows[0].v;
  check('estados_a_tiempo',await states(t('09:04'),t('18:00')),{estado_entrada:'A_TIEMPO',estado_salida:'A_TIEMPO'});
  check('estados_tarde_anticipada',await states(t('09:09'),t('17:30'),9),{estado_entrada:'TARDE',estado_salida:'ANTICIPADA'});
  check('falta_entrada',await states(null,t('18:00'),0,'FALTA_ENTRADA'),{estado_entrada:'SIN_MARCACION',estado_salida:'A_TIEMPO'});
  check('falta_salida',await states(t('09:00'),null,0,'FALTA_SALIDA'),{estado_entrada:'A_TIEMPO',estado_salida:'SIN_MARCACION'});
  check('sin_programacion',await states(t('09:00'),t('18:00'),0,'COMPLETO',false,null,null),{estado_entrada:'SIN_HORARIO',estado_salida:'SIN_HORARIO'});
  check('sin_marcaciones',await states(null,null),{estado_entrada:'SIN_MARCACION',estado_salida:'SIN_MARCACION'});
  for(const state of ['JUSTIFICADO','VACACIONES','LICENCIA','DESCANSO','AUSENTE','PENDIENTE'])check(state,await states(null,null,0,state),{estado_entrada:state,estado_salida:state});
  check('virtual_no_marca',await states(null,null,0,'PENDIENTE',true),{estado_entrada:'NO_APLICA',estado_salida:'NO_APLICA'});
  check('timestamps_invertidos',await states(t('18:00'),t('09:00')),{estado_entrada:'DATOS_INCONSISTENTES',estado_salida:'DATOS_INCONSISTENTES'});
  check('salida_posterior_no_penaliza',await states(t('09:00'),t('21:00')),{estado_entrada:'A_TIEMPO',estado_salida:'A_TIEMPO'});
  check('cruce_medianoche',await states(t('22:00'),'2027-02-02T05:30:00-05:00',0,'COMPLETO',false,t('22:00'),'2027-02-02T06:00:00-05:00'),{estado_entrada:'A_TIEMPO',estado_salida:'ANTICIPADA'});
  const base=await regression(client,async(c,ctx)=>{
    const admin=(await c.query("SELECT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL AND (u.id_rol=1 OR u.flag_super_admin) ORDER BY u.id LIMIT 1")).rows[0];
    const viewer=(await c.query("SELECT u.id,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado WHERE UPPER(e.nombre)='ACTIVO' AND u.auth_user_id IS NOT NULL AND u.id_rol<>1 AND NOT COALESCE(u.flag_super_admin,false) AND u.id<>$1 AND NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador co WHERE co.id_usuario=u.id) ORDER BY u.id LIMIT 1",[ctx.actor])).rows[0];
    if(!admin||!viewer)throw new Error('Se requieren dos usuarios autenticables para pruebas');
    const claim=actor=>c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[actor?.auth_user_id||'']);
    const panel=async(extra={})=>{const params={fecha_desde:'2027-02-01',fecha_hasta:'2027-02-28',...extra};const keys=Object.keys(params);return (await c.query(`SELECT f_get_tb_asistencia_panel(${keys.map((k,i)=>`p_${k} := $${i+1}`).join(',')}) AS v`,Object.values(params))).rows[0].v;};
    await claim(admin);
    await c.query('UPDATE tb_compensacion_asignacion SET id_cargo=$1 WHERE id=-92004',[ctx.cargo]);
    await c.query(`UPDATE tb_asistencia_jornada SET id_carga=-92007,estado_dia='COMPLETO',
      entrada_programada='2027-02-01T09:00:00-05:00',salida_programada='2027-02-01T18:00:00-05:00',
      entrada_real='2027-02-01T09:30:00-05:00',salida_real='2027-02-01T17:30:00-05:00' WHERE id=-92198`);
    let s=await panel();
    check('panel_conserva_kpi',s.resumen.tardanzas,1);
    check('panel_estado_entrada',s.items[0].estado_entrada,'TARDE');
    check('panel_estado_salida',s.items[0].estado_salida,'ANTICIPADA');
    check('panel_archivo_vinculado',String(s.cabecera.archivo.id),'-92007');
    check('panel_no_ruta','ruta_archivo' in s.cabecera.archivo,false);
    check('panel_no_totales_globales','total_filas' in s.cabecera.archivo,false);
    check('panel_horario_unico',s.cabecera.horario_unico.codigo,'GENERAL_LUN_SAB_09_18');
    check('panel_tolerancia',s.cabecera.horario_unico.minutos_tolerancia,5);
    check('panel_refrigerio',s.cabecera.horario_unico.minutos_descanso,60);
    check('panel_pagina_fuera',(await panel({pagina:2})).cabecera.archivo.nombre_archivo,'TEST_B02.xlsx');
    check('panel_sin_items_fuera',(await panel({pagina:2})).items.length,0);
    const other=(await c.query('SELECT id FROM tb_sucursal WHERE id<>$1 ORDER BY id LIMIT 1',[ctx.sede])).rows[0]?.id;
    if(!other)throw new Error('Se requieren dos sedes');
    await c.query(`INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE
      VALUES(-94001,$1,'TEST_B2_02','Prueba','Prueba B2 segunda sede','2027-02-01',$2,$3)`,[viewer.id,ctx.estado,ctx.actor]);
    await c.query(`INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-94002,-94001,$1,$2,$3,-92001,'2027-02-01','2027-02-28',$4,$5)`,[ctx.cargo,other,ctx.part_am,ctx.estado,ctx.actor]);
    await c.query(`INSERT INTO tb_asistencia_carga(id,nombre_archivo,ruta_archivo,hash_archivo,fecha_desde,fecha_hasta,estado_carga,id_usuario,id_usuario_confirma,fecha_confirmacion) OVERRIDING SYSTEM VALUE
      VALUES(-94003,'TEST_ARCHIVO_OTRA_SEDE.xlsx','ficticia','TEST_HASH_B2_02','2027-02-01','2027-02-28','CONFIRMADA',$1,$1,now()+INTERVAL '1 second')`,[ctx.actor]);
    await c.query(`INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,id_carga,fecha,entrada_programada,salida_programada,entrada_real,salida_real,estado_dia,fuente,id_usuario) OVERRIDING SYSTEM VALUE
      VALUES(-94004,-94001,-94002,-94003,'2027-02-01','2027-02-01T08:00:00-05:00','2027-02-01T12:00:00-05:00','2027-02-01T08:00:00-05:00','2027-02-01T12:00:00-05:00','COMPLETO','HUELLERO',$1)`,[ctx.actor]);
    s=await panel();
    check('panel_horarios_mixtos',s.cabecera.horarios_mixtos,true);
    check('panel_no_horario_falso',s.cabecera.horario_unico,null);
    check('panel_multiples_archivos',s.cabecera.multiples_archivos,true);
    check('panel_archivo_mas_reciente',s.cabecera.archivo.nombre_archivo,'TEST_ARCHIVO_OTRA_SEDE.xlsx');
    check('panel_filtro_archivo',(await panel({id_colaborador:-92003})).cabecera.archivo.nombre_archivo,'TEST_B02.xlsx');
    check('panel_filtro_vacio',(await panel({busqueda:'NO_EXISTE_B2_02'})).cabecera.archivo,null);
    const access=(scope,site)=>c.query(`INSERT INTO tb_compensacion_acceso(id,id_usuario,recurso,alcance,id_sucursal,puede_consultar,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE
      VALUES(-94005,$1,'ASISTENCIA',$2,$3,true,$4,$5) ON CONFLICT(id_usuario,recurso) DO UPDATE
      SET alcance=EXCLUDED.alcance,id_sucursal=EXCLUDED.id_sucursal,puede_consultar=true,id_estado=EXCLUDED.id_estado`,[viewer.id,scope,site,ctx.estado,ctx.actor]);
    await access('SEDE',ctx.sede);await claim(viewer);s=await panel();
    check('panel_sede_solo_una',s.total,1);
    check('panel_sede_archivo_seguro',s.cabecera.archivo.nombre_archivo,'TEST_B02.xlsx');
    check('panel_sede_no_mixto',s.cabecera.horarios_mixtos,false);
    check('panel_sede_filtro_no_amplia',(await panel({id_sucursal:other})).total,0);
    await access('PROPIO',null);s=await panel();
    check('panel_propio_id',String(s.items[0].id_colaborador),'-94001');
    check('panel_propio_sin_archivo',s.cabecera.archivo,null);
    check('panel_propio_sin_cargas',s.cabecera.estado_archivo,'RESTRINGIDO_POR_ALCANCE');
    await claim(admin);
    await c.query("UPDATE tb_asistencia_carga SET estado_carga='VALIDADA' WHERE id=-94003");
    check('panel_no_archivo_sin_confirmar',(await panel({id_colaborador:-94001})).cabecera.archivo,null);
    await c.query('UPDATE tb_compensacion_asignacion SET id_cargo=$1 WHERE id=-94002',[ctx.virtual]);
    check('panel_virtual_no_aplica',(await panel({id_colaborador:-94001})).items[0].estado_entrada,'NO_APLICA');
    check('panel_virtual_sin_horario_exigible',(await panel({id_colaborador:-94001})).cabecera.horarios.length,0);
    await c.query('SAVEPOINT rango_b2');let denied=false;
    try{await panel({fecha_hasta:'2027-01-01'});}catch(e){denied=e.message.includes('anterior');}
    await c.query('ROLLBACK TO SAVEPOINT rango_b2');check('panel_rango_inverso',denied,true);
    await claim(null);await c.query('SAVEPOINT anon_b2');denied=false;
    try{await panel();}catch(e){denied=e.message.includes('sesion autenticada');}
    await c.query('ROLLBACK TO SAVEPOINT anon_b2');check('panel_sin_sesion',denied,true);
  });
  return [...base,...checks];
};
