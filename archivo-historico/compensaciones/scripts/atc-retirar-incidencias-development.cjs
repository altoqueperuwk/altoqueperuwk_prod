// Desarrollo exclusivamente. ROLLBACK por defecto; --apply-development aplica después de verificar.
const fs=require('node:fs');const path=require('node:path');const assert=require('node:assert/strict');
const {connection,root,artifactDir,hash}=require('./db-development.cjs');
const c=connection(process.argv[2]);const apply=process.argv.includes('--apply-development');
const report={environment:'development',productionTouched:false,applied:false,checks:[]};
(async()=>{await c.connect();const dir=artifactDir('atc-retirar-incidencias');try{
 await c.query('BEGIN');await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
 const source=fs.readFileSync(path.join(root,'backend/backend_implementacion/01.core_catalogos_permisos.sql'),'utf8');
 const definition=source.match(/CREATE OR REPLACE FUNCTION public\.f_private_compensacion_atc_ruta_permitida\([\s\S]*?\n\$\$;/)?.[0];assert.ok(definition);
 const migration=fs.readFileSync(path.join(root,'backend/backend_implementacion/49.compensaciones_atc_retirar_incidencias.sql'),'utf8');
 const baseline=(await c.query('SELECT * FROM tb_permiso_usuario ORDER BY id')).rows;
 const oldDefinition=(await c.query("SELECT pg_get_functiondef('public.f_private_compensacion_atc_ruta_permitida(text)'::regprocedure) def")).rows[0].def;
 const targets=(await c.query("SELECT pu.id,pu.id_usuario FROM tb_permiso_usuario pu JOIN tb_usuario u ON u.id=pu.id_usuario JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu WHERE u.id_rol=4 AND NOT coalesce(u.flag_super_admin,false) AND pm.ruta='/compensaciones/incidencias'")).rows;
 const beforeEvents=(await c.query("SELECT count(*)::int n,coalesce(sum(e.importe_aprobado),0)::text importe FROM tb_compensacion_evento e JOIN tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE t.categoria IN('PENALIDAD','AUDITORIA_PAGO')")).rows;
 fs.writeFileSync(path.join(dir,'respaldo.json'),JSON.stringify({function:oldDefinition,permissions:baseline.filter(p=>targets.some(t=>t.id===p.id))},null,2));
 const dropInventory="SELECT 'DROP FUNCTION IF EXISTS ' || n.nspname || '.' || p.proname || '(' || pg_get_function_identity_arguments(p.oid) || ');' AS drop_statement FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace WHERE p.proname IN ('f_private_compensacion_atc_ruta_permitida') ORDER BY n.nspname,p.proname;";
 fs.writeFileSync(path.join(dir,'despliegue.sql'),'-- Produccion: respaldo previo y contexto auth.uid() de administrador activo. No ejecutar automaticamente.\nBEGIN;\n'+definition+'\n'+migration+"\nNOTIFY pgrst,'reload schema';\nCOMMIT;\n"+dropInventory+'\n');
 await c.query(definition);
 const users=(await c.query('SELECT id,username,auth_user_id,id_rol FROM tb_usuario WHERE id IN(20,24,30,15) ORDER BY id')).rows;
 const actor=async id=>{await c.query('RESET ROLE');const u=users.find(u=>Number(u.id)===id);assert.ok(u?.auth_user_id);await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[u.auth_user_id,JSON.stringify({sub:u.auth_user_id,role:'authenticated'})]);};
 const deny=async(sql,args=[])=>{await c.query('SAVEPOINT denegado');let error;try{await c.query(sql,args)}catch(e){error=e}await c.query('ROLLBACK TO SAVEPOINT denegado');assert.match(error?.message||'',/perfil|permiso|acceso|corresponde/i,sql+' debía denegar');};
 // La nueva política ya bloquea RPC aun ANTES de limpiar las asignaciones antiguas.
 for(const id of [24,30]){
  await actor(id);await c.query('SET LOCAL ROLE authenticated');
  for(const sql of ['SELECT f_get_tb_compensacion_incidencia()','SELECT f_get_tb_compensacion_incidencia_catalogo()'])await deny(sql);
  await c.query('RESET ROLE');
  for(const action of ['CONSULTAR','REGISTRAR','EDITAR','REVISAR','APROBAR'])await deny("SELECT f_private_compensacion_contexto('INCIDENCIAS',$1)",[action]);
  await c.query('SET LOCAL ROLE authenticated');
  await c.query('SELECT f_get_tb_compensacion_liquidacion()');await c.query('SELECT f_get_tb_compensacion_periodo()');
  report.checks.push(`ATC ${id}: Incidencias denegada incluso con permiso antiguo; Mi sueldo y periodos accesibles`);
 }
 await actor(20);await c.query(migration);
 const history=(await c.query('SELECT count(*)::int n FROM tb_permiso_usuario_his')).rows[0].n;
 await c.query(migration);assert.equal((await c.query('SELECT count(*)::int n FROM tb_permiso_usuario_his')).rows[0].n,history);
 const after=(await c.query('SELECT * FROM tb_permiso_usuario ORDER BY id')).rows;
 const targetIds=new Set(targets.map(t=>t.id));
 assert.deepEqual(after.filter(p=>!targetIds.has(p.id)),baseline.filter(p=>!targetIds.has(p.id)));
 assert.deepEqual(after.map(p=>p.id),baseline.map(p=>p.id));
 const inactive=(await c.query("SELECT id FROM tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1")).rows[0].id;
 for(const p of after.filter(p=>targetIds.has(p.id)))assert.equal(p.id_estado,inactive);
 for(const id of [20,15]){await actor(id);await c.query('SET LOCAL ROLE authenticated');await c.query('SELECT f_get_tb_compensacion_incidencia()');report.checks.push(`Perfil ${id}: consulta de Incidencias conservada`);}
 await actor(20);
 const menu=(await c.query("SELECT id FROM tb_permiso_menu WHERE ruta='/compensaciones/incidencias' LIMIT 1")).rows[0];assert.ok(menu);
 await c.query('SET LOCAL ROLE authenticated');
 await deny('SELECT f_post_tb_permiso_usuario(24,$1,1,20)',[menu.id]);
 await deny('SELECT f_put_tb_permiso_usuario_lote(30,ARRAY[$1]::bigint[],20)',[menu.id]);
 await c.query('RESET ROLE');
 assert.deepEqual((await c.query("SELECT count(*)::int n,coalesce(sum(e.importe_aprobado),0)::text importe FROM tb_compensacion_evento e JOIN tb_compensacion_evento_tipo t ON t.id=e.id_tipo_evento WHERE t.categoria IN('PENALIDAD','AUDITORIA_PAGO')")).rows,beforeEvents);
 report.deactivated=after.filter(p=>JSON.stringify(p)!==JSON.stringify(baseline.find(b=>b.id===p.id))).length;
 report.checks.push('Migración idempotente, IDs conservados, solo ATC/Incidencias; no reasignable; incidencias y descuentos intactos');
 report.hashes={policy:hash(definition),migration:hash(migration)};
 if(apply)await c.query("NOTIFY pgrst,'reload schema'");await c.query(apply?'COMMIT':'ROLLBACK');report.applied=apply;
 fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify(report,null,2));console.log(JSON.stringify({...report,artifacts:dir},null,2));
}catch(e){await c.query('ROLLBACK');fs.writeFileSync(path.join(dir,'resultado.json'),JSON.stringify({...report,error:e.message},null,2));throw e}finally{await c.end()}})().catch(e=>{console.error(e.message);process.exitCode=1});
