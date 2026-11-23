const fs=require('node:fs');
const {make}=require('C:/Users/Lenovo/AppData/Local/Temp/atk-performance-release-20261020/audit.cjs');
const dir='D:/empresa/altoqueperuwk_prod/archivo-historico/outputs/habita-bbva-kpi-audit-20261023';
(async()=>{const c=make();await c.connect();try{
 await c.query("BEGIN READ ONLY; SET LOCAL statement_timeout='12s'; SET LOCAL lock_timeout='1s'");
 const family=(await c.query(`SELECT id,id_operacion_padre,id_operacion_match,tipo_servicio,tipo_flujo_pago_deuda,id_estado,nombre_estado,id_empresa_ingreso,id_empresa_cuenta_ingreso,id_empresa_salida,id_empresa_cuenta_salida,monto_deposito_cliente,monto_transferencia_cliente,resultado_comision_servicio,resultado_comision_banco_ingreso,resultado_comision_banco_salida,monto_devuelto,to_char(fecha_registro AT TIME ZONE 'America/Lima','YYYY-MM-DD HH24:MI:SS') registered,to_char(fecha_pagado AT TIME ZONE 'America/Lima','YYYY-MM-DD HH24:MI:SS') paid FROM tb_operacion_proceso WHERE id IN (72630,72631,72726,72727,72694,72832) OR id_operacion_padre IN (72630,72726) ORDER BY id`)).rows;
 const movements=(await c.query(`SELECT id,id_caja,id_operacion_proceso,tipo_origen,tipo_movimiento,monto_ingreso,monto_salida,monto_gasto,monto_ganancia,id_caja_cierre,nombre_estado,to_char(fecha_registro AT TIME ZONE 'America/Lima','YYYY-MM-DD HH24:MI:SS') registered FROM tb_operacion_caja WHERE id_operacion_proceso=ANY($1::bigint[]) ORDER BY id`,[family.map(r=>r.id)])).rows;
 fs.writeFileSync(dir+'/debt-family.json',JSON.stringify({family,movements},null,2));console.log(JSON.stringify({family,movements},null,2));
 await c.query('ROLLBACK');}finally{await c.end();}})().catch(e=>{console.error(e.message.replaceAll(process.env.ATK_PROD_DB_PASSWORD||'__NONE__','[redacted]'));process.exitCode=1;});
