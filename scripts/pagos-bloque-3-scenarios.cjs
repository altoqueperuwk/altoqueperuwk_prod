const assert=require('node:assert/strict'),crypto=require('node:crypto');
module.exports=async({c,val,claim,rpc,denied,clone,actor,admin,other,date,tests,token})=>{
 const mes=await val("select (date_trunc('month',$1::date)-interval '1 month')::date::text v",[date]);
 const period=await val('select id v from tb_compensacion_periodo where periodo=$1',[mes]);assert.ok(period);
 await c.query("update tb_compensacion_periodo set estado_periodo='ABIERTO' where id=$1",[period]);
 const real=(await c.query('select * from tb_usuario where id=$1',[actor.id])).rows[0],adminSeed=(await c.query('select * from tb_usuario where id=$1',[admin.id])).rows[0];
 const user=await clone('tb_usuario',real,{username:token.toLowerCase(),email:token+'@example.test',auth_user_id:crypto.randomUUID()});
 const reviewer=await clone('tb_usuario',adminSeed,{username:token.toLowerCase()+'-rev',email:token+'-rev@example.test',auth_user_id:crypto.randomUUID()});
 const colSeed=(await c.query('select * from tb_compensacion_colaborador where id=$1',[actor.colaborador])).rows[0];
 const person=await clone('tb_compensacion_colaborador',colSeed,{id_usuario:user.id,numero_documento:String(94000000+crypto.randomInt(999999)),codigo_huellero:null,nombre_completo:token+' persona',fecha_ingreso:mes,fecha_cese:null});
 const userClaim={...user,colaborador:person.id};
 const asigSeed=(await c.query('select * from tb_compensacion_asignacion where id_colaborador=$1 and fecha_inicio<=$2 and (fecha_fin is null or fecha_fin>=$2) order by fecha_inicio desc,id desc limit 1',[actor.colaborador,date])).rows[0];
 // Matriz y vigencia historica sinteticas: el plan real no tiene por que haber estado publicado en octubre.
 const planSeed=(await c.query('select * from tb_compensacion_plan where id=$1',[asigSeed.id_plan])).rows[0];
 const plan=await clone('tb_compensacion_plan',planSeed,{codigo:'TEST_'+crypto.randomUUID().slice(0,8),nombre:token+' matriz'});
 const versionSeed=(await c.query("select * from tb_compensacion_plan_version where id_plan=$1 order by numero_version desc limit 1",[asigSeed.id_plan])).rows[0];assert.ok(versionSeed);
 const version=await clone('tb_compensacion_plan_version',versionSeed,{id_plan:plan.id,numero_version:1,estado_version:'PUBLICADA',fecha_inicio:mes,fecha_fin:null,fecha_publicacion:mes+'T00:00:00Z',id_usuario_publica:admin.id});
 for(const rule of (await c.query('select * from f_private_compensacion_reglas_fecha($1,$2)',[asigSeed.id_plan,date])).rows)await clone('tb_compensacion_regla',rule,{id_plan_version:version.id});
 for(const penalty of (await c.query('select * from f_private_compensacion_penalidades_fecha($1,$2)',[asigSeed.id_plan,date])).rows)await clone('tb_compensacion_penalidad_tipo',penalty,{id_plan_version:version.id});
 const assignment=await clone('tb_compensacion_asignacion',asigSeed,{id_colaborador:person.id,id_plan:plan.id,fecha_inicio:mes,fecha_fin:null});
 for(const permission of (await c.query('select * from tb_permiso_usuario where id_usuario=$1',[actor.id])).rows)await clone('tb_permiso_usuario',permission,{id_usuario:user.id});
 const customerSeed=(await c.query('select * from tb_cliente order by id desc limit 1')).rows[0];
 const customer=await clone('tb_cliente',customerSeed,{id_usuario:other.id,numero_documento:String(95000000+crypto.randomInt(999999)),nombre:token,fecha_registro:mes+'T13:00:00Z'});
 const sourceSeed=(await c.query("select * from tb_operacion_proceso where tipo_servicio='EFECTIVIZACION' and id_cliente is not null order by id desc limit 1")).rows[0];
 const source=await clone('tb_operacion_proceso',sourceSeed,{id_cliente:customer.id,dni_cliente:customer.numero_documento,nombre_cliente:token,id_usuario:other.id,id_usuario_gestor:user.id,
  id_operacion_padre:null,id_operacion_match:null,tipo_servicio:'EFECTIVIZACION',tipo_flujo_pago_deuda:null,ruta_origen:'bcp',ruta_destino:'bcp',nombre_estado:'PAGADO',
  fecha_registro:mes+'T14:00:00Z',fecha_pagado:mes+'T15:00:00Z',fecha_deposito_cliente:mes+'T14:00:00Z',monto_deposito_cliente:1000,monto_transferencia_cliente:988,
  codigo_operacion_deposito_cliente:token+'-REG',id_caja_cierre:null,id_caja_cierre_salida:null,id_caja_cierre_ingreso:null,fecha_caja_cierre:null});
 await claim(userClaim);
 const own=await rpc('select f_get_compensacion_clientes_nuevos($1,1,20,null,$2) v',[mes,customer.numero_documento]);assert.equal(own.items.length,1);
 assert.equal(own.items[0].estado,'BONO_HABILITADO');assert.equal(Number(own.items[0].ganancia),0.7);
 await denied('select f_get_compensacion_pagos_control($1,$2) v',[mes,actor.colaborador]);await denied('select f_post_compensacion_pagos_voucher_revisar(1,$1,$2) v',['VALIDADO',token]);
 let panel=await rpc('select f_get_compensacion_pagos_control($1) v',[mes]);assert.equal(Number(panel.resumen.operaciones),1);assert.equal(panel.items[0].cierre_estado,'POR_REVISAR');assert.equal(panel.items[0].voucher_estado,'SIN_ENTREGA');
 const voucherArgs=[source.id,'https://example.com/'+token,crypto.randomUUID()];
 const delivery=await rpc('select f_post_compensacion_pagos_voucher($1,$2,$3) v',voucherArgs);assert.equal(delivery.id,(await rpc('select f_post_compensacion_pagos_voucher($1,$2,$3) v',voucherArgs)).id);
 await denied('select f_post_compensacion_pagos_voucher($1,$2,$3) v',[source.id,'https://example.com/otro',crypto.randomUUID()]);
 await denied('select * from tb_compensacion_pagos_entrega limit 1');
 await denied('select f_private_compensacion_pagos_cuadro($1,$2,100) v',[period,person.id]);
 await denied('select f_private_compensacion_pagos_descuento_incidente(1) v');
 await claim(admin);await rpc("select f_post_compensacion_pagos_voucher_revisar($1,'OBSERVADO',$2) v",[delivery.id,'Sustento observado en prueba: '+token]);
 await claim(userClaim);const corrected=[source.id,'https://example.com/'+token+'-corregido',crypto.randomUUID()];
 assert.equal((await rpc('select f_post_compensacion_pagos_voucher($1,$2,$3) v',corrected)).estado,'PENDIENTE');
 assert.equal((await rpc('select f_post_compensacion_pagos_voucher($1,$2,$3) v',corrected)).id,delivery.id);
 assert.equal(Number(await val('select jsonb_array_length(historial) v from tb_compensacion_pagos_entrega where id=$1',[delivery.id])),2);
 await claim(admin);await rpc("select f_post_compensacion_pagos_voucher_revisar($1,'VALIDADO',$2) v",[delivery.id,'Evidencia de desarrollo validada: '+token]);
 await claim(userClaim);panel=await rpc('select f_get_compensacion_pagos_control($1) v',[mes]);assert.equal(panel.items[0].entrega_tardia,true);assert.equal(panel.items[0].voucher_estado,'VALIDADO');
 tests.push('Gestor recibe registro captado por ATC; panel propio, plazo de 48h, entrega idempotente, evidencia sin retrofecha, revision separada y tabla privada');
 // El cierre bancario real es la fuente. No se inventa un cierre de compensaciones.
 const caja=(await c.query('select * from tb_caja_operativa order by id desc limit 1')).rows[0];assert.ok(caja);
 const close=(await c.query(`insert into tb_caja_operativa_cierre(id_caja,id_empresa,id_empresa_cuenta_bancaria,id_estado,id_usuario,fecha_apertura,fecha_cierre)
 values($1,$2,$3,$4,$5,$6,$7) returning *`,[caja.id,caja.id_empresa,caja.id_empresa_cuenta_bancaria,caja.id_estado,user.id,mes+'T00:00:00Z',mes+'T16:00:00Z'])).rows[0];
 await c.query('update tb_operacion_proceso set id_caja_cierre=$1,fecha_caja_cierre=$2,id_empresa_salida=$4,id_empresa_cuenta_salida=$5 where id=$3',[close.id,mes+'T16:00:00Z',source.id,caja.id_empresa,caja.id_empresa_cuenta_bancaria]);
 const requestArgs=[mes,person.id,'SOLICITAR','https://example.com/'+token,'Solicito conciliacion bancaria del mes: '+token];
 const request=await rpc('select f_post_compensacion_pagos_cuadre($1,$2,$3,$4,$5) v',requestArgs);assert.equal(request.id,(await rpc('select f_post_compensacion_pagos_cuadre($1,$2,$3,$4,$5) v',requestArgs)).id);
 await denied('select f_post_compensacion_pagos_cuadre($1,$2,$3,$4,$5) v',[mes,person.id,'APROBAR',requestArgs[3],requestArgs[4]]);
 await claim(admin);await rpc('select f_post_compensacion_pagos_cuadre($1,$2,$3,$4,$5) v',[mes,person.id,'APROBAR',requestArgs[3],'Conciliacion bancaria comprobada independientemente: '+token]);
 assert.equal(Number(await val('select importe_aprobado v from tb_compensacion_evento where id=$1',[request.id])),75);
 let preview=await val('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,person.id]);
 assert.equal(preview.detalles.filter(x=>String(x.id_evento)===String(request.id)).length,1);
 assert.equal(preview.detalles.filter(x=>x.concepto_codigo==='COMISION_REGISTRO_EFECTIVIZACION').length,1);
 await c.query('savepoint reverted_source');await c.query("update tb_operacion_proceso set nombre_estado='ANULADO' where id=$1",[source.id]);
 preview=await val('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,person.id]);
 assert.ok(!preview.detalles.some(x=>String(x.id_evento)===String(request.id)));assert.ok(preview.bloqueos.some(x=>x.codigo==='PAGOS_FUENTE_EN_REVISION'));
 await claim(userClaim);assert.ok((await rpc("select f_get_compensacion_mis_bonos_descuentos_detalle($1,'SEGUIMIENTO','BONO_CUADRE_PERFECTO',1,100) v",[mes])).items.some(x=>x.importe==null&&x.estado==='EN_REVISION'));
 await c.query('rollback to savepoint reverted_source');await c.query('release savepoint reverted_source');
 tests.push('Cuadre requiere solicitud y conciliacion independiente, tarifa propia S/75; una linea mensual; reversa de fuente bloquea consolidacion y muestra En Revision');
 await c.query('savepoint labor');
 const penalties=(await c.query("select p.* from f_private_compensacion_penalidades_fecha($1,$2) p where p.id_cargo=$3 and p.codigo ~ '^PAG_.*_(UNIFORME|INDISCIPLINA)$'",[assignment.id_plan,mes,assignment.id_cargo])).rows;
 assert.equal(penalties.length,2);
 const incident=async(suffix,stamp)=>{const pt=penalties.find(p=>p.codigo.endsWith(suffix));assert.ok(pt);
  return val(`insert into tb_compensacion_evento(id_tipo_evento,id_penalidad_tipo,id_colaborador_responsable,fecha_evento,periodo_imputacion,fuente,clave_origen,descripcion,datos,evidencia,estado_evento,id_usuario_registra)
    select id,$1,$2,$3,$4,'MANUAL',$5::varchar,$5::text,jsonb_build_object('penalidad_tipo_snapshot',$6::jsonb),'[{"url":"https://example.com/evidence"}]','PENDIENTE',$7 from tb_compensacion_evento_tipo where codigo='REPORTE_PENALIDAD' returning id v`,
   [pt.id,person.id,stamp,mes,token+'-'+stamp,JSON.stringify(pt),reviewer.id]);};
 const first=await incident('UNIFORME',mes+'T14:00:00Z');
 await claim(userClaim);await rpc("select f_post_tb_compensacion_incidencia_descargo($1,'Descargo de desarrollo, sin sancion automatica','[]') v",[first]);
 await claim(admin);await rpc("select f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','Hecho confirmado sin descuento inicial') v",[first]);
 assert.equal(Number(await val('select importe_aprobado v from tb_compensacion_evento where id=$1',[first])),0);
 const later=await incident('INDISCIPLINA',mes.slice(0,8)+'02T15:00:00Z');
 await claim(userClaim);await rpc("select f_post_tb_compensacion_incidencia_descargo($1,'Segundo descargo de prueba para revision','[]') v",[later]);
 await claim(admin);await rpc("select f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','Hecho posterior a perdida de bono confirmado') v",[later]);
 assert.equal(Number(await val('select importe_aprobado v from tb_compensacion_evento where id=$1',[later])),40);
 await c.query('rollback to savepoint labor');await c.query('release savepoint labor');
 tests.push('Uniforme/indisciplina: primer hecho cero y perdida de bono, hecho posterior cobra PT; descargo propio y revision administrativa independientes');
 await c.query('savepoint financial_controls');
 const financial=(await c.query("select p.* from f_private_compensacion_penalidades_fecha($1,$2) p where p.id_cargo=$3 and p.codigo ~ '^PAG_.*_(ERROR_CUADRO|ERROR_PAGO_CRITICO|CIERRE_INCOMPLETO)$'",[assignment.id_plan,mes,assignment.id_cargo])).rows;
 const controlIncident=async(suffix,n,extra={})=>{const pt=financial.find(p=>p.codigo.endsWith(suffix));assert.ok(pt,suffix);
  const id=await val(`insert into tb_compensacion_evento(id_tipo_evento,id_penalidad_tipo,id_colaborador_responsable,fecha_evento,periodo_imputacion,fuente,clave_origen,descripcion,datos,evidencia,estado_evento,id_usuario_registra)
   select id,$1,$2,$3,$4,'MANUAL',$5::varchar,$5::text,$6::jsonb,'[{"url":"https://example.com/evidence"}]','PENDIENTE',$7 from tb_compensacion_evento_tipo where codigo='REPORTE_PENALIDAD' returning id v`,
   [pt.id,person.id,mes.slice(0,8)+String(n+3).padStart(2,'0')+'T14:00:00Z',mes,token+'-'+suffix+n,JSON.stringify({penalidad_tipo_snapshot:pt,...extra}),reviewer.id]);
  if(suffix!=='ERROR_CUADRO')await c.query("insert into tb_compensacion_evento_referencia(id_evento,tipo_referencia,id_operacion) values($1,'OPERACION',$2)",[id,source.id]);
  if(pt.requiere_respuesta){await claim(userClaim);await rpc("select f_post_tb_compensacion_incidencia_descargo($1,'Sustento de prueba previo a revision','[]') v",[id]);}
  await claim(admin);return {id,pt};};
 const timely=await controlIncident('CIERRE_INCOMPLETO',0);
 await denied("select f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','No debe sancionar un cierre puntual') v",[timely.id]);
 for(const [n,loss] of [[0,10],[1,100]]){
  const critical=await controlIncident('ERROR_PAGO_CRITICO',n,{monto_perdido:loss,cuotas:1});
  await rpc("select f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','Perdida real verificada de forma independiente') v",[critical.id]);
  assert.equal(Number(await val('select importe_aprobado v from tb_compensacion_evento where id=$1',[critical.id])),Math.max(Number(critical.pt.monto_referencia),loss));
  // Cada perdida es un caso aislado: evita que la prueba duplique una operacion real.
  await c.query('delete from tb_compensacion_evento_revision where id_evento=$1',[critical.id]);
  await c.query('delete from tb_compensacion_evento_referencia where id_evento=$1',[critical.id]);
  await c.query('delete from tb_compensacion_evento where id=$1',[critical.id]);
 }
 for(const [n,rate] of [[0,30],[1,60],[2,90],[3,90]]){
  const quadro=await controlIncident('ERROR_CUADRO',n);
  await rpc("select f_post_tb_compensacion_incidencia_resolver($1,'APROBADO','Error de cuadro verificado administrativamente') v",[quadro.id]);
  const lines=(await c.query('select x v from f_private_compensacion_pagos_cuadro($1,$2,100) x',[period,person.id])).rows;
  assert.equal(lines.length,1);assert.equal(Number(lines[0].v.importe),rate);
 }
 await c.query('rollback to savepoint financial_controls');await c.query('release savepoint financial_controls');
 tests.push('Cierre puntual no sancionado; error critico cobra perdida sustentada con minimo PT; cuadro mensual una linea con tramos30/60/90 y tope90');
 // Jornadas sinteticas completas permiten probar la cadena financiera con RPC reales.
 await c.query(`insert into tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario,entrada_programada,entrada_real,salida_programada,salida_real)
 select $1,$2,d::date,'COMPLETO','MANUAL',$3,(d::date+time '09:00') at time zone 'America/Lima',(d::date+time '09:00') at time zone 'America/Lima',
 (d::date+time '18:00') at time zone 'America/Lima',(d::date+time '18:00') at time zone 'America/Lima'
 from generate_series($4::date,($4::date+interval '1 month - 1 day')::date,interval '1 day') d
 cross join lateral public.f_private_compensacion_jornada_fecha($5,d::date) h
 where extract(isodow from d)::smallint=any(h.dias_semana) and not(d::date=any(public.f_private_compensacion_calendario_asignacion($2,d::date)))`,[person.id,assignment.id,admin.id,mes,assignment.id_jornada]);
 await claim(admin);preview=await val('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,person.id]);
 assert.equal(preview.puede_calcular,true,JSON.stringify(preview.bloqueos));
 const calculated=await rpc('select f_post_tb_compensacion_liquidacion_calcular($1,$2,$3) v',[period,person.id,token]);const liq=calculated.id??calculated.id_liquidacion;assert.ok(liq);
 await denied('select f_patch_tb_compensacion_liquidacion_aprobar($1,$2) v',[liq,token]);
 await c.query('savepoint outdated');await c.query("update tb_operacion_proceso set nombre_estado='ANULADO' where id=$1",[source.id]);await claim(reviewer);
 await denied('select f_patch_tb_compensacion_liquidacion_aprobar($1,$2) v',[liq,token]);await c.query('rollback to savepoint outdated');await c.query('release savepoint outdated');
 await claim(reviewer);await rpc('select f_patch_tb_compensacion_liquidacion_aprobar($1,$2) v',[liq,token]);
 await claim(userClaim);const dashboard=()=>rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[mes]);
 assert.equal((await dashboard()).seguimiento_consolidado,true);
 const detail=()=>rpc("select f_get_compensacion_mis_bonos_descuentos_detalle($1,'LIQUIDADO','BONO_CUADRE_PERFECTO',1,100) v",[mes]);
 const frozen=await detail();await c.query("update tb_operacion_proceso set nombre_estado='ANULADO' where id=$1",[source.id]);assert.deepEqual(await detail(),frozen);
 await claim(reviewer);await rpc("select f_post_tb_compensacion_pago($1,'TOTAL',1,now(),$2,'PRUEBA_ROLLBACK',null,'Solo fixture') v",[liq,token+'-P1']);
 await claim(userClaim);assert.equal((await dashboard()).estado_liquidacion,'PAGO_PARCIAL');
 const balance=await val('select total_pagar-total_pagado v from tb_compensacion_liquidacion where id=$1',[liq]);
 await claim(reviewer);await rpc("select f_post_tb_compensacion_pago($1,'TOTAL',$2,now(),$3,'PRUEBA_ROLLBACK',null,'Solo fixture') v",[liq,balance,token+'-P2']);
 await claim(userClaim);assert.equal((await dashboard()).estado_liquidacion,'PAGADA');
 const pago=await val('select id v from tb_compensacion_pago where id_liquidacion=$1 and referencia=$2',[liq,token+'-P2']);
 await denied("select f_post_tb_compensacion_pago_reversar($1,$2,'No autorizado') v",[pago,token+'-REV']);
 await claim(reviewer);await rpc("select f_post_tb_compensacion_pago_reversar($1,$2,'Reversa sintetica de desarrollo') v",[pago,token+'-REV']);
 await claim(userClaim);assert.equal((await dashboard()).estado_liquidacion,'PAGO_PARCIAL');assert.deepEqual((await detail()).items.map(x=>[x.id,x.importe]),frozen.items.map(x=>[x.id,x.importe]));
 tests.push('Calculo real, calculo obsoleto denegado, aprobador distinto, snapshot inmutable, pago parcial/total y reversa autorizada sin reescribir bonos liquidados');
 return {userId:user.id,deliveryId:delivery.id};
};
