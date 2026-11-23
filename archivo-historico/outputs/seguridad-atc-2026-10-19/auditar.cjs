// Diagnóstico de desarrollo, sin despliegue; pruebas de acciones con SAVEPOINT y ROLLBACK.
const fs=require('node:fs');
const {connection}=require('../../refactorizacion_compensaciones/scripts/db-development.cjs');
const c=connection(process.argv[2]);
(async()=>{await c.connect();try{
const rows=(await c.query("SELECT proname,pg_get_function_arguments(oid) args FROM pg_proc WHERE pronamespace='public'::regnamespace AND (proname ~ '^f_(get|post|patch).*compensacion' OR proname ~ '^f_get_tb_asistencia') ORDER BY proname")).rows;
fs.writeFileSync(__dirname+'/catalogo.json',JSON.stringify(rows,null,2));
const users=(await c.query('SELECT u.id,u.username,u.auth_user_id,c.id colaborador FROM tb_usuario u LEFT JOIN tb_compensacion_colaborador c ON c.id_usuario=u.id WHERE u.id IN (24,30)')).rows;
console.log('USERS',JSON.stringify(users));
for(const table of ['tb_compensacion_evento','tb_compensacion_referido','tb_compensacion_liquidacion','tb_compensacion_atencion','tb_asistencia_jornada']){
 console.log(table,JSON.stringify((await c.query('SELECT to_jsonb(t) row FROM '+table+' t LIMIT 2')).rows));
}
const defs=(await c.query("SELECT proname,pg_get_functiondef(oid) def FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname=ANY($1::text[])",[['f_get_compensacion_referido_operacion','f_get_tb_compensacion_liquidacion_aprobacion','f_get_tb_compensacion_pago','f_get_tb_compensacion_periodo','f_get_tb_compensacion_evento','f_get_compensacion_calificaciones']])).rows;
fs.writeFileSync(__dirname+'/definiciones.private.json',JSON.stringify(defs,null,2));
}finally{await c.end()}})().catch(e=>{console.error(e.message);process.exitCode=1});
