const fs=require('node:fs'),path=require('node:path'),assert=require('node:assert/strict');
const {connection,root,artifactDir}=require('./db-development.cjs');const c=connection(path.join(root,'tmp/liderazgo-runtime/node_modules/pg'));
(async()=>{await c.connect();try{
 await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ');await c.query("SELECT pg_advisory_xact_lock(hashtext('compensaciones-atc-perfil'))");
 const dir=artifactDir('liquidaciones-admin'),checks=[];const ok=n=>{checks.push(n);console.log('OK '+n);};
 const users=(await c.query("SELECT u.id,u.id_rol,u.auth_user_id FROM tb_usuario u JOIN tb_estado e ON e.id=u.id_estado AND upper(btrim(e.nombre))='ACTIVO' WHERE u.auth_user_id IS NOT NULL ORDER BY u.id")).rows;
 const atc=users.find(u=>Number(u.id)===24),admin=users.find(u=>Number(u.id_rol)===1);assert.ok(atc&&admin);
 const actor=async a=>{await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[a.auth_user_id,JSON.stringify({sub:a.auth_user_id,role:'authenticated'})]);};
 const deny=async(sql,args=[])=>{await c.query('SAVEPOINT denied');await assert.rejects(()=>c.query(sql,args),/administraci[oó]n|acceso|perfil|permiso/i);await c.query('ROLLBACK TO SAVEPOINT denied');};
 const summary=async()=>(await c.query("SELECT f_get_compensacion_mis_bonos_descuentos('2026-10-01','SEGUIMIENTO') v")).rows[0].v;
 await actor(atc);const previousSummary=await summary();
 const permissionsBefore=(await c.query('SELECT * FROM tb_permiso_usuario ORDER BY id')).rows;
 const targets=(await c.query("SELECT pu.id,pu.id_usuario,u.id_rol FROM tb_permiso_usuario pu JOIN tb_usuario u ON u.id=pu.id_usuario AND u.id_rol<>1 AND NOT coalesce(u.flag_super_admin,false) JOIN tb_permiso_menu pm ON pm.id=pu.id_permiso_menu AND pm.ruta='/compensaciones/liquidaciones' JOIN tb_estado e ON e.id=pu.id_estado AND upper(btrim(e.nombre))='ACTIVO'")).rows;
 const beforeEvents=(await c.query('SELECT count(*)::int n,coalesce(sum(importe_aprobado),0)::text importe FROM tb_compensacion_evento')).rows;
 const definitions=[['01.core_catalogos_permisos.sql','f_private_compensacion_atc_ruta_permitida','text'],['20.compensaciones_seguridad_personal_funciones.sql','f_private_compensacion_contexto','varchar,varchar'],['52.compensaciones_atc_conceptos_trazabilidad.sql','f_get_compensacion_atc_descuentos','text,date,integer,integer'],['59.compensaciones_mis_bonos_descuentos.sql','f_private_compensacion_mis_bonos_datos','date,text']];
 const backup=[];for(const[file,name,args]of definitions){backup.push((await c.query('SELECT pg_get_functiondef($1::regprocedure) d',[`public.${name}(${args})`])).rows[0].d);const sql=fs.readFileSync(path.join(root,'backend/backend_implementacion',file),'utf8').match(new RegExp('CREATE OR REPLACE FUNCTION public\\.'+name+'\\([\\s\\S]*?\\n\\$\\$;'))?.[0];assert.ok(sql);await c.query(sql);}
 fs.writeFileSync(path.join(dir,'functions-before.sql'),backup.join('\n'));fs.writeFileSync(path.join(dir,'permissions-before.json'),JSON.stringify(permissionsBefore.filter(p=>targets.some(t=>t.id===p.id)),null,2));
 await actor(admin);const migration=fs.readFileSync(path.join(root,'backend/backend_implementacion/61.compensaciones_liquidaciones_admin.sql'),'utf8');await c.query(migration);
 const once=(await c.query('SELECT * FROM tb_permiso_usuario ORDER BY id')).rows;await c.query(migration);assert.deepEqual((await c.query('SELECT * FROM tb_permiso_usuario ORDER BY id')).rows,once);ok('migration-idempotent');
 const ownMenu=(await c.query("SELECT id FROM tb_permiso_menu WHERE ruta='/compensaciones/mis-bonos-descuentos'")).rows[0];assert.ok(ownMenu);
 for(const p of once){const before=permissionsBefore.find(x=>x.id===p.id);if(!before){assert.equal(Number(p.id_permiso_menu),Number(ownMenu.id));assert.ok(targets.some(t=>t.id_usuario===p.id_usuario&&Number(t.id_rol)===4));}else if(!targets.some(t=>t.id===p.id))assert.deepEqual(p,before);}
 assert.deepEqual((await c.query('SELECT count(*)::int n,coalesce(sum(importe_aprobado),0)::text importe FROM tb_compensacion_evento')).rows,beforeEvents);ok('only-permission-transfer-no-economic-changes');
 for(const role of [3,4,5]){const u=users.find(x=>Number(x.id_rol)===role);if(!u)continue;await actor(u);await deny("SELECT f_private_compensacion_contexto('LIQUIDACIONES','CONSULTAR')");}ok('non-administrators-denied-even-direct-context');
 await actor(admin);assert.equal((await c.query("SELECT f_private_compensacion_contexto('LIQUIDACIONES','CONSULTAR') v")).rows[0].v.alcance,'GLOBAL');ok('administrator-keeps-liquidations');
 await actor(atc);await c.query('SET LOCAL ROLE authenticated');await deny('SELECT f_get_tb_compensacion_liquidacion()');
 const result=await summary();assert.deepEqual(result,previousSummary);ok('own-summary-parity-on-dedicated-permission');
 await c.query("SELECT f_get_compensacion_atc_descuentos('ATC_UNIFORME','2026-10-01',1,20)");ok('personal-discounts-still-work');
 const navigation=(await c.query('SELECT f_get_tb_navegacion_x_usuario($1) v',[atc.id])).rows[0].v;
 assert.ok(navigation.rutas_permitidas.includes('/compensaciones/mis-bonos-descuentos'));assert.equal(navigation.rutas_permitidas.includes('/compensaciones/liquidaciones'),false);ok('server-navigation-separated');
 await actor(atc);await c.query('SAVEPOINT missing_permission');await c.query("UPDATE tb_permiso_usuario SET id_estado=(SELECT id FROM tb_estado WHERE upper(btrim(nombre))='INACTIVO' ORDER BY id LIMIT 1) WHERE id_usuario=$1 AND id_permiso_menu=$2",[atc.id,ownMenu.id]);await deny("SELECT f_get_compensacion_mis_bonos_descuentos('2026-10-01')");await c.query('ROLLBACK TO SAVEPOINT missing_permission');ok('summary-requires-its-own-active-permission');
 const apply=process.argv.includes('--apply-development');if(apply)await c.query("NOTIFY pgrst,'reload schema'");await c.query(apply?'COMMIT':'ROLLBACK');
 const report={development:true,applied:apply,checks,revokedLiquidations:targets.length,ownSummaryUsers:targets.filter(t=>Number(t.id_rol)===4).length,fixturesReverted:true};fs.writeFileSync(path.join(dir,'report.json'),JSON.stringify(report,null,2));console.log(JSON.stringify(report));
}catch(e){await c.query('ROLLBACK');console.error(e.message,e.where??'');process.exitCode=1;}finally{await c.end();}})();
