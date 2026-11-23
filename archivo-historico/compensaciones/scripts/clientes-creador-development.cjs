// Aplica solo las cuatro funciones afectadas; nunca ejecutar archivos 02/03 completos.
const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {connection,root}=require('./db-development.cjs');
const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
const targets=[['02.core_clientes_servicios_empresas_reglas.sql',['f_patch_tb_cliente','f_patch_tb_cliente_comision_recurrente','f_post_tb_cliente_carga_masiva']],['03.operacion_proceso_y_excel.sql',['f_patch_tb_operacion_proceso_comision_recurrente']]];
const definitions=targets.flatMap(([file,names])=>{const source=fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8');return names.map(name=>{const match=source.match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;'));assert.ok(match,name);return match[0];});});
const claims=async(a)=>c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);
(async()=>{await c.connect();try{
 await c.query('BEGIN');for(const def of definitions)await c.query(def);await c.query('SAVEPOINT fixtures');
 const atc=(await c.query("SELECT id,auth_user_id FROM tb_usuario WHERE id=24 AND id_rol=4")).rows[0];
 const admin=(await c.query('SELECT id,auth_user_id FROM tb_usuario WHERE id=1 AND id_rol=1')).rows[0];assert.ok(atc&&admin);
 await claims(atc);
 const doc=String(98000000+Math.floor(Math.random()*1000000));
 const created=(await c.query("SELECT f_post_compensacion_cliente_nuevo($1,'QA Creador inmutable') v",[doc])).rows[0].v;
 const client=created.id;
 await claims(admin);
 await c.query('SELECT f_patch_tb_cliente(p_id:=$1,p_id_usuario:=$2)',[client,admin.id]);
 const owner=async()=>(await c.query('SELECT id_usuario FROM tb_cliente WHERE id=$1',[client])).rows[0].id_usuario;
 assert.equal(String(await owner()),String(atc.id));
 await c.query('SELECT f_patch_tb_cliente_comision_recurrente(p_id:=$1,p_comision_servicio_recurrente:=1,p_id_usuario:=$2)',[client,admin.id]);assert.equal(String(await owner()),String(atc.id));
 await c.query('SELECT f_post_tb_cliente_carga_masiva($1::jsonb,$2)',[JSON.stringify([{dni:doc,nombre:'QA Creador inmutable',codigo:'ATK1'}]),admin.id]);assert.equal(String(await owner()),String(atc.id));
 const seed=(await c.query("SELECT * FROM tb_operacion_proceso WHERE ruta_origen='bcp' AND nombre_estado='Pagado' AND id_comunidad IS NOT NULL ORDER BY id DESC LIMIT 1")).rows[0];assert.ok(seed);
 const args=(await c.query("SELECT n.name,format_type(t.typid,NULL) type FROM pg_proc p CROSS JOIN LATERAL unnest(p.proargnames) WITH ORDINALITY n(name,i) JOIN LATERAL unnest(p.proargtypes) WITH ORDINALITY t(typid,i) ON t.i=n.i WHERE p.oid='public.f_post_tb_operacion_proceso'::regproc ORDER BY n.i")).rows;
 const values={};for(const arg of args){const key=arg.name.slice(2);if(key in seed && seed[key]!=null)values[arg.name]=seed[key];}
 Object.assign(values,{p_id_cliente:null,p_dni_cliente:doc,p_nombre_cliente:'QA Creador inmutable',p_id_usuario:admin.id,p_codigo_operacion_deposito_cliente:'QA-CREADOR-'+doc,p_fecha_deposito_cliente:new Date(),p_nombre_estado:'Pendiente',p_id_operacion_padre:null});
 const selected=args.filter(arg=>Object.hasOwn(values,arg.name));
 const operation=(await c.query('SELECT f_post_tb_operacion_proceso('+selected.map((arg,i)=>arg.name+'=> $'+(i+1)+'::'+arg.type).join(',')+') v',selected.map(arg=>values[arg.name]))).rows[0].v;
 assert.ok(!operation.error,JSON.stringify(operation));
 const opId=operation.id??operation.data?.id;assert.ok(opId,'No se devolvio la operacion');assert.equal(String(await owner()),String(atc.id));
 const recurrent=(await c.query("SELECT f_patch_tb_operacion_proceso_comision_recurrente($1,'especial',1,false,'bcp',$2,'QA Admin') v",[opId,admin.id])).rows[0].v;
 assert.ok(!recurrent.error,JSON.stringify(recurrent));assert.equal(String(await owner()),String(atc.id));
 const paidState=(await c.query("SELECT id FROM tb_estado WHERE upper(nombre)='PAGADO' LIMIT 1")).rows[0].id;
 const payment=(await c.query("SELECT f_patch_tb_operacion_proceso_pagado(p_id:=$1,p_id_estado:=$2,p_nombre_estado:='Pagado',p_id_usuario_gestor:=$3,p_nombre_usuario_gestor:='QA Admin') v",[opId,paidState,admin.id])).rows[0].v;
 assert.ok(!payment.error,JSON.stringify(payment));assert.equal(String(await owner()),String(atc.id));
 await claims(atc);
 const month=(await c.query("SELECT to_char(fecha_registro AT TIME ZONE 'America/Lima','YYYY-MM-01') mes FROM tb_cliente WHERE id=$1",[client])).rows[0].mes;
 const panel=(await c.query('SELECT f_get_compensacion_clientes_nuevos($1,1,100) v',[month])).rows[0].v;
 assert.equal(panel.items.find(row=>String(row.id)===String(client)).estado,'BONO_HABILITADO');
 await c.query('ROLLBACK TO SAVEPOINT fixtures');
 // Reparacion individual demostrada por el historial y el reporte del usuario.
 const evidence=(await c.query("SELECT c.id,c.id_usuario,c.fecha_registro FROM tb_cliente c WHERE c.id=12744 AND c.numero_documento='87542144' AND EXISTS(SELECT 1 FROM tb_cliente_his h WHERE h.id=c.id AND h.id_usuario=24 AND h.fecha_registro=c.fecha_registro) FOR UPDATE")).rows[0];assert.ok(evidence,'El caso reportado ya no coincide; revisar antes de reparar');
 assert.ok(['1','24'].includes(String(evidence.id_usuario)),'Creador inesperado');
 await c.query('UPDATE tb_cliente SET id_usuario=24 WHERE id=12744 AND id_usuario=1');
 await claims(atc);
 const actual=(await c.query("SELECT f_get_compensacion_clientes_nuevos('2026-10-01',1,100) v")).rows[0].v.items.find(row=>String(row.id)==='12744');
 assert.ok(actual);assert.equal(actual.estado,'BONO_HABILITADO');assert.equal(actual.operacion,'5644145656');
 if(process.argv.includes('--apply-development')){await c.query("NOTIFY pgrst,'reload schema'");await c.query('COMMIT');}else await c.query('ROLLBACK');
 console.log(JSON.stringify({development:true,applied:process.argv.includes('--apply-development'),fixturesReverted:true,case:{cliente:12744,creador:24,operacion:actual.operacion,estado:actual.estado},checks:['cliente-update','comision-cliente','importacion','efectivizacion-real-admin','comision-operativa','seguimiento-atc']}));
}catch(e){await c.query('ROLLBACK').catch(()=>{});console.error(e.message,e.where??'');process.exitCode=1;}finally{await c.end();}})();
