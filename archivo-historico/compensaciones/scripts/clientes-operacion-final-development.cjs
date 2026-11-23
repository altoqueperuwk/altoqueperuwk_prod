const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {connection,root}=require('./db-development.cjs');const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
const read=(file)=>fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');
const helper=read('57.compensaciones_cliente_nuevo_operacion_final.sql');
const list=read('55.compensaciones_clientes_nuevos_atc.sql').match(/CREATE OR REPLACE FUNCTION public\.f_get_compensacion_clientes_nuevos\([\s\S]*?\n\$\$;/)[0];
const affected=[['f_private_compensacion_liquidacion_simular','op','cli'],['f_post_tb_compensacion_cierre','op','cli'],['f_get_tb_compensacion_reporte_productividad','opp','cliente'],['f_private_compensacion_validacion_hallazgos','op','cli']];
const claims=async(a)=>c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
(async()=>{await c.connect();try{
 await c.query('BEGIN');await c.query(helper);await c.query(helper);await c.query(list);
 // Instalar solo el cambio de elegibilidad sobre las definiciones desplegadas,
 // sin publicar otras modificaciones locales de Sueldos en estos archivos.
 for(const [name,alias,clientAlias] of affected){const original=(await c.query("SELECT pg_get_functiondef(oid) def FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=$1",[name])).rows[0].def;
   const needle=`WHERE ${alias}.id_cliente = ${clientAlias}.id`;assert.ok(original.includes(needle),name);
   let patched=original.includes('f_private_compensacion_cliente_nuevo_operacion_estado')?original:original.replace(needle,needle+` AND (public.f_private_compensacion_cliente_nuevo_operacion_estado(${alias}.id)->>'pagada')::boolean`);
   const at=patched.indexOf(needle),start=patched.lastIndexOf('JOIN LATERAL (',at),end=name==='f_post_tb_compensacion_cierre'||name==='f_get_tb_compensacion_reporte_productividad'?patched.indexOf('))::integer AS clientes_convertidos_7_dias',at):patched.indexOf(') primera',at);assert.ok(start>=0&&end>start,name+' fecha');
   const block=patched.slice(start,end).replace(new RegExp('COALESCE\\(\\s*'+alias+'.fecha_pagado,\\s*'+alias+'.fecha_deposito_cliente,\\s*'+alias+'.fecha_registro\\s*\\)','gi'),`(public.f_private_compensacion_cliente_nuevo_operacion_estado(${alias}.id)->>'fecha_pago')::timestamptz`);
   patched=patched.slice(0,start)+block+patched.slice(end);await c.query(patched);
 }
 await c.query('SAVEPOINT fixtures');
 const actor=(await c.query('SELECT id,auth_user_id FROM tb_usuario WHERE id=24 AND id_rol=4')).rows[0];await claims(actor);
 const doc=String(98000000+Math.floor(Math.random()*1000000));
 const client=(await c.query("SELECT f_post_compensacion_cliente_nuevo($1,'QA Pago Deuda final') v",[doc])).rows[0].v.id;
 const seed=(await c.query("SELECT * FROM tb_operacion_proceso WHERE tipo_flujo_pago_deuda='BANCO' ORDER BY id DESC LIMIT 1")).rows[0];assert.ok(seed);
 const clone=async(table,source,overrides)=>{const cols=(await c.query("SELECT string_agg(quote_ident(attname),',' ORDER BY attnum) cols FROM pg_attribute WHERE attrelid=$1::regclass AND attnum>0 AND NOT attisdropped AND attgenerated='' AND attname<>'id'",['public.'+table])).rows[0].cols;
   return (await c.query(`INSERT INTO public.${table}(${cols}) SELECT ${cols} FROM jsonb_populate_record(NULL::public.${table},$1::jsonb) RETURNING id`,[JSON.stringify({...source,...overrides})])).rows[0].id;};
 const base={id_cliente:client,dni_cliente:doc,nombre_cliente:'QA Pago Deuda final',id_usuario:1,nombre_usuario:'QA Admin',fecha_registro:new Date(),fecha_pagado:null,fecha_deposito_cliente:new Date(),id_operacion_match:null,monto_deposito_cliente:1000,resultado_comision_servicio:15,tipo_servicio:'Pago Deuda',nombre_estado:'Procesado'};
 const rootId=await clone('tb_operacion_proceso',seed,{...base,id_operacion_padre:null,tipo_flujo_pago_deuda:'SOLICITUD',codigo_operacion_deposito_cliente:'QA-DEUDA-ROOT-'+doc});
 const bank=await clone('tb_operacion_proceso',seed,{...base,id_operacion_padre:rootId,tipo_flujo_pago_deuda:'BANCO',codigo_operacion_deposito_cliente:'QA-DEUDA-BANCO-'+doc});
 const returned=await clone('tb_operacion_proceso',seed,{...base,id_operacion_padre:bank,tipo_flujo_pago_deuda:'RETORNO',nombre_estado:'Pagado',fecha_pagado:new Date(),resultado_comision_servicio:0,codigo_operacion_deposito_cliente:'QA-DEUDA-RETORNO-'+doc});
 const month=(await c.query("SELECT to_char(fecha_registro AT TIME ZONE 'America/Lima','YYYY-MM-01') mes FROM tb_cliente WHERE id=$1",[client])).rows[0].mes;
 const row=async()=>(await c.query('SELECT f_get_compensacion_clientes_nuevos($1,1,100,NULL,$2) v',[month,doc])).rows[0].v.items[0];
 assert.equal((await row()).estado,'OPERACION_PENDIENTE');assert.equal((await row()).estado_operacion,'Procesado');assert.equal(Number((await row()).ganancia),0);
 assert.equal((await c.query('SELECT f_private_compensacion_cliente_nuevo_operacion_estado($1) v',[returned])).rows[0].v.pagada,false);
 await c.query("UPDATE tb_operacion_proceso SET nombre_estado='Pagado',fecha_pagado=now() WHERE id IN($1,$2)",[bank,rootId]);
 assert.equal((await row()).estado,'OPERACION_PENDIENTE');assert.equal((await row()).estado_operacion,'Pendiente comisión');
 const period=(await c.query('SELECT id FROM tb_compensacion_periodo WHERE fecha_inicio<=$1::date AND fecha_fin>=$1::date ORDER BY id DESC LIMIT 1',[month])).rows[0];assert.ok(period);
 const col=(await c.query('SELECT id FROM tb_compensacion_colaborador WHERE id_usuario=$1',[actor.id])).rows[0].id;
 const entries=async()=>(await c.query('SELECT f_private_compensacion_liquidacion_simular($1,$2) v',[period.id,col])).rows[0].v.detalles.filter(r=>String(r.datos_origen?.id_cliente)===String(client) && r.datos_origen?.fuente_operacion==='CLIENTE_NUEVO_EFECTIVIZADO_7_DIAS');
 assert.equal((await entries()).length,0);
 const movement=(await c.query("SELECT * FROM tb_operacion_caja WHERE tipo_movimiento='INGRESO' LIMIT 1")).rows[0];assert.ok(movement);
 const commission=await clone('tb_operacion_caja',movement,{id_operacion_proceso:rootId,tipo_origen:'PAGO_DEUDA_COMISION',tipo_movimiento:'INGRESO',monto_ingreso:15,monto_gasto:0,monto_ganancia:15,id_caja_cierre:null,fecha_registro:new Date()});
 const completed=await row();assert.equal(completed.estado,'BONO_HABILITADO');assert.equal(completed.estado_operacion,'Pagado');assert.equal(completed.operacion,'QA-DEUDA-BANCO-'+doc);assert.equal(Number(completed.monto),1000);
 const earned=await entries();assert.equal(earned.length,1);assert.equal(String(earned[0].id_operacion),String(bank));
 await c.query('SAVEPOINT late_commission');
 await c.query("UPDATE tb_cliente SET fecha_registro=now()-interval '169 hours' WHERE id=$1",[client]);
 await c.query("UPDATE tb_operacion_proceso SET fecha_pagado=now()-interval '168 hours' WHERE id IN($1,$2)",[rootId,bank]);
 const late=(await c.query("SELECT f_get_compensacion_clientes_nuevos((SELECT (fecha_registro AT TIME ZONE 'America/Lima')::date FROM tb_cliente WHERE id=$1),1,100,NULL,$2) v",[client,doc])).rows[0].v.items[0];
 assert.equal(late.estado,'BLOQUEADO');assert.equal((await entries()).length,0);
 await c.query('ROLLBACK TO SAVEPOINT late_commission');
 await c.query('DELETE FROM tb_operacion_caja WHERE id=$1',[commission]);assert.equal((await row()).estado,'OPERACION_PENDIENTE');
 // Servicios independientes siguen calificando una sola vez al pagarse.
 for(const service of ['POS','Link Pago','Link Web','EFECTIVIZACION']){
   const id=await clone('tb_operacion_proceso',seed,{...base,id_operacion_padre:null,tipo_servicio:service,tipo_flujo_pago_deuda:null,nombre_estado:'Pagado',fecha_pagado:new Date(),codigo_operacion_deposito_cliente:'QA-'+service+'-'+doc});
   assert.equal((await c.query('SELECT f_private_compensacion_cliente_nuevo_operacion_estado($1) v',[id])).rows[0].v.pagada,true);
 }
 await c.query('ROLLBACK TO SAVEPOINT fixtures');
 const apply=process.argv.includes('--apply-development');await c.query(apply?'COMMIT':'ROLLBACK');
 console.log(JSON.stringify({development:true,applied:apply,fixturesReverted:true,checks:['retorno-no-acredita','procesado-visible','comision-requerida','final-banco','una-ganancia','sueldo-consistente','pos-link-efectivizacion']}));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error(e.message,e.where??'');process.exitCode=1;}finally{await c.end();}})();
