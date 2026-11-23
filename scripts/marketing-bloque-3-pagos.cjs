const assert=require('node:assert/strict'),crypto=require('node:crypto');
module.exports=async({c,val,claim,rpc,denied,clone,actor,admin,other,date,tests,token})=>{
 const mes=await val("select (date_trunc('month',$1::date)-interval '1 month')::date::text v",[date]);
 const period=await val('select id v from tb_compensacion_periodo where periodo=$1',[mes]);assert.ok(period);
 await c.query("update tb_compensacion_periodo set estado_periodo='ABIERTO' where id=$1",[period]);
 const userSeed=(await c.query('select * from tb_usuario where id=$1',[actor.id])).rows[0];
 const user=await clone('tb_usuario',userSeed,{username:token.toLowerCase()+'-fin',email:token+'-fin@example.test',auth_user_id:crypto.randomUUID()});
 const adminSeed=(await c.query('select * from tb_usuario where id=$1',[admin.id])).rows[0];
 const reviewer=await clone('tb_usuario',adminSeed,{username:token.toLowerCase()+'-rev',email:token+'-rev@example.test',auth_user_id:crypto.randomUUID()});
 const colSeed=(await c.query('select * from tb_compensacion_colaborador where id=$1',[actor.colaborador])).rows[0];
 const col=await clone('tb_compensacion_colaborador',colSeed,{id_usuario:user.id,numero_documento:String(93000000+crypto.randomInt(999999)),codigo_huellero:null,nombre_completo:token+' finanzas',fecha_ingreso:mes,fecha_cese:null});
 const identity={...user,colaborador:col.id};
 const asigSeed=(await c.query('select * from tb_compensacion_asignacion where id_colaborador=$1 order by fecha_inicio desc,id desc limit 1',[actor.colaborador])).rows[0];
 const planSeed=(await c.query('select * from tb_compensacion_plan where id=$1',[asigSeed.id_plan])).rows[0];
 const plan=await clone('tb_compensacion_plan',planSeed,{codigo:'TEST_'+crypto.randomUUID().slice(0,8),nombre:token+' matriz'});
 const verSeed=(await c.query('select * from tb_compensacion_plan_version where id_plan=$1 order by numero_version desc limit 1',[asigSeed.id_plan])).rows[0];
 const version=await clone('tb_compensacion_plan_version',verSeed,{id_plan:plan.id,numero_version:1,estado_version:'PUBLICADA',fecha_inicio:mes,fecha_fin:null,fecha_publicacion:mes+'T00:00:00Z',id_usuario_publica:admin.id});
 for(const r of (await c.query('select * from f_private_compensacion_reglas_fecha($1,$2)',[asigSeed.id_plan,date])).rows)await clone('tb_compensacion_regla',r,{id_plan_version:version.id});
 for(const p of (await c.query('select * from f_private_compensacion_penalidades_fecha($1,$2)',[asigSeed.id_plan,date])).rows)await clone('tb_compensacion_penalidad_tipo',p,{id_plan_version:version.id});
 const assignment=await clone('tb_compensacion_asignacion',asigSeed,{id_colaborador:col.id,id_plan:plan.id,fecha_inicio:mes,fecha_fin:null});
 for(const p of (await c.query('select * from tb_permiso_usuario where id_usuario=$1',[actor.id])).rows)await clone('tb_permiso_usuario',p,{id_usuario:user.id});
 const customerSeed=(await c.query('select * from tb_cliente order by id desc limit 1')).rows[0],dni=String(92000000+crypto.randomInt(999999));
 const customer=await clone('tb_cliente',customerSeed,{id_usuario:other.id,numero_documento:dni,nombre:token+' antiguo',fecha_registro:new Date(new Date(mes+'T12:00:00Z').getTime()-120*86400000).toISOString()});
 const sourceSeed=(await c.query("select * from tb_operacion_proceso where tipo_servicio='EFECTIVIZACION' and id_cliente is not null order by id desc limit 1")).rows[0];
 const paid=mes.slice(0,8)+'15T15:00:00Z',old=new Date(new Date(paid).getTime()-61*86400000).toISOString();
 const base={id_cliente:customer.id,dni_cliente:dni,nombre_cliente:customer.nombre,id_usuario:other.id,id_usuario_gestor:other.id,tipo_servicio:'EFECTIVIZACION',tipo_flujo_pago_deuda:null,id_operacion_padre:null,id_operacion_match:null,ruta_origen:'bcp',ruta_destino:'bcp',nombre_estado:'PAGADO',monto_deposito_cliente:1000,monto_transferencia_cliente:990,id_caja_cierre:null,id_caja_cierre_salida:null,id_caja_cierre_ingreso:null,fecha_caja_cierre:null};
 await clone('tb_operacion_proceso',sourceSeed,{...base,fecha_registro:old,fecha_pagado:old});
 const source=await clone('tb_operacion_proceso',sourceSeed,{...base,fecha_registro:paid,fecha_pagado:paid,codigo_operacion_deposito_cliente:token+'-RET'});
 await claim(identity);const camp=await rpc('select f_post_compensacion_marketing_campana($1,$2) v',[{nombre:token+' historica',descripcion:'Campana de fixture historico con rollback',canal:'TIKTOK',fecha_inicio:mes,evidencia:''},crypto.randomUUID()]);
 await c.query('update tb_compensacion_marketing_campana set fecha_registro=$1 where id=$2',[mes+'T12:00:00Z',camp.id]);
 const recovery=await rpc('select f_post_compensacion_marketing_captura($1,$2,$3,true,null) v',['RECUPERACION_CLIENTE',{titulo:token+' retorno',descripcion:'Atribucion y retorno historicos sinteticos',fecha:mes.slice(0,8)+'15',campana_id:String(camp.id),dni,operacion_id:String(source.id),evidencia:'https://example.com/'+token},crypto.randomUUID()]);
 await claim(admin);await rpc("select f_post_compensacion_marketing_revision($1,'APROBADO',$2) v",[recovery.id,'Retorno y atribucion comprobados en fixture']);
 await c.query(`insert into tb_asistencia_jornada(id_colaborador,id_asignacion,fecha,estado_dia,fuente,id_usuario,entrada_programada,entrada_real,salida_programada,salida_real)
 select $1,$2,d::date,'COMPLETO','MANUAL',$3,(d::date+time '09:00') at time zone 'America/Lima',(d::date+time '09:00') at time zone 'America/Lima',
 (d::date+time '18:00') at time zone 'America/Lima',(d::date+time '18:00') at time zone 'America/Lima'
 from generate_series($4::date,($4::date+interval '1 month - 1 day')::date,interval '1 day') d
 cross join lateral f_private_compensacion_jornada_fecha($5,d::date) h where extract(isodow from d)::smallint=any(h.dias_semana)
 and not(d::date=any(f_private_compensacion_calendario_asignacion($2,d::date)))`,[col.id,assignment.id,admin.id,mes,assignment.id_jornada]);
 const sim=await val('select f_private_compensacion_liquidacion_simular($1,$2) v',[period,col.id]);assert.equal(sim.puede_calcular,true,JSON.stringify(sim.bloqueos));
 const calculated=await rpc('select f_post_tb_compensacion_liquidacion_calcular($1,$2,$3) v',[period,col.id,token]);const liq=calculated.id??calculated.id_liquidacion;assert.ok(liq);
 await denied('select f_patch_tb_compensacion_liquidacion_aprobar($1,$2) v',[liq,token]);
 await c.query('savepoint stale');await c.query("update tb_operacion_proceso set nombre_estado='PENDIENTE' where id=$1",[source.id]);await claim(reviewer);
 await denied('select f_patch_tb_compensacion_liquidacion_aprobar($1,$2) v',[liq,token]);await c.query('rollback to savepoint stale');await c.query('release savepoint stale');
 await claim(reviewer);await rpc('select f_patch_tb_compensacion_liquidacion_aprobar($1,$2) v',[liq,token]);
 await claim(identity);const dashboard=()=>rpc("select f_get_compensacion_mis_bonos_descuentos($1,'SEGUIMIENTO',null,null,1,20) v",[mes]);
 const detail=()=>rpc("select f_get_compensacion_mis_bonos_descuentos_detalle($1,'LIQUIDADO','BONO_RECUPERACION',1,100) v",[mes]);
 const frozen=await detail();assert.ok(frozen.items.some(x=>Number(x.importe)===5));
 await c.query("update tb_operacion_proceso set nombre_estado='ANULADO' where id=$1",[source.id]);assert.deepEqual(await detail(),frozen);
 await claim(reviewer);await denied("select f_post_compensacion_marketing_revision($1,'ANULADO',$2) v",[recovery.id,'Requiere ajuste, liquidacion aprobada']);
 await rpc("select f_post_tb_compensacion_pago($1,'TOTAL',1,now(),$2,'PRUEBA_ROLLBACK',null,'Fixture sin movimiento real') v",[liq,token+'-P1']);
 await claim(identity);assert.equal((await dashboard()).estado_liquidacion,'PAGO_PARCIAL');
 const balance=await val('select total_pagar-total_pagado v from tb_compensacion_liquidacion where id=$1',[liq]);
 await claim(reviewer);await rpc("select f_post_tb_compensacion_pago($1,'TOTAL',$2,now(),$3,'PRUEBA_ROLLBACK',null,'Fixture sin movimiento real') v",[liq,balance,token+'-P2']);
 await claim(identity);assert.equal((await dashboard()).estado_liquidacion,'PAGADA');
 const payment=await val('select id v from tb_compensacion_pago where id_liquidacion=$1 and referencia=$2',[liq,token+'-P2']);
 await denied("select f_post_tb_compensacion_pago_reversar($1,$2,'No autorizado') v",[payment,token+'-REV']);
 await claim(reviewer);await rpc("select f_post_tb_compensacion_pago_reversar($1,$2,'Reversa sintetica autorizada') v",[payment,token+'-REV']);
 await claim(identity);assert.equal((await dashboard()).estado_liquidacion,'PAGO_PARCIAL');assert.deepEqual((await detail()).items.map(x=>[x.id,x.importe]),frozen.items.map(x=>[x.id,x.importe]));
 tests.push('Marketing E2E: matriz historica sintetica, asistencia, calculo, aprobador distinto, fuente obsoleta denegada, snapshot congelado, pago parcial/total y reversa autorizada');
};
