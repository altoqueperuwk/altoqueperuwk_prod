module.exports=async(c,hooks={})=>{
 const checks=[];const check=(name,value)=>{if(!value)throw Error('Caso fallido: '+name);checks.push(name);};
 const fail=async(name,callback,pattern)=>{await c.query('SAVEPOINT denied08');let rejected=false;let cause='No rechazado';try{await callback();}catch(e){cause=e.message;rejected=!pattern||pattern.test(e.message);}await c.query('ROLLBACK TO SAVEPOINT denied08');if(!rejected)throw Error('Caso fallido: '+name+'; '+cause);check(name,rejected);};
 await c.query('SAVEPOINT fixtures08');
 try{
  const writer=(await c.query("SELECT id,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND(id_rol=1 OR flag_super_admin) ORDER BY id LIMIT 1")).rows[0];
  const reviewer=(await c.query('SELECT id,auth_user_id FROM tb_usuario WHERE auth_user_id IS NOT NULL AND id<>$1 ORDER BY id LIMIT 1',[writer.id])).rows[0];
  const ctx=(await c.query(`SELECT
   (SELECT id FROM tb_usuario u WHERE NOT EXISTS(SELECT 1 FROM tb_compensacion_colaborador co WHERE co.id_usuario=u.id) ORDER BY id LIMIT 1) AS persona,
   (SELECT id FROM tb_estado WHERE upper(nombre)='ACTIVO' ORDER BY id LIMIT 1) AS estado,
   (SELECT id FROM tb_sucursal ORDER BY id LIMIT 1) AS sede,
   (SELECT id FROM tb_compensacion_cargo WHERE codigo='JEFE_TIENDA') AS cargo,
   (SELECT id FROM tb_compensacion_jornada WHERE codigo='GENERAL_LUN_SAB_09_18') AS jornada,
   (SELECT id FROM tb_compensacion_concepto WHERE codigo='BONO_META_SEDE') AS concepto,
   (SELECT id FROM tb_compensacion_evento_tipo WHERE codigo='META_SEDE_SAFETYPAY') AS tipo`)).rows[0];
  if(Object.values(ctx).some(x=>x==null)||!reviewer)throw Error('Faltan catalogos/cuentas de prueba');
  // Revisor independiente habilitado solo dentro del SAVEPOINT de fixtures.
  // Los permisos operativos actuales ya no se deducen de tb_compensacion_acceso.
  await c.query('UPDATE tb_usuario SET flag_super_admin=true WHERE id=$1',[reviewer.id]);
  const claim=user=>c.query("SELECT set_config('request.jwt.claim.sub',$1,true)",[user.auth_user_id]);await claim(writer);
  await c.query("UPDATE tb_compensacion_plan SET codigo='TEST_GENERAL_08_SUSPENDIDO' WHERE codigo='PLAN_COMPENSACIONES_GENERAL'");
  await c.query("INSERT INTO tb_compensacion_plan(id,codigo,nombre,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-204001,'PLAN_COMPENSACIONES_GENERAL','Plan ficticio 08',$1,$2)",[ctx.estado,writer.id]);
  await c.query("INSERT INTO tb_compensacion_plan_version(id,id_plan,numero_version,fecha_inicio,estado_version,fecha_publicacion,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-204002,-204001,1,'2000-01-01','PUBLICADA',now(),$1)",[writer.id]);
  await c.query("INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,id_cargo,tipo_calculo,monto,configuracion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-204003,-204002,$1,$2,'FIJO',200,'{\"umbral_porcentaje\":100,\"cuotas_calidad\":{\"lince\":{\"mensajes\":300,\"respuestas\":150}}}',$3,$4)",[ctx.concepto,ctx.cargo,ctx.estado,writer.id]);
  await c.query("INSERT INTO tb_compensacion_meta_sede(id,id_plan_version,id_sucursal,codigo_indicador,periodo,valor_meta,unidad,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-204004,-204002,$1,'SAFETYPAY_MONTO','2028-02-01',1000,'MONTO',$2,$3)",[ctx.sede,ctx.estado,writer.id]);
  const prep=async()=>(await c.query('SELECT f_post_compensacion_configuracion_preparar() AS v')).rows[0].v;
  const first=await prep();check('preparar_copia_sin_publicar',first.creada===true);
  const second=await prep();check('preparar_idempotente',second.creada===false&&first.id_configuracion===second.id_configuracion);
  check('copia_reglas_condiciones',Number((await c.query('SELECT monto FROM tb_compensacion_regla WHERE id_plan_version=$1',[first.id_configuracion])).rows[0].monto)===200);
  check('copia_metas',Number((await c.query('SELECT valor_meta FROM tb_compensacion_meta_sede WHERE id_plan_version=$1',[first.id_configuracion])).rows[0].valor_meta)===1000);
  check('preparar_no_activa_tarifas',Number((await c.query('SELECT count(*) AS n FROM tb_compensacion_configuracion_efectiva WHERE id_plan=-204001')).rows[0].n)===0);
  const copiedRule=(await c.query('SELECT id FROM tb_compensacion_regla WHERE id_plan_version=$1',[first.id_configuracion])).rows[0].id;
  await c.query('SAVEPOINT guardar08');
  await c.query('SELECT f_post_compensacion_configuracion_guardar($1,$2::jsonb)',[first.id_configuracion,JSON.stringify([{tipo:'REGLA',id:copiedRule,anterior:'200',valor:'250'}])]);
  check('preparacion_permite_guardado_simple',Number((await c.query('SELECT count(*) AS n FROM tb_compensacion_configuracion_efectiva WHERE id_plan=-204001')).rows[0].n)===1);
  await c.query('ROLLBACK TO SAVEPOINT guardar08');
  await c.query("INSERT INTO tb_compensacion_colaborador(id,id_usuario,numero_documento,nombres,nombre_completo,fecha_ingreso,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-204005,$1,'TEST_CONFIG08','Prueba','Jefe ficticio 08','2028-02-01',$2,$3)",[ctx.persona,ctx.estado,writer.id]);
  await c.query("INSERT INTO tb_compensacion_asignacion(id,id_colaborador,id_cargo,id_sucursal,id_jornada,id_plan,fecha_inicio,fecha_fin,id_estado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-204006,-204005,$1,$2,$3,-204001,'2028-02-01','2028-02-29',$4,$5)",[ctx.cargo,ctx.sede,ctx.jornada,ctx.estado,writer.id]);
  await c.query("INSERT INTO tb_operacion_proceso(id,tipo_servicio,ruta_destino,nombre_estado,monto_deposito_cliente,fecha_pagado,id_usuario) OVERRIDING SYSTEM VALUE VALUES(-204007,'EFECTIVIZACION','safetypay','PAGADO',999,'2028-02-10 12:00-05',$1)",[ctx.persona]);
  await c.query("INSERT INTO tb_compensacion_acceso(id,id_usuario,recurso,alcance,puede_consultar,puede_aprobar,puede_revisar,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-204008,$1,'EVIDENCIAS','GLOBAL',true,true,true,$2,$3) ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='GLOBAL',id_sucursal=NULL,puede_aprobar=true,puede_revisar=true,id_estado=EXCLUDED.id_estado",[reviewer.id,ctx.estado,writer.id]);
  const create=async(evidence=true)=>{await claim(writer);const id=(await c.query("SELECT f_post_tb_compensacion_evento(p_id_tipo_evento:=$1,p_fecha_evento:='2028-02-10 09:00-05'::timestamptz,p_id_colaborador_beneficiario:=-204005,p_evidencia:=$2::jsonb) AS v",[ctx.tipo,JSON.stringify(evidence?[{tipo:'ENLACE',url:'https://example.com/fixture-08'}]:[])])).rows[0].v.id;await c.query("UPDATE tb_compensacion_evento SET estado_evento='PENDIENTE' WHERE id=$1",[id]);return id;};
  const id=await create();
  const approve=(target=id,comment='Ausencia de descuido de chats verificada con evidencia',flags=[false,false,true])=>c.query('SELECT f_post_compensacion_meta_jefatura_resolver($1,$2,$3,$4,$5) AS v',[target,comment,...flags]);
  await fail('jefatura_no_autoaprueba',()=>approve());
  await claim(reviewer);await fail('jefatura_no_meta_99_9',()=>approve(),/no alcanzo/);
  await c.query('UPDATE tb_operacion_proceso SET monto_deposito_cliente=1000 WHERE id=-204007');
  await fail('jefatura_no_omite_confirmacion_chats',()=>approve(id,'Revisado',[true,true,false]),/descuido de chats/);
  if(hooks.beforeApproval) checks.push(...await hooks.beforeApproval(c,{ctx,id,approve}));
  await fail('jefatura_no_omite_comentario',()=>approve(id,''),/Confirma/);
  await fail('rpc_general_no_evade_revision',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','Revisado')",[id]),/Confirma/);
  const missing=await create(false);await claim(reviewer);await fail('jefatura_requiere_sustento',()=>approve(missing),/Confirma/);
  const result=(await approve()).rows[0].v;check('jefatura_meta_cumplida_paga_fijo',Number(result.importe_aprobado)===200);
  if(hooks.afterApproval) checks.push(...await hooks.afterApproval(c,{ctx}));
  const snap=(await c.query('SELECT criterios_validacion_snapshot AS v FROM tb_compensacion_evento WHERE id=$1',[id])).rows[0].v;
  check('jefatura_captura_meta_aprobada',Number(snap.meta_sede_aprobacion.acumulado)===1000);
  check('jefatura_captura_revisor',String(snap.revision_meta_jefatura.id_usuario)===String(reviewer.id));
  check('jefatura_conserva_snapshot_historico_sin_aplicar_cuotas',snap.regla_registro.configuracion.cuotas_calidad.lince.mensajes===300);
  check('jefatura_revision_solo_chats',snap.revision_meta_jefatura.politica==='META_100_CHATS_V2'&&!('cuotas_cumplidas' in snap.revision_meta_jefatura)&&!('calidad_cumplida' in snap.revision_meta_jefatura));
  const duplicate=await create();await claim(reviewer);await fail('jefatura_un_bono_por_mes',()=>approve(duplicate),/ya fue aprobado/);
  await fail('jefatura_no_multiplica_cantidad',()=>c.query("SELECT f_post_tb_compensacion_evento_resolver($1,'APROBADO','Revisado',p_cantidad:=2)",[duplicate]),/mensual fijo/);
  if(hooks.afterMetaChecks) {
    checks.push(...await hooks.afterMetaChecks(c,{ctx,id}));
    return checks;
  }
  await claim(writer);
  await c.query("UPDATE tb_compensacion_evento SET estado_evento='RECHAZADO' WHERE id=ANY($1::bigint[])",[[missing,duplicate]]);
  await c.query("INSERT INTO tb_compensacion_periodo(id,periodo,nombre,fecha_inicio,fecha_fin,id_usuario_abre) OVERRIDING SYSTEM VALUE VALUES(-204009,'2028-02-01','Periodo ficticio integral 08','2028-02-01','2028-02-29',$1)",[writer.id]);
  await c.query("INSERT INTO tb_compensacion_regla(id,id_plan_version,id_concepto,tipo_calculo,monto,configuracion,id_estado,id_usuario) OVERRIDING SYSTEM VALUE SELECT -204010,-204002,id,'FIJO',1500,'{\"metodo_prorrateo\":\"DIAS_LABORABLES\"}',$1,$2 FROM tb_compensacion_concepto WHERE codigo='SUELDO_BASE'",[ctx.estado,writer.id]);
  await c.query(`INSERT INTO tb_asistencia_jornada(id,id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario)
    OVERRIDING SYSTEM VALUE SELECT -205000-row_number() OVER(ORDER BY d),-204005,-204006,d::date,'COMPLETO','MANUAL',$1
    FROM generate_series('2028-02-01'::timestamp,'2028-02-29'::timestamp,interval '1 day') d WHERE extract(isodow FROM d)<7`,[writer.id]);
  const liquidation=(await c.query("SELECT f_post_tb_compensacion_liquidacion_calcular(-204009,-204005,'Prueba integral ficticia') AS v")).rows[0].v;
  check('integral_liquidacion_persiste_bono',Number(liquidation.total_bonos)===200);
  const persisted=()=>c.query("SELECT datos_origen_snapshot,importe FROM tb_compensacion_liquidacion_detalle WHERE id_liquidacion=$1 AND concepto_codigo_snapshot='BONO_META_SEDE'",[liquidation.id]);
  check('integral_detalle_monetario',Number((await persisted()).rows[0].importe)===200);
  if(hooks.afterCalculation) checks.push(...await hooks.afterCalculation(c,{ctx,id,liquidation}));
  await c.query('UPDATE tb_compensacion_meta_sede SET valor_meta=2000 WHERE id=-204004');
  check('integral_meta_capturada_no_cambia',Number((await c.query('SELECT criterios_validacion_snapshot AS v FROM tb_compensacion_evento WHERE id=$1',[id])).rows[0].v.meta_sede_aprobacion.valor_meta)===1000);
  await fail('integral_maker_checker_liquidacion',()=>c.query("SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'Prueba')",[liquidation.id]),/calculo/);
  await c.query("INSERT INTO tb_compensacion_acceso(id,id_usuario,recurso,alcance,puede_consultar,puede_aprobar,puede_revisar,id_estado,id_usuario_registra) OVERRIDING SYSTEM VALUE VALUES(-204011,$1,'LIQUIDACIONES','GLOBAL',true,true,true,$2,$3) ON CONFLICT(id_usuario,recurso) DO UPDATE SET alcance='GLOBAL',id_sucursal=NULL,puede_aprobar=true,puede_revisar=true,id_estado=EXCLUDED.id_estado",[reviewer.id,ctx.estado,writer.id]);
  await claim(reviewer);
  await c.query("SELECT f_patch_tb_compensacion_liquidacion_aprobar($1,'Prueba integral')",[liquidation.id]);
  await claim(writer);
  await c.query("SELECT f_post_tb_compensacion_pago($1,'TOTAL',$2,transaction_timestamp() - interval '1 second','TEST_INTEGRAL_08','EFECTIVO')",[liquidation.id,liquidation.total_pagar]);
  check('integral_pago_registrado',(await c.query('SELECT estado_liquidacion FROM tb_compensacion_liquidacion WHERE id=$1',[liquidation.id])).rows[0].estado_liquidacion==='PAGADA');
  if(hooks.afterPayment) checks.push(...await hooks.afterPayment(c,{liquidation,writer,reviewer,ctx}));
  await claim({auth_user_id:'00000000-0000-0000-0000-000000000000'});await fail('preparar_sin_identidad_denegado',()=>prep());
  return checks;
 }finally{await c.query('ROLLBACK TO SAVEPOINT fixtures08');}
};
