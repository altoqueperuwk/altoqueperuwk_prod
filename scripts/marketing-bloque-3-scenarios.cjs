const assert=require('node:assert/strict'),crypto=require('node:crypto');
module.exports=async({c,val,claim,rpc,denied,clone,actors,actor,admin,other,date,month,tests,token,video,sent,recovered,returned,alertCase,alert,save,live,referral})=>{
 let period=await val('select id v from tb_compensacion_periodo where periodo=$1',[month]);
 if(!period){const seed=(await c.query('select * from tb_compensacion_periodo order by periodo desc limit 1')).rows[0];
  const end=await val("select ($1::date+interval '1 month - 1 day')::date::text v",[month]);
  period=(await clone('tb_compensacion_periodo',seed,{periodo:month,fecha_inicio:month,fecha_fin:end,estado_periodo:'ABIERTO'})).id;
 }
 await c.query("update tb_compensacion_periodo set estado_periodo='ABIERTO' where id=$1",[period]);
 const sim=async col=>val('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,col]);
 let own=await sim(actor.colaborador);assert.ok(own.detalles.some(x=>String(x.id_evento)===String(recovered.id)&&Number(x.importe)===5));
 assert.equal(own.detalles.filter(x=>String(x.id_evento)===String(sent.id)).length,1);
 const counterpart=await val('select coalesce(jsonb_agg(x),\'[]\') v from f_private_compensacion_marketing_descuentos($1,$2) x',[period,other.colaborador]);
 assert.ok(counterpart.some(x=>String(x.id_evento)===String(alertCase.id)&&Number(x.importe)===0.5));
 await c.query('savepoint reversal');await c.query("update tb_operacion_proceso set nombre_estado='PENDIENTE' where id=$1",[returned.id]);
 assert.equal(await val('select f_private_compensacion_marketing_evento_vigente($1) v',[recovered.id]),false);
 await c.query('savepoint changed_role');await c.query('update tb_usuario set id_rol=4 where id=$1',[actor.id]);
 assert.equal(await val('select f_private_compensacion_marketing_evento_vigente($1) v',[recovered.id]),false);
 await c.query('rollback to savepoint changed_role');await c.query('release savepoint changed_role');
 own=await sim(actor.colaborador);assert.ok(!own.detalles.some(x=>String(x.id_evento)===String(recovered.id)));assert.ok(JSON.stringify(own).includes('MARKETING_FUENTE_EN_REVISION'));
 await claim(actor);let panel=await rpc("select f_get_compensacion_marketing('RECUPERACION_CLIENTE',$1) v",[month]);assert.equal(panel.items.find(x=>String(x.id)===String(recovered.id)).estado_calculo,'EN_REVISION');
 await c.query('rollback to savepoint reversal');await c.query('release savepoint reversal');
 tests.push('Economia: video unico, recuperacion5 y contrapartida0.50 del mismo expediente; reversa retira fuente provisional y bloquea consolidacion');
 await claim(actor);const yt={...video,publicacion:'https://www.youtube.com/watch?v='+token,vistas:'10000'};await save('VIDEO_VIRAL',yt);
 await denied('select f_post_compensacion_marketing_captura($1,$2,$3,true,null) v',['VIDEO_VIRAL',{...yt,publicacion:'https://youtu.be/'+token},crypto.randomUUID()]);
 await claim(admin);const ann=await rpc("select f_post_compensacion_marketing_revision($1,'ANULADO',$2) v",[alertCase.id,'Correccion sintetica con ambas consecuencias']);assert.equal(ann.estado_evento,'ANULADO');
 assert.equal((await val('select coalesce(jsonb_agg(x),\'[]\') v from f_private_compensacion_marketing_descuentos($1,$2) x',[period,other.colaborador])).some(x=>String(x.id_evento)===String(alertCase.id)),false);
 tests.push('Publicacion canonical deduplica variantes YouTube; anulacion administrativa motivada elimina ambas consecuencias no consolidadas');
 // Consolidado: no modificar hechos ni snapshots, incluso al pagarse en partes.
 await c.query('savepoint consolidated');await c.query("update tb_compensacion_periodo set estado_periodo='CERRADO',fecha_aprobacion=now(),fecha_cierre=now() where id=$1",[period]);
 await denied("select f_post_compensacion_marketing_revision($1,'ANULADO',$2) v",[sent.id,'No modificar un periodo ya cerrado']);
 await c.query('rollback to savepoint consolidated');await c.query('release savepoint consolidated');
 // Cronologia laboral con snapshots reales; todos los hechos son sinteticos y se revierten.
 const asig=(await c.query('select * from tb_compensacion_asignacion where id_colaborador=$1 order by fecha_inicio desc,id desc limit 1',[actor.colaborador])).rows[0];
 await c.query('update tb_compensacion_asignacion set fecha_inicio=$1 where id=$2',[month,asig.id]);
 const sample=(await c.query('select * from tb_compensacion_evento where id=$1',[sent.id])).rows[0];
 const pt=(await c.query("select * from tb_compensacion_penalidad_tipo where codigo='MKT_UNIFORME' order by id desc limit 1")).rows[0];
 const type=await val("select id v from tb_compensacion_evento_tipo where categoria='PENALIDAD' order by id limit 1");
 const incident=async (day,state='APROBADO')=>clone('tb_compensacion_evento',sample,{id_tipo_evento:type,id_penalidad_tipo:pt.id,id_colaborador_beneficiario:null,id_colaborador_responsable:actor.colaborador,
  fecha_evento:month.slice(0,8)+day+'T15:00:00Z',periodo_imputacion:month,fuente:'MANUAL',clave_origen:token+crypto.randomUUID(),estado_evento:state,
  id_regla_aplicada:null,importe_aprobado:10,criterios_validacion_snapshot:{codigo_penalidad:pt.codigo,id_concepto_descuento:pt.id_concepto_descuento,importe_descuento:10},datos:{penalidad_tipo_snapshot:pt}});
 const first=await incident('01'),second=await incident('02'),sameDay=await incident('02');
 assert.equal(Number(await val('select f_private_compensacion_marketing_descuento_incidente($1) v',[first.id])),0);
 assert.equal(Number(await val('select f_private_compensacion_marketing_descuento_incidente($1) v',[second.id])),10);
 assert.equal(Number(await val('select f_private_compensacion_marketing_descuento_incidente($1) v',[sameDay.id])),0);
 assert.equal((await val('select f_private_compensacion_puntualidad_mes($1,$2) v',[month,actor.colaborador])).estado,'PERDIDO');
 await c.query("update tb_compensacion_evento set estado_evento='RECHAZADO' where id=$1",[first.id]);
 assert.equal(Number(await val('select f_private_compensacion_marketing_descuento_incidente($1) v',[second.id])),0);
 tests.push('Uniforme: primer hecho pierde bono sin multa; posterior10, mismo dia0 y orden cronologico independiente de aprobacion; rechazado no habilita multa');
 // Avisos y alcance: permiso temporal en fixtures, no altas de permisos reales al aplicar.
 const jefe=actors.find(x=>Number(x.id_rol)===3&&x.auth_user_id&&String(x.username)==='jefe_lince');assert.ok(jefe);
 const pm=await val("select id v from tb_permiso_menu where ruta='/compensaciones/otros-bonos/alerta_temprana' order by id limit 1");
 const existingPermission=await val('select id v from tb_permiso_usuario where id_usuario=$1 and id_permiso_menu=$2',[jefe.id,pm]);
 if(existingPermission)await c.query('update tb_permiso_usuario set id_estado=1 where id=$1',[existingPermission]);
 else {
  const seed=(await c.query('select * from tb_permiso_usuario where id_usuario=$1 order by id limit 1',[jefe.id])).rows[0];await clone('tb_permiso_usuario',seed,{id_permiso_menu:pm,id_estado:1});
 }
 await claim(actor);const fresh=await save('ALERTA_TEMPRANA',{...alert,conversacion:token+'-jefe'});await claim(jefe);
 const inbox=await rpc("select f_get_compensacion_marketing('ALERTA_TEMPRANA',$1) v",[month]);assert.equal(inbox.puede_registrar,false);assert.equal(inbox.es_revisor,true);
 assert.ok(inbox.items.some(x=>String(x.id)===String(fresh.id)&&x.aviso_fecha));
 await rpc("select f_post_compensacion_marketing_revision($1,'APROBADO',$2) v",[fresh.id,'Confirmado por Jefatura independiente de la sede']);
 await claim(actor);await denied('select f_post_compensacion_marketing_captura($1,$2,$3,true,null) v',['ALERTA_TEMPRANA',{...alert,conversacion:token+'-jefe',motivo_tipo:'ERROR_DATOS'},crypto.randomUUID()]);
 const atcPenalty=(await c.query("select * from tb_compensacion_penalidad_tipo where codigo='ATC_ABANDONO_CHAT' order by id desc limit 1")).rows[0];
 const covered=await clone('tb_compensacion_evento',sample,{id_tipo_evento:type,id_penalidad_tipo:atcPenalty.id,id_colaborador_beneficiario:null,id_colaborador_responsable:other.colaborador,
  fecha_evento:date+'T17:00:00Z',periodo_imputacion:month,fuente:'MANUAL',clave_origen:token+'-cubierta',estado_evento:'APROBADO',id_regla_aplicada:null,importe_aprobado:2,
  criterios_validacion_snapshot:{codigo_penalidad:atcPenalty.codigo,id_concepto_descuento:atcPenalty.id_concepto_descuento,importe_descuento:2},datos:{conversacion:token+'-jefe',penalidad_tipo_snapshot:atcPenalty}});
 assert.equal(await val('select f_private_compensacion_marketing_alerta_cubierta($1) v',[fresh.id]),true);
 assert.equal((await val('select coalesce(jsonb_agg(x),\'[]\') v from f_private_compensacion_marketing_descuentos($1,$2) x',[period,other.colaborador])).some(x=>String(x.id_evento)===String(fresh.id)),false);
 await c.query("update tb_compensacion_evento set criterios_validacion_snapshot=jsonb_set(criterios_validacion_snapshot,'{codigo_penalidad}','\"ATC_ERROR_DATOS\"') where id=$1",[covered.id]);
 assert.equal(await val('select f_private_compensacion_marketing_alerta_cubierta($1) v',[fresh.id]),false);
 await c.query("update tb_compensacion_evento set estado_evento='RECHAZADO' where id=$1",[covered.id]);
 await claim(jefe);
 await denied("select f_get_compensacion_marketing('VIDEO_VIRAL',$1) v",[month]);
 await claim(actor);await denied("select f_post_compensacion_marketing_revision($1,'APROBADO',$2) v",[fresh.id,'No aprobar el beneficio propio']);
 tests.push('Bandeja y aviso internos idempotentes; Jefe revisa alerta de su equipo con permiso exacto sin capturar ni abrir Videos; Marketing no se autoaprueba');
 tests.push('Hecho unico por conversacion/asesor/dia incluso al cambiar motivo; penalidad equivalente cubre contrapartida y una distinta no; cambio de rol no legitima fuente revertida');
 // Conceptos distintos pueden compartir la operacion; el mismo concepto no se repite.
 await claim(actor);const bank=(await c.query('select id,nombre from tb_banco where id_estado=1 order by id limit 1')).rows[0];
 await c.query("update tb_operacion_proceso set comision_servicio=1,comision_monto_extra_servicio=0,flag_derivado=false,nombre_banco_cliente=$2 where id=$1",[returned.id,bank.nombre]);
 await c.query('update tb_operacion_proceso set comision_servicio=2 where id_cliente=$1 and id<>$2',[returned.id_cliente,returned.id]);
 const recDni=await val('select dni_cliente v from tb_operacion_proceso where id=$1',[returned.id]);
 const reference=await rpc('select f_post_compensacion_referido_declaracion($1,$2,$3,$4,1000,$5) v',[recDni,token+' acumulado',crypto.randomUUID(),token+' recuperado',bank.id]);
 await claim(admin);await rpc('select f_post_compensacion_referido_validar($1,$2,$3,$4) v',[reference.id,returned.id,'https://example.com/conversacion/'+token,'Validacion sintetica de operacion al uno por ciento']);
 const accumulated=await sim(actor.colaborador);
 assert.ok(accumulated.detalles.some(x=>String(x.id_evento)===String(recovered.id)&&Number(x.importe)===5));
 assert.ok(accumulated.detalles.some(x=>x.concepto_codigo==='COMISION_REFERIDO'&&Number(x.importe)===4));
 tests.push('Recuperacion5 y Referido4 sobre la misma operacion valida de1000 al1porciento se acumulan sin duplicar el concepto');
 const liveCustomer=(await c.query('select * from tb_cliente where id=$1',[live.id])).rows[0];
 const liveOp=await clone('tb_operacion_proceso',returned,{id_cliente:live.id,dni_cliente:liveCustomer.numero_documento,nombre_cliente:liveCustomer.nombre,
  fecha_registro:liveCustomer.fecha_registro,fecha_pagado:liveCustomer.fecha_registro,fecha_deposito_cliente:liveCustomer.fecha_registro,
  nombre_estado:'PAGADO',comision_servicio:1,comision_monto_extra_servicio:0,flag_derivado:false,nombre_banco_cliente:bank.nombre});
 // Preservar microsegundos de PostgreSQL: Date de Node los trunca y puede anteponer el pago al alta.
 await c.query("update tb_operacion_proceso o set fecha_pagado=c.fecha_registro+interval '1 second' from tb_cliente c where o.id=$1 and c.id=o.id_cliente",[liveOp.id]);
 await claim(actor);const livePanel=await rpc('select f_get_compensacion_tiktok_clientes($1) v',[month]);
 assert.equal(livePanel.items.find(x=>String(x.id)===String(live.id)).estado,'BONO_HABILITADO');
 assert.equal(Number(livePanel.items.find(x=>String(x.id)===String(live.id)).ganancia),1);
 const liveRef=await rpc('select f_post_compensacion_referido_declaracion($1,$2,$3,$4,1000,$5) v',[liveCustomer.numero_documento,token+' LIVE referido',crypto.randomUUID(),liveCustomer.nombre,bank.id]);
 await claim(admin);await rpc('select f_post_compensacion_referido_validar($1,$2,$3,$4) v',[liveRef.id,liveOp.id,'https://example.com/live/'+token,'Validacion sintetica LIVE y Referido con atribuciones distintas']);
 const withLive=await sim(actor.colaborador);
 assert.equal(withLive.detalles.filter(x=>x.concepto_codigo==='COMISION_TIKTOK_LIVE'&&String(x.datos_origen?.id)===String(live.id)).length,1);
 assert.ok(withLive.detalles.some(x=>x.concepto_codigo==='COMISION_TIKTOK_LIVE'&&Number(x.importe)===1));
 assert.ok(withLive.detalles.some(x=>String(x.id_operacion)===String(liveOp.id)&&x.concepto_codigo==='COMISION_REFERIDO'&&Number(x.importe)===4));
 tests.push('LIVE: alta con evidencia mas pago final habilita1 automatico una sola vez y puede acumular Referido4 del mismo cliente');
};
