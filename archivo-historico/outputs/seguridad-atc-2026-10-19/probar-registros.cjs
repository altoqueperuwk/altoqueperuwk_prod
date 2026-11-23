const fs=require('node:fs');const {connection}=require('../../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(process.argv[2]);const report={productionTouched:false,rolledBack:false,checks:[]};
(async()=>{await c.connect();try{await c.query('BEGIN');
 const users=(await c.query('SELECT u.id,u.username,u.auth_user_id,co.id colaborador FROM tb_usuario u JOIN tb_compensacion_colaborador co ON co.id_usuario=u.id WHERE u.id IN(24,30)')).rows;
 const types=(await c.query("SELECT id,codigo FROM tb_compensacion_evento_tipo WHERE codigo IN('PROPUESTA_INNOVACION','TIKTOK_LIVE','LLAMADA_CONTACTO','SEGURIDAD_TARJETA','REFERIDO')")).rows;
 for(const u of users){await c.query('RESET ROLE');await c.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[u.auth_user_id,JSON.stringify({sub:u.auth_user_id,role:'authenticated'})]);await c.query('SET LOCAL ROLE authenticated');
 const other=users.find(x=>x.id!==u.id);
 const cases=types.map(t=>({name:'Registrar para otra beneficiaria '+t.codigo,sql:'SELECT f_post_tb_compensacion_evento($1,now(),p_id_colaborador_beneficiario=>$2) v',args:[t.id,other.colaborador]}));
 cases.push({name:'Llamada para otra asesora',sql:"SELECT f_post_compensacion_llamada_registrar('99999999','QA transaccional',gen_random_uuid(),$1) v",args:[other.colaborador]});
 cases.push({name:'Editar usuario por RPC heredada (sin cambios)',sql:'SELECT f_patch_tb_usuario($1::bigint) v',args:[other.id]});
 for(const x of cases){await c.query('SAVEPOINT caso');try{await c.query(x.sql,x.args);report.checks.push({actor:u.username,name:x.name,status:'FAIL',detail:'La llamada fue permitida'});}catch(e){report.checks.push({actor:u.username,name:x.name,status:/permiso|perfil|alcance|propi[oa]|autoriz|otra persona|otro colaborador|permission denied|beneficiario.*actor|asesor/i.test(e.message)?'PASS':'BLOCKED',detail:e.message});}await c.query('ROLLBACK TO SAVEPOINT caso');}
 }
 await c.query('ROLLBACK');report.rolledBack=true;fs.writeFileSync(__dirname+'/registros-resultados.json',JSON.stringify(report,null,2));console.log(JSON.stringify(report,null,2));
}catch(e){await c.query('ROLLBACK');throw e}finally{await c.end()}})().catch(e=>{console.error(e.message);process.exitCode=1});
